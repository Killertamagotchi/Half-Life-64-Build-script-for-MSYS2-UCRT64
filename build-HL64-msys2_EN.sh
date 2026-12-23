#!/usr/bin/env bash
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"
set -euo pipefail

# ==============================================================================
# CONFIGURATION
# ==============================================================================
REPO_URL="https://github.com/ToxyCola/Half-Life-Nintendo-64-Port.git"
REPO_DIR_NAME="Half-Life-Nintendo-64-Port"

# Optional: Direct download URL to your .tar.gz archive (containing "Files/Half-Life" & "Files/ISO")
# Example: GAMEDATA_TAR_URL="https://your-download-url.xyz/gamedata.tar.gz"
GAMEDATA_TAR_URL=""

# ==============================================================================
# 1. CHECK PATHS & ENVIRONMENT
# ==============================================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_PATH="$SCRIPT_DIR/$REPO_DIR_NAME"
CORES=$(nproc)

if [ -z "${N64_INST:-}" ]; then
    echo "ERROR: The environment variable N64_INST is not set."
    echo "Please set it to your toolchain path, e.g.: export N64_INST=/ucrt64"
    exit 1
fi

if ! command -v mips64-elf-gcc >/dev/null 2>&1; then
    echo "ERROR: mips64-elf-gcc not found in PATH. Is your N64 toolchain active?"
    exit 1
fi

# ==============================================================================
# 2. CHECK, INSTALL & UPDATE MSYS2 / UCRT64 PACKAGES
# ==============================================================================
echo "==> Checking and updating required MSYS2 packages (incl. numpy & Pillow)..."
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
# 3. CLONE REPOSITORY OR CHECK FOR UPDATES
# ==============================================================================
REPO_UPDATED=0
if [ ! -d "$REPO_PATH/.git" ]; then
    echo "==> Cloning repository to '$REPO_PATH'..."
    git clone --recurse-submodules "$REPO_URL" "$REPO_PATH"
    REPO_UPDATED=1
else
    echo "==> Repository found. Checking for updates..."
    git -C "$REPO_PATH" fetch origin
    LOCAL_HASH=$(git -C "$REPO_PATH" rev-parse HEAD)
    REMOTE_HASH=$(git -C "$REPO_PATH" rev-parse @{u})

    if [ "$LOCAL_HASH" != "$REMOTE_HASH" ]; then
        echo "==> New updates available! Updating repository..."
        git -C "$REPO_PATH" checkout -- tools/build_assets.py 2>/dev/null || true
        git -C "$REPO_PATH" pull --ff-only
        git -C "$REPO_PATH" submodule update --init --recursive
        REPO_UPDATED=1
    else
        echo "==> Repository is already up to date ($LOCAL_HASH)."
        git -C "$REPO_PATH" submodule update --init --recursive
    fi
fi

cd "$REPO_PATH"

# ==============================================================================
# 4. BUILD LIBDRAGON (PREVIEW + PATCH) & TINY3D
# ==============================================================================
DEPS_DIR="$REPO_PATH/deps"
mkdir -p "$DEPS_DIR"

# 4a. libdragon (preview branch)
if [ ! -d "$DEPS_DIR/libdragon/.git" ]; then
    echo "==> Cloning libdragon (preview branch)..."
    git clone -b preview https://github.com/DragonMinded/libdragon.git "$DEPS_DIR/libdragon"
else
    echo "==> Updating libdragon (preview branch)..."
    git -C "$DEPS_DIR/libdragon" fetch origin preview
    git -C "$DEPS_DIR/libdragon" checkout preview
    git -C "$DEPS_DIR/libdragon" reset --hard origin/preview
fi

git -C "$DEPS_DIR/libdragon" clean -fd
if [ -f "tools/libdragon-rspq-buffer.patch" ]; then
    echo "==> Applying libdragon-rspq-buffer.patch..."
    git -C "$DEPS_DIR/libdragon" apply "$REPO_PATH/tools/libdragon-rspq-buffer.patch"
fi

# Fix for GCC 16 under MSYS2: Disable -Werror in libdragon/tools/Makefile
if [ -f "$DEPS_DIR/libdragon/tools/Makefile" ]; then
    sed -i 's/-Werror/-Wno-error/g' "$DEPS_DIR/libdragon/tools/Makefile"
fi

echo "==> Compiling and installing libdragon to $N64_INST..."
make -C "$DEPS_DIR/libdragon" -j"$CORES"
make -C "$DEPS_DIR/libdragon" install
make -C "$DEPS_DIR/libdragon" tools -j"$CORES"
make -C "$DEPS_DIR/libdragon" tools-install

# 4b. tiny3d (without examples, as examples/23_hdr crashes under MSYS2)
export T3D_INST="$DEPS_DIR/tiny3d"
if [ ! -d "$T3D_INST/.git" ]; then
    echo "==> Cloning tiny3d..."
    git clone https://github.com/HailToDodongo/tiny3d.git "$T3D_INST"
