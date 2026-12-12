# Windhawk Mods

A collection of custom C++ mods for [Windhawk](https://windhawk.net/), the customization marketplace for Windows programs.

## How to Use Windhawk & Install Mods

### 1. Install Windhawk
1. Download and install Windhawk from [windhawk.net](https://windhawk.net/).
2. Launch Windhawk from the Start Menu or system tray.

### 2. Install Published Mods from the Windhawk Repository
1. Open Windhawk and click **Explore**.
2. Search for the mod by name (or open its Windhawk mod page from the table below).
3. Click **Details** -> **Install** to compile and enable the mod automatically.

### 3. Install or Test Mods Manually from Source
To install a mod directly from this repository (including local or unreleased builds):
1. Open Windhawk and click **Create a new mod** (bottom-right).
2. Open the mod's `.wh.cpp` file in this repository and copy its entire contents.
3. Replace the template code in Windhawk's editor with the copied `.wh.cpp` source.
4. Click **Compile Mod** (left sidebar) and wait for compilation to succeed.
5. Click **Exit Editing Mode** to enable and run the mod.

## Mods in This Repository

<!-- MODS_LIST_START -->
| Mod | Windhawk Repository | Source | Readme |
| --- | --- | --- | --- |
| **Paprika 4 Browser Extensions**<br>Loads unpacked, .zip, and .crx browser extensions into Paprika Recipe Manager 4's embedded WebView2 browser using the official AddBrowserExtensionAsync API. | [Windhawk Mod Page](https://windhawk.net/mods/paprika-webview-extensions) | [paprika-webview-extensions.wh.cpp](./paprika-webview-extensions/paprika-webview-extensions.wh.cpp) | [README.md](./paprika-webview-extensions/README.md) |
<!-- MODS_LIST_END -->

## Updating This Repo

Mod sources are edited locally in Windhawk (`C:\ProgramData\Windhawk\ModsSource\`) and synced into this repository using either of the included sync scripts. Each script copies every registered mod from `mods.json` (stripping any `local@` prefix from `@id`), extracts its `// ==WindhawkModReadme==` block 1:1 into `<mod-id>/README.md`, and refreshes the table above.

### PowerShell (Windows)

```powershell
.\scripts\sync_mods.ps1
```

### Python 3 (Cross-Platform, Stdlib-Only)

```bash
python scripts/sync_mods.py
```

### Useful Options

Both scripts support the same flags:

- `--add <mod-id>` (PowerShell also accepts `-Add <mod-id>`, repeatable) — Register a mod by ID in `mods.json` and sync it immediately. Resolves `local@<mod-id>.wh.cpp` (or `<mod-id>.wh.cpp`) inside `C:\ProgramData\Windhawk\ModsSource\`, or accepts `<mod-id>=<path>` for a custom file path.
- `--dry-run` (PowerShell also accepts `-DryRun`) — Preview all changes without writing any files.
- `--discover` (PowerShell also accepts `-Discover`) — Automatically find and register any unmapped `local@*.wh.cpp` files in `C:\ProgramData\Windhawk\ModsSource\` into `mods.json` before syncing.

```powershell
# Add a local mod by ID to mods.json and sync it
.\scripts\sync_mods.ps1 --add my-new-mod
python scripts/sync_mods.py --add my-new-mod

# Preview adding a mod or discovering all new local mods without writing anything
.\scripts\sync_mods.ps1 --add my-new-mod --dry-run
python scripts/sync_mods.py --discover --dry-run
```

## License

This repository is licensed under the [GNU General Public License v3.0](./LICENSE).
