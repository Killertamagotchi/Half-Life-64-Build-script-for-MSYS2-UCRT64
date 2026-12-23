#!/usr/bin/env bash
export LANG="de_DE.UTF-8"
export LC_ALL="de_DE.UTF-8"
set -euo pipefail

# ==============================================================================
# KONFIGURATION
# ==============================================================================
REPO_URL="https://github.com/ToxyCola/Half-Life-Nintendo-64-Port.git"
REPO_DIR_NAME="Half-Life-Nintendo-64-Port"

# Optional: Direkte Download-URL zu deinem .tar.gz Archiv (welches "Files/Half-Life" & "Files/ISO" enthält)
# Beispiel GAMEDATA_TAR_URL="https://deine-download-url.xyz/gamedata.tar.gz"
GAMEDATA_TAR_URL=""

# ==============================================================================
# 1. PFADE & UMGEBUNG PRÜFEN
# ==============================================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_PATH="$SCRIPT_DIR/$REPO_DIR_NAME"
CORES=$(nproc)

if [ -z "${N64_INST:-}" ]; then
    echo "FEHLER: Die Umgebungsvariable N64_INST ist nicht gesetzt."
    echo "Bitte setze sie auf deinen Toolchain-Pfad, z.B.: export N64_INST=/ucrt64"
    exit 1
fi

if ! command -v mips64-elf-gcc >/dev/null 2>&1; then
    echo "FEHLER: mips64-elf-gcc nicht im PATH gefunden. Ist deine N64-Toolchain aktiv?"
    exit 1
fi

# ==============================================================================
# 2. MSYS2 / UCRT64 PAKETE PRÜFEN, INSTALLIEREN & UPDATEN
# ==============================================================================
echo "==> Prüfe und aktualisiere benötigte MSYS2-Pakete (inkl. numpy & Pillow)..."
REQUIRED_PACKAGES=(
    "git"
    "make"
    "tar"
    "unzip"
    "file"
    "curl"
    "mingw-w64-ucrt-x86_64-gcc"
    "mingw-w64-ucrt-x86_64-python"
    "mingw-w64-ucrt-x86_64-python-numpy"
    "mingw-w64-ucrt-x86_64-python-pillow"
)

pacman -Sy --needed --noconfirm "${REQUIRED_PACKAGES[@]}"

# ==============================================================================
# 3. REPOSITORY KLONEN ODER AUF AKTUALITÄT PRÜFEN
# ==============================================================================
REPO_UPDATED=0
if [ ! -d "$REPO_PATH/.git" ]; then
    echo "==> Klone Repository nach '$REPO_PATH'..."
    git clone --recurse-submodules "$REPO_URL" "$REPO_PATH"
    REPO_UPDATED=1
else
    echo "==> Repository gefunden. Prüfe auf Updates..."
    git -C "$REPO_PATH" fetch origin
    LOCAL_HASH=$(git -C "$REPO_PATH" rev-parse HEAD)
    REMOTE_HASH=$(git -C "$REPO_PATH" rev-parse @{u})

    if [ "$LOCAL_HASH" != "$REMOTE_HASH" ]; then
        echo "==> Neue Updates verfügbar! Aktualisiere Repository..."
        git -C "$REPO_PATH" checkout -- tools/build_assets.py 2>/dev/null || true
        git -C "$REPO_PATH" pull --ff-only
        git -C "$REPO_PATH" submodule update --init --recursive
        REPO_UPDATED=1
    else
        echo "==> Repository ist bereits auf dem neuesten Stand ($LOCAL_HASH)."
        git -C "$REPO_PATH" submodule update --init --recursive
    fi
fi

cd "$REPO_PATH"

# ==============================================================================
# 4. LIBDRAGON (PREVIEW + PATCH) & TINY3D BAUEN
# ==============================================================================
DEPS_DIR="$REPO_PATH/deps"
mkdir -p "$DEPS_DIR"

# 4a. libdragon (preview Branch)
if [ ! -d "$DEPS_DIR/libdragon/.git" ]; then
    echo "==> Klone libdragon (preview Branch)..."
    git clone -b preview https://github.com/DragonMinded/libdragon.git "$DEPS_DIR/libdragon"
else
    echo "==> Aktualisiere libdragon (preview Branch)..."
    git -C "$DEPS_DIR/libdragon" fetch origin preview
    git -C "$DEPS_DIR/libdragon" checkout preview
    git -C "$DEPS_DIR/libdragon" reset --hard origin/preview