else
    echo "==> Updating tiny3d..."
    git -C "$T3D_INST" pull --ff-only || true
fi

echo "==> Compiling tiny3d (library & tools)..."
make -C "$T3D_INST" -j"$CORES"
make -C "$T3D_INST" install || true
if [ -d "$T3D_INST/tools/gltf_importer" ]; then
    make -C "$T3D_INST/tools/gltf_importer" -j"$CORES"
    make -C "$T3D_INST/tools/gltf_importer" install || true
fi

# ==============================================================================
# 5. PROVIDE GAME DATA (Files/Half-Life & Files/ISO -> gamedata/)
# ==============================================================================
GAMEDATA_DIR="$REPO_PATH/gamedata"
mkdir -p "$GAMEDATA_DIR"

has_gamedata() {
    [ -d "$GAMEDATA_DIR/valve" ] && [ -d "$GAMEDATA_DIR/valve/maps" ]
}

if has_gamedata; then
    echo "==> Half-Life game data already present in 'gamedata/'. Skipping download."
elif [ -n "$GAMEDATA_TAR_URL" ]; then
    echo "==> Downloading game data archive from configured URL..."
    TEMP_DL="$SCRIPT_DIR/gamedata_download.tmp"
    TEMP_EXTRACT="$SCRIPT_DIR/gamedata_extract_tmp"
    curl -fL "$GAMEDATA_TAR_URL" -o "$TEMP_DL"

    rm -rf "$TEMP_EXTRACT"
    mkdir -p "$TEMP_EXTRACT"

    FILE_TYPE=$(file -b "$TEMP_DL")
    if echo "$FILE_TYPE" | grep -qi "gzip"; then
        echo "==> Extracting .tar.gz archive..."
        tar -xzf "$TEMP_DL" -C "$TEMP_EXTRACT"
    elif echo "$FILE_TYPE" | grep -qi "Zip archive"; then
        echo "==> Extracting .zip archive..."
        unzip -qo "$TEMP_DL" -d "$TEMP_EXTRACT"
    fi

    # 1. Search for PC data (valve, valve_*, bshift, gearbox) and move to gamedata/
    VALVE_FOUND=$(find "$TEMP_EXTRACT" -maxdepth 4 -type d -name "valve" | head -n 1)
    if [ -n "$VALVE_FOUND" ]; then
        HL_ROOT=$(dirname "$VALVE_FOUND")
        echo "==> Sorting PC game data from '$HL_ROOT' into '$GAMEDATA_DIR'..."
        mv -f "$HL_ROOT/"* "$GAMEDATA_DIR/" 2>/dev/null || true
    fi

    # 2. Move PS2 data (ISO folder or folder containing SYSTEM.CNF + VALVE) to gamedata/ps2/
    PS2_FOUND=$(find "$TEMP_EXTRACT" -maxdepth 4 -type f -iname "SYSTEM.CNF" | head -n 1)
    if [ -n "$PS2_FOUND" ]; then
        PS2_ROOT=$(dirname "$PS2_FOUND")
        echo "==> Sorting PS2 Head-To-Head data from '$PS2_ROOT' into '$GAMEDATA_DIR/ps2'..."
        mkdir -p "$GAMEDATA_DIR/ps2"
        mv -f "$PS2_ROOT/"* "$GAMEDATA_DIR/ps2/" 2>/dev/null || true
    fi

    rm -rf "$TEMP_DL" "$TEMP_EXTRACT"
fi

while ! has_gamedata; do
    echo ""
    echo "=========================================================================="
    echo " ACTION REQUIRED: No Half-Life data found in '$GAMEDATA_DIR'!"
    echo " Please copy the contents of 'Half-Life/' (valve, valve_*,"
    echo " bshift, gearbox) and optionally 'ISO/' as 'ps2/' into the following folder:"
    echo " -> $GAMEDATA_DIR"
    echo "=========================================================================="
    read -rp "Press [ENTER] once you have copied the folders (or Ctrl+C to cancel)..."
done

# ==============================================================================
# 6. RAM-SAVING PATCH FOR PYTHON MULTIPROCESSING UNDER WINDOWS/MSYS2
# ==============================================================================
export OPENBLAS_NUM_THREADS=1
export OMP_NUM_THREADS=1
export MKL_NUM_THREADS=1
export NUMEXPR_NUM_THREADS=1

git checkout -- tools/build_assets.py 2>/dev/null || true
sed -i 's/Pool([^)]*)/Pool(4, maxtasksperchild=4)/g' tools/build_assets.py

# ==============================================================================
# 7. COMPILE ALL LANGUAGES & ADD-ONS IN ONE GO
# ==============================================================================
OUTPUT_DIR="$REPO_PATH/output"
mkdir -p "$OUTPUT_DIR"

