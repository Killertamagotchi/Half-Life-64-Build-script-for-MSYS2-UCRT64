# Half-Life 64 – Build Script for MSYS2 / UCRT64

<img width="1144" height="720" alt="hl64" src="https://github.com/user-attachments/assets/c370d3e7-2743-448f-9923-feea84e0d14c" />


🌐 **Language / Sprache:** [English](#english) | [Deutsch](#deutsch)

---

<a id="english"></a>
## 🇬🇧 English

An automated build script for **MSYS2 / UCRT64** on Windows that sets up all dependencies, compiles the **Half-Life 64** Nintendo 64 port directly from source code, and builds ready-to-play `.z64` ROMs for all available languages and add-ons in a single run.

### ✨ Features

* **All-in-One Batch Building:** Automatically detects and compiles the base game (`valve`), all installed Steam language folders (`valve_*`), and official add-ons (*Blue Shift* via `bshift` and *Opposing Force* via `gearbox`) in one run.
* **Automatic ROM Renaming:** Saves every compiled `.z64` file cleanly inside `Half-Life-Nintendo-64-Port/output/` using standardized names so nothing is overwritten:
  * `Half-Life 64 (En).z64`
  * `Half-Life 64 (De).z64`, `(Fr)`, `(Es)`, `(It)`, `(Ru)`, `(Ko)`, `(Chs)`, `(Cht)` (plus any custom `valve_<lang>` folder)
  * `Half-Life 64 - Blue Shift (En).z64`
  * `Half-Life 64 - Opposing Force (En).z64`
* **PS2 Head-to-Head Support:** Automatically detects PlayStation 2 Half-Life disc files inside `gamedata/ps2/` (`SYSTEM.CNF`, `SLUS_*` / `SLES_*`, or `VALVE/`) and integrates the Head-to-Head content into all main-game language ROMs.
* **Smart Incremental Rebuilds:** Tracks the built Git commit hash (`.built_commit`) to skip already finished ROMs on subsequent runs, and automatically rebuilds everything cleanly when upstream updates are pulled.
* **Automated Toolchain & MSYS2 Fixes:**
  * Installs required MSYS2 packages via `pacman` (`gcc`, `python`, `numpy`, `Pillow`, etc.).
  * Clones/updates [libdragon](https://github.com) (`preview` branch), applies `libdragon-rspq-buffer.patch`, and patches `-Werror` for GCC 16 compatibility under MSYS2.
  * Clones/updates [tiny3d](https://github.com) and builds the library and `gltf_importer` tool.
  * Applies a Windows/MSYS2 memory-saving patch (`Pool(4, maxtasksperchild=4)`) to `tools/build_assets.py` and sanitizes spaces in asset filenames for GNU Make.
* **Bilingual Scripts:** Available in English (`build-HL64-msys2_EN.bat` / `.sh`) and German (`build-HL64-msys2_DE.bat` / `.sh`).

### 📋 Prerequisites

1. **Windows** with [MSYS2](https://msys2.org) installed and a working **N64 MIPS toolchain** (`mips64-elf-gcc` in `PATH` and `N64_INST` set, e.g., `export N64_INST=/ucrt64`).
2. **Original Half-Life PC Game Files** (e.g., from Steam: `valve` folder, plus optional `valve_german`, `valve_french`, etc., `bshift`, and `gearbox`).
3. *(Optional)* **Half-Life PS2 ISO/Disc Files** (`SYSTEM.CNF` + `VALVE` folder) for Head-to-Head mode.

### 🚀 Usage

1. Place the scripts in a directory without spaces in its path (e.g., `C:\HL64-Build\`).
2. Run **`build-HL64-msys2_EN.bat`** (or execute `./build-HL64-msys2_EN.sh` inside your MSYS2 UCRT64 terminal).
3. On the first run, the script clones the repository and builds `libdragon` and `tiny3d`, then pauses if no game files are present yet:
   * Copy your PC folders (`valve`, `valve_*`, `bshift`, `gearbox`) into `Half-Life-Nintendo-64-Port/gamedata/`.
   * *(Optional)* Copy the PS2 disc contents into `Half-Life-Nintendo-64-Port/gamedata/ps2/`.
   * Press **[ENTER]** in the terminal to continue.
   *(Tip: You can also configure `GAMEDATA_TAR_URL` at the top of the `.sh` script to fetch and extract a `.tar.gz` or `.zip` archive automatically.)*
4. Wait for asset conversion (~30–60 minutes per variant) and ROM compilation to complete. All finished ROMs will be saved in `Half-Life-Nintendo-64-Port/output/`.

### 🎮 Running the Generated ROMs

* **Emulators:** Use an accurate LLE emulator such as [ares](https://ares-emu.net) or [gopher64](https://github.com) with the **Expansion Pak** enabled.
* **Real N64 Hardware:** Copy the `.z64` ROM to a 64 MB-capable flashcart (e.g., SummerCart64, EverDrive-64 X7/V3, 64drive) with an Expansion Pak installed.

### 🙏 Credits & Used Projects

This build script automates the compilation of open-source projects created by the N64 homebrew community:

* **[Half-Life Nintendo 64 Port]([https://github.com](https://github.com/ToxyCola/Half-Life-Nintendo-64-Port)** by **ToxyCola** – The core Half-Life N64 engine port and asset conversion pipeline.
* **[LibDragon SDK](https://github.com/DragonMinded/libdragon)** (`preview` branch) – Open-source Nintendo 64 SDK and asset tools.
* **[Tiny3D](https://github.com/HailToDodongo/tiny3d)** by **HailToDodongo** – Hardware-accelerated 3D rendering library and `gltf_importer` for LibDragon.
* **[MSYS2](https://msys2.org)** – Software distribution and UCRT64 build environment for Windows.
* **Valve Corporation / Gearbox Software** – Original *Half-Life*, *Opposing Force*, and *Blue Shift* game assets.

---

<a id="deutsch"></a>
## 🇩🇪 Deutsch

Ein automatisiertes Build-Skript für **MSYS2 / UCRT64** unter Windows, das alle Abhängigkeiten einrichtet, den **Half-Life 64**-Port für das Nintendo 64 direkt aus dem Quellcode kompiliert und spielfertige `.z64`-ROMs für alle verfügbaren Sprachen und Add-ons in einem einzigen Durchlauf erstellt.

### ✨ Funktionen

* **Alles in einem Rutsch bauen:** Erkennt und kompiliert automatisch das Hauptspiel (`valve`), alle vorhandenen Steam-Sprachordner (`valve_*`) sowie die offiziellen Add-ons (*Blue Shift* über `bshift` und *Opposing Force* über `gearbox`) nacheinander.
* **Automatische ROM-Umbenennung:** Speichert jede fertige `.z64`-ROM übersichtlich im Ordner `Half-Life-Nintendo-64-Port/output/` mit eindeutigen Dateinamen, sodass nichts überschrieben wird:
  * `Half-Life 64 (En).z64`
  * `Half-Life 64 (De).z64`, `(Fr)`, `(Es)`, `(It)`, `(Ru)`, `(Ko)`, `(Chs)`, `(Cht)` (sowie eventuelle weitere `valve_<sprache>`-Ordner)
  * `Half-Life 64 - Blue Shift (En).z64`
  * `Half-Life 64 - Opposing Force (En).z64`
* **PS2 Head-to-Head-Unterstützung:** Erkennt automatisch PlayStation-2-Spieldaten unter `gamedata/ps2/` (`SYSTEM.CNF`, `SLUS_*` / `SLES_*` bzw. `VALVE/`) und integriert den Head-to-Head-Modus in alle Sprachversionen des Hauptspiels.
* **Intelligente Wiederaufnahme:** Speichert den gebauten Git-Commit (`.built_commit`), überspringt bereits fertiggestellte ROMs bei einem erneuten Start und baut bei Repository-Updates automatisch alle Varianten frisch neu.
* **Automatisierte Toolchain & MSYS2-Fixes:**
  * Installiert benötigte MSYS2-Pakete automatisch per `pacman` (`gcc`, `python`, `numpy`, `Pillow` usw.).
  * Klont/aktualisiert [libdragon](https://github.com) (`preview`-Branch), wendet `libdragon-rspq-buffer.patch` an und behebt `-Werror`-Probleme mit GCC 16 unter MSYS2.
  * Klont/aktualisiert [tiny3d](https://github.com) und kompiliert Bibliothek sowie `gltf_importer`.
  * Aktiviert einen RAM-Spar-Patch (`Pool(4, maxtasksperchild=4)`) für `tools/build_assets.py` unter Windows/MSYS2 und ersetzt Leerzeichen in konvertierten Asset-Dateinamen für GNU Make.
* **Zweisprachige Skripte:** Verfügbar auf Deutsch (`build-HL64-msys2_DE.bat` / `.sh`) und Englisch (`build-HL64-msys2_EN.bat` / `.sh`).

### 📋 Voraussetzungen

1. **Windows** mit installiertem [MSYS2](https://msys2.org) und eingerichteter **N64-MIPS-Toolchain** (`mips64-elf-gcc` im `PATH` und gesetzter Variable `N64_INST`, z. B. `export N64_INST=/ucrt64`).
2. **Original-Spieldateien von Half-Life (PC)** (z. B. aus Steam: Ordner `valve` sowie optional `valve_german`, `valve_french` usw., `bshift` und `gearbox`).
3. *(Optional)* **Half-Life PS2 ISO-/Disc-Dateien** (`SYSTEM.CNF` + Ordner `VALVE`) für den Head-to-Head-Modus.

### 🚀 Verwendung

1. Lege die Skripte in einem Verzeichnis ohne Leerzeichen im Pfad ab (z. B. `C:\HL64-Build\`).
2. Starte **`build-HL64-msys2_DE.bat`** (oder führe `./build-HL64-msys2_DE.sh` direkt im MSYS2-UCRT64-Terminal aus).
3. Beim ersten Start klont das Skript das Repository, kompiliert `libdragon` sowie `tiny3d` und pausiert, falls noch keine Spieldaten hinterlegt sind:
   * Kopiere deine PC-Ordner (`valve`, `valve_*`, `bshift`, `gearbox`) nach `Half-Life-Nintendo-64-Port/gamedata/`.
   * *(Optional)* Kopiere den Inhalt der PS2-Disc nach `Half-Life-Nintendo-64-Port/gamedata/ps2/`.
   * Bestätige im Terminal mit **[ENTER]**.
   *(Hinweis: Alternativ kann im oberen Bereich des `.sh`-Skripts über `GAMEDATA_TAR_URL` eine direkte Download-URL zu einem `.tar.gz`- oder `.zip`-Archiv hinterlegt werden.)*
4. Warte, bis die Asset-Konvertierung (ca. 30–60 Min. pro Variante) und das Kompilieren abgeschlossen sind. Alle fertigen ROMs liegen anschließend unter `Half-Life-Nintendo-64-Port/output/` bereit.

### 🎮 Ausführen der erstellten ROMs

* **Emulatoren:** Nutze einen genauen LLE-Emulator wie [ares](https://ares-emu.net) oder [gopher64](https://github.com) und aktiviere das **Expansion Pak**.
* **Original N64-Hardware:** Kopiere die `.z64`-Datei auf eine Flashcart, die 64-MB-ROMs unterstützt (z. B. SummerCart64, EverDrive-64 X7/V3 oder 64drive) – ein Expansion Pak wird zwingend benötigt.

### 🙏 Credits & verwendete Projekte

Dieses Build-Skript automatisiert die Erstellung auf Basis von Open-Source-Projekten aus der N64-Homebrew-Community:

* **[Half-Life Nintendo 64 Port]([https://github.com](https://github.com/ToxyCola/Half-Life-Nintendo-64-Port)** von **ToxyCola** – Die grundlegende Portierung der *Half-Life*-Engine für das Nintendo 64 sowie die Pipeline zur Konvertierung von Spielinhalten (Assets).
* **[LibDragon SDK](https://github.com/DragonMinded/libdragon)** (Branch `preview`) – Open-Source-SDK für das Nintendo 64 inklusive Werkzeugen zur Verarbeitung von Spielinhalten.
* **[Tiny3D](https://github.com/HailToDodongo/tiny3d)** von **HailToDodongo** – Hardwarebeschleunigte 3D-Rendering-Bibliothek sowie ein `gltf_importer` für LibDragon.
* **[MSYS2](https://msys2.org)** – Software-Distributionsplattform und UCRT64-Build-Umgebung für Windows.
* **Valve Corporation / Gearbox Software** – Die ursprünglichen Spielinhalte (Assets) von *Half-Life*, *Opposing Force* und *Blue Shift*.