fi

git -C "$DEPS_DIR/libdragon" clean -fd
if [ -f "tools/libdragon-rspq-buffer.patch" ]; then
    echo "==> Wende libdragon-rspq-buffer.patch an..."
    git -C "$DEPS_DIR/libdragon" apply "$REPO_PATH/tools/libdragon-rspq-buffer.patch"
fi

# Fix für GCC 16 unter MSYS2: -Werror in libdragon/tools/Makefile deaktivieren
if [ -f "$DEPS_DIR/libdragon/tools/Makefile" ]; then
    sed -i 's/-Werror/-Wno-error/g' "$DEPS_DIR/libdragon/tools/Makefile"
fi

echo "==> Kompiliere und installiere libdragon nach $N64_INST..."
make -C "$DEPS_DIR/libdragon" -j"$CORES"
make -C "$DEPS_DIR/libdragon" install
make -C "$DEPS_DIR/libdragon" tools -j"$CORES"
make -C "$DEPS_DIR/libdragon" tools-install

# 4b. tiny3d (ohne Examples, da examples/23_hdr unter MSYS2 crasht)
export T3D_INST="$DEPS_DIR/tiny3d"
if [ ! -d "$T3D_INST/.git" ]; then
    echo "==> Klone tiny3d..."
    git clone https://github.com/HailToDodongo/tiny3d.git "$T3D_INST"
else
    echo "==> Aktualisiere tiny3d..."
    git -C "$T3D_INST" pull --ff-only || true
fi

echo "==> Kompiliere tiny3d (Bibliothek & Tools)..."
make -C "$T3D_INST" -j"$CORES"
make -C "$T3D_INST" install || true
if [ -d "$T3D_INST/tools/gltf_importer" ]; then
    make -C "$T3D_INST/tools/gltf_importer" -j"$CORES"
    make -C "$T3D_INST/tools/gltf_importer" install || true
fi

# ==============================================================================
# 5. SPIELDATEN (Files/Half-Life & Files/ISO -> gamedata/) BEREITSTELLEN
# ==============================================================================
GAMEDATA_DIR="$REPO_PATH/gamedata"
mkdir -p "$GAMEDATA_DIR"

has_gamedata() {
    [ -d "$GAMEDATA_DIR/valve" ] && [ -d "$GAMEDATA_DIR/valve/maps" ]
}

if has_gamedata; then
    echo "==> Half-Life Spieldaten in 'gamedata/' bereits vorhanden. Überspringe Download."
elif [ -n "$GAMEDATA_TAR_URL" ]; then
    echo "==> Lade Spieledaten-Archiv von konfigurierter URL herunter..."
    TEMP_DL="$SCRIPT_DIR/gamedata_download.tmp"
    TEMP_EXTRACT="$SCRIPT_DIR/gamedata_extract_tmp"
    curl -fL "$GAMEDATA_TAR_URL" -o "$TEMP_DL"

    rm -rf "$TEMP_EXTRACT"
    mkdir -p "$TEMP_EXTRACT"

    FILE_TYPE=$(file -b "$TEMP_DL")
    if echo "$FILE_TYPE" | grep -qi "gzip"; then
        echo "==> Entpacke .tar.gz Archiv..."
        tar -xzf "$TEMP_DL" -C "$TEMP_EXTRACT"
    elif echo "$FILE_TYPE" | grep -qi "Zip archive"; then
        echo "==> Entpacke .zip Archiv..."
        unzip -qo "$TEMP_DL" -d "$TEMP_EXTRACT"
    fi

    # 1. PC-Daten (valve, valve_*, bshift, gearbox) suchen und nach gamedata/ verschieben
    VALVE_FOUND=$(find "$TEMP_EXTRACT" -maxdepth 4 -type d -name "valve" | head -n 1)
    if [ -n "$VALVE_FOUND" ]; then
        HL_ROOT=$(dirname "$VALVE_FOUND")
        echo "==> Sortiere PC-Spieldaten aus '$HL_ROOT' nach '$GAMEDATA_DIR'..."
        mv -f "$HL_ROOT/"* "$GAMEDATA_DIR/" 2>/dev/null || true
    fi

    # 2. PS2-Daten (Ordner ISO oder Ordner mit SYSTEM.CNF + VALVE) nach gamedata/ps2/ verschieben
    PS2_FOUND=$(find "$TEMP_EXTRACT" -maxdepth 4 -type f -iname "SYSTEM.CNF" | head -n 1)
    if [ -n "$PS2_FOUND" ]; then
        PS2_ROOT=$(dirname "$PS2_FOUND")
        echo "==> Sortiere PS2 Head-To-Head Daten aus '$PS2_ROOT' nach '$GAMEDATA_DIR/ps2'..."
        mkdir -p "$GAMEDATA_DIR/ps2"
        mv -f "$PS2_ROOT/"* "$GAMEDATA_DIR/ps2/" 2>/dev/null || true
    fi

    rm -rf "$TEMP_DL" "$TEMP_EXTRACT"