CURRENT_COMMIT=$(git -C "$REPO_PATH" rev-parse HEAD)
STAMP_FILE="$OUTPUT_DIR/.built_commit"
BUILT_COMMIT=""
[ -f "$STAMP_FILE" ] && BUILT_COMMIT=$(cat "$STAMP_FILE")

# If the repository was updated or the commit changed, rebuild old ROMs from scratch
if [ "$REPO_UPDATED" -eq 1 ] || [ "$CURRENT_COMMIT" != "$BUILT_COMMIT" ]; then
    echo "==> New code version detected ($CURRENT_COMMIT) – rebuilding all ROMs from scratch."
    rm -f "$OUTPUT_DIR/"*.z64
    echo "$CURRENT_COMMIT" > "$STAMP_FILE"
fi

# Check if PS2 Head-to-Head data (US or PAL) is present
PS2_ARGS=()
if [ -d "$GAMEDATA_DIR/ps2" ] && { ls "$GAMEDATA_DIR/ps2/"SL[EU]S_* >/dev/null 2>&1 || [ -d "$GAMEDATA_DIR/ps2/VALVE" ]; }; then
    echo "==> PS2 Head-To-Head data detected! Will be integrated into all Half-Life language versions."
    PS2_ARGS=(--ps2 "$GAMEDATA_DIR/ps2")
fi

# Mapping of Steam language folders (valve_<key>) to desired ROM abbreviations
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

    # Skip ROMs already built for the CURRENT commit version
    if [ -s "$OUTPUT_DIR/$out_filename" ]; then
        echo "==> Skipping '$label' ($out_filename already built for current commit)."
        return
    fi

    echo ""
    echo "=========================================================================="
    echo " STARTING BUILD: $label -> $out_filename"
    echo "=========================================================================="

    rm -rf "$REPO_PATH/filesystem" "$REPO_PATH/hl64.z64"
    mkdir -p "$REPO_PATH/filesystem"

    echo "==> Converting game data for '$label' (may take 30-60 mins)..."
    python3 tools/build_assets.py "$source_dir" "$REPO_PATH/filesystem" "${extra_args[@]}"

    # Fix for GNU Make: Replace spaces in filenames (e.g., "c1a1 intercom anomalous.ulc") with underscores
    find "$REPO_PATH/filesystem" -depth -name "* *" -execdir bash -c 'mv -f "$1" "${1// /_}"' _ {} \;

    echo "==> Compiling N64 ROM for '$label'..."
    make T3D_INST="$T3D_INST" -j"$CORES"

    if [ -f "$REPO_PATH/hl64.z64" ]; then
        mv -f "$REPO_PATH/hl64.z64" "$OUTPUT_DIR/$out_filename"
        echo "==> DONE: $OUTPUT_DIR/$out_filename"
    else
        echo "ERROR: hl64.z64 was not generated for '$label'!"
        exit 1
    fi
}

# 7a. Main game in English (default)
build_variant "Half-Life 64 (En)" "$GAMEDATA_DIR/valve" "Half-Life 64 (En).z64" "${PS2_ARGS[@]}"

# 7b. All other available language folders (valve_german, valve_french, valve_koreana, ...)
shopt -s nullglob
for lang_dir in "$GAMEDATA_DIR"/valve_*; do
    if [ -d "$lang_dir" ]; then
        lang_raw="${lang_dir##*valve_}"
        lang_lower="$(tr '[:upper:]' '[:lower:]' <<< "$lang_raw")"

        # Skip HD texture pack (not a language)
        if [ "$lang_lower" = "hd" ]; then
            continue
        fi

        # Copy missing titles.txt into language folders (e.g., valve_russian) from valve/
        if [ ! -f "$lang_dir/titles.txt" ] && [ -f "$GAMEDATA_DIR/valve/titles.txt" ]; then
            echo "==> Copying missing titles.txt to '$lang_dir'..."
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

# 7c. Add-on: Blue Shift (if gamedata/bshift is present)
if [ -d "$GAMEDATA_DIR/bshift" ]; then
    build_variant "Half-Life 64 - Blue Shift (En)" "$GAMEDATA_DIR/valve" "Half-Life 64 - Blue Shift (En).z64" --mod "$GAMEDATA_DIR/bshift"
fi

# 7d. Add-on: Opposing Force (if gamedata/gearbox is present)
if [ -d "$GAMEDATA_DIR/gearbox" ]; then
    build_variant "Half-Life 64 - Opposing Force (En)" "$GAMEDATA_DIR/valve" "Half-Life 64 - Opposing Force (En).z64" --mod "$GAMEDATA_DIR/gearbox"
fi

echo ""
echo "=========================================================================="
echo "==> ALL BUILDS COMPLETED SUCCESSFULLY!"
echo "    All generated ROMs are located in: $OUTPUT_DIR/"
ls -lh "$OUTPUT_DIR/"
echo "=========================================================================="