fi

while ! has_gamedata; do
    echo ""
    echo "=========================================================================="
    echo " AKTION ERFORDERLICH: Keine Half-Life Daten in '$GAMEDATA_DIR' gefunden!"
    echo " Bitte kopiere jetzt den Inhalt von 'Half-Life/' (valve, valve_*,"
    echo " bshift, gearbox) sowie optional 'ISO/' als 'ps2/' in folgenden Ordner:"
    echo " -> $GAMEDATA_DIR"
    echo "=========================================================================="
    read -rp "Drücke [ENTER], sobald du die Ordner kopiert hast (oder Strg+C zum Abbrechen)..."
done

# ==============================================================================
# 6. RAM-SPAR-PATCH FÜR PYTHON MULTIPROCESSING UNTER WINDOWS/MSYS2
# ==============================================================================
export OPENBLAS_NUM_THREADS=1
export OMP_NUM_THREADS=1
export MKL_NUM_THREADS=1
export NUMEXPR_NUM_THREADS=1

git checkout -- tools/build_assets.py 2>/dev/null || true
sed -i 's/Pool([^)]*)/Pool(4, maxtasksperchild=4)/g' tools/build_assets.py

# ==============================================================================
# 7. ALLE SPRACHEN & ADD-ONS IN EINEM RUTSCH KOMPILIEREN
# ==============================================================================
OUTPUT_DIR="$REPO_PATH/output"
mkdir -p "$OUTPUT_DIR"

CURRENT_COMMIT=$(git -C "$REPO_PATH" rev-parse HEAD)
STAMP_FILE="$OUTPUT_DIR/.built_commit"
BUILT_COMMIT=""
[ -f "$STAMP_FILE" ] && BUILT_COMMIT=$(cat "$STAMP_FILE")

# Falls das Repository aktualisiert wurde oder sich der Commit geändert hat, alte ROMs neu bauen
if [ "$REPO_UPDATED" -eq 1 ] || [ "$CURRENT_COMMIT" != "$BUILT_COMMIT" ]; then
    echo "==> Neue Code-Version erkannt ($CURRENT_COMMIT) – erstelle alle ROMs frisch neu."
    rm -f "$OUTPUT_DIR/"*.z64
    echo "$CURRENT_COMMIT" > "$STAMP_FILE"
fi

# Prüfen, ob PS2 Head-to-Head Daten (US oder PAL) vorliegen
PS2_ARGS=()
if [ -d "$GAMEDATA_DIR/ps2" ] && { ls "$GAMEDATA_DIR/ps2/"SL[EU]S_* >/dev/null 2>&1 || [ -d "$GAMEDATA_DIR/ps2/VALVE" ]; }; then
    echo "==> PS2 Head-To-Head Daten erkannt! Werden in alle Half-Life Sprachversionen integriert."
    PS2_ARGS=(--ps2 "$GAMEDATA_DIR/ps2")
fi

# Zuordnung der Steam-Sprachordner (valve_<key>) zu den gewünschten ROM-Kürzeln
declare -A LANG_TAGS=(
    ["french"]="Fr"
    ["german"]="De"
    ["italian"]="It"
    ["koreana"]="Ko"
    ["schinese"]="Chs"
    ["tchinese"]="Cht"
    ["spanish"]="Es"
    ["russian"]="Ru"
)

build_variant() {
    local label="$1"
    local source_dir="$2"
    local out_filename="$3"
    shift 3
    local extra_args=("$@")

    # Bereits fertig gebaute ROMs der AKTUELLEN Commit-Version überspringen
    if [ -s "$OUTPUT_DIR/$out_filename" ]; then
        echo "==> Überspringe '$label' ($out_filename für aktuellen Commit bereits fertig)."
        return
    fi

    echo ""
    echo "=========================================================================="
    echo " STARTE BUILD: $label -> $out_filename"
    echo "=========================================================================="

    rm -rf "$REPO_PATH/filesystem" "$REPO_PATH/hl64.z64"
    mkdir -p "$REPO_PATH/filesystem"

    echo "==> Konvertiere Spieldaten für '$label' (kann 30-60 Min. dauern)..."
    python3 tools/build_assets.py "$source_dir" "$REPO_PATH/filesystem" "${extra_args[@]}"

    # Fix für GNU Make: Leerzeichen in Dateinamen (z.B. "c1a1 intercom anomalous.ulc") durch Unterstriche ersetzen
    find "$REPO_PATH/filesystem" -depth -name "* *" -execdir bash -c 'mv -f "$1" "${1// /_}"' _ {} \;

    echo "==> Kompiliere N64 ROM für '$label'..."
    make T3D_INST="$T3D_INST" -j"$CORES"

    if [ -f "$REPO_PATH/hl64.z64" ]; then
        mv -f "$REPO_PATH/hl64.z64" "$OUTPUT_DIR/$out_filename"
        echo "==> FERTIG: $OUTPUT_DIR/$out_filename"
    else
        echo "FEHLER: hl64.z64 wurde für '$label' nicht erzeugt!"
        exit 1
    fi
}

# 7a. Hauptspiel auf Englisch (Standard)
build_variant "Half-Life 64 (En)" "$GAMEDATA_DIR/valve" "Half-Life 64 (En).z64" "${PS2_ARGS[@]}"

# 7b. Alle weiteren vorhandenen Sprachordner (valve_german, valve_french, valve_koreana, ...)
shopt -s nullglob
for lang_dir in "$GAMEDATA_DIR"/valve_*; do
    if [ -d "$lang_dir" ]; then
        lang_raw="${lang_dir##*valve_}"
        lang_lower="$(tr '[:upper:]' '[:lower:]' <<< "$lang_raw")"

        # HD-Texturenpaket überspringen (keine Sprache)
        if [ "$lang_lower" = "hd" ]; then
            continue
        fi

        # Fehlende titles.txt in Sprachordnern (z.B. valve_russian) aus valve/ ergänzen
        if [ ! -f "$lang_dir/titles.txt" ] && [ -f "$GAMEDATA_DIR/valve/titles.txt" ]; then
            echo "==> Kopiere fehlende titles.txt nach '$lang_dir'..."
            cp -f "$GAMEDATA_DIR/valve/titles.txt" "$lang_dir/titles.txt"
        fi

        if [[ -v "LANG_TAGS[$lang_lower]" ]]; then
            tag="${LANG_TAGS[$lang_lower]}"
        else
            tag="$(tr '[:lower:]' '[:upper:]' <<< "${lang_lower:0:1}")${lang_lower:1}"
        fi

        build_variant "Half-Life 64 ($tag)" "$GAMEDATA_DIR/valve" "Half-Life 64 ($tag).z64" --lang "$lang_raw" "${PS2_ARGS[@]}"
    fi
done
shopt -u nullglob

# 7c. Add-on: Blue Shift (falls gamedata/bshift vorhanden)
if [ -d "$GAMEDATA_DIR/bshift" ]; then
    build_variant "Half-Life 64 - Blue Shift (En)" "$GAMEDATA_DIR/valve" "Half-Life 64 - Blue Shift (En).z64" --mod "$GAMEDATA_DIR/bshift"
fi

# 7d. Add-on: Opposing Force (falls gamedata/gearbox vorhanden)
if [ -d "$GAMEDATA_DIR/gearbox" ]; then
    build_variant "Half-Life 64 - Opposing Force (En)" "$GAMEDATA_DIR/valve" "Half-Life 64 - Opposing Force (En).z64" --mod "$GAMEDATA_DIR/gearbox"
fi

echo ""
echo "=========================================================================="
echo "==> ALLE BUILDS ERFOLGREICH ABGESCHLOSSEN!"
echo "    Alle erstellten ROMs befinden sich in: $OUTPUT_DIR/"
ls -lh "$OUTPUT_DIR/"
echo "=========================================================================="
