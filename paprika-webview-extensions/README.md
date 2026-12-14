# Paprika 4 Browser Extensions

Use Chromium browser extensions inside [Paprika Recipe Manager 4's](https://www.paprikaapp.com/) built-in browser (without affecting other browsers on your system)

> **Important:** Always close Paprika Recipe Manager 4 before disabling, updating or removing the mod.

> **Note:** Paprika 4 must be restarted to reflect new mod settings.

Recipe sites are notorious for large ad banners, auto-playing videos, cookie pop-ups and paywalls that get in the way of browsing and clipping recipes.

This mod allows Paprika 4 to load `.zip`, `.crx`, or unpacked extensions placed in a directory of your choice.

Extension onboarding pages, options pages and toolbar popup UIs function normally and are accessible via context menus. They open in separate windows rather than overriding your open recipes.

Manifest v2 extensions (such as the original uBlock Origin) are fully supported.

![Paprika built-in browser running with extensions enabled](https://raw.githubusercontent.com/sjain882/my-windhawk-mods/refs/heads/main/paprika-webview-extensions/preview.png)

---

## How to Use

1. **Open your extensions folder** (default: `%LocalAppData%\Paprika Browser Extensions`):
   
   In Paprika's built-in browser, use `Shift + Right-Click` (or `Ctrl + Shift + E`) → **Extensions** → **Open Extensions Folder...**.
   
   *(Note: if desired, you can specify a custom folder in the mod's settings)*
2. **Drop extensions inside** as `.zip` archives, `.crx` files, or unpacked folders.
3. **Restart Paprika** to load any newly added or removed extensions.

> **Note:** If you see popups like this that look like they're coming from Microsoft Edge:
> 
> ![Edge WebView2 Extension Permission Request Dialog](https://raw.githubusercontent.com/sjain882/my-windhawk-mods/refs/heads/main/paprika-webview-extensions/perms.png)
> 
> You can safely click allow.
> 
> Everything stays completely isolated inside Paprika's own separate browser profile - your desktop Microsoft Edge extensions, cookies, and settings remain untouched.
> 
> The popup only looks like it comes from Microsoft Edge as Paprika 4 uses Microsoft Edge WebView2 to power its built-in web browser.

---

## Accessing Extension Settings & Menus

Paprika replaces the normal browser right-click menu with its own recipe tools (*Add Photo to Recipe*, *Copy Photo*, *Save Photo*). To keep both workflows accessible:

* **Right-Click:** Opens Paprika's standard recipe menu as usual (to e.g, import site images)
* **`Shift + Right-Click`:** Opens the full browser context menu with an **Extensions** submenu at the bottom to open any extension's options page (or use extension right-click tools like uBlock Origin's element picker).
* **`Ctrl + Shift + E`:** Opens a quick popup menu anywhere in Paprika to jump straight to an extension's settings or open your extensions folder.

*(Note: you can flip the default click behavior in the mod's settings if you prefer normal right-click to open the browser menu.)*

> **Note:** Currently, if you try to access uBlock Origin's UI, you won't see the per-website popup menu with the power button allowing you to disable uBO for the current page. Instead, you'll only see the full uBO settings page.
> 
>  If you wish to exclude a site from uBO, you must add its domain to the "Trusted sites" tab on this options page, then click Apply changes.
> 
> At this time, I felt that resolving this issue and supporting popup GUIs for problematic extensions would overcomplicate the mod's internals, as it would need to adapt to each extension's code. I might consider this in a future update if I receive enough requests.

---

## Recommended Extensions

* **[uBlock Origin MV2](https://github.com/gorhill/ublock/releases/latest)** *(download the `uBlock0_*.chromium.zip` release)*
  * **Why:** Recipe blogs are among the heaviest ad-and-tracker pages on the web. Full uBlock Origin strips video overlays, sticky banners, and tracking scripts so pages load fast and Paprika's recipe clipper grabs clean text.
* **[Bypass Paywalls Clean](https://gitflic.ru/project/magnolia1234/bpc_uploads/blob?file=bypass-paywalls-chrome-clean-master.zip&branch=main)** *(click the download icon on the right - downloads the latest `.zip` Chromium release)*
  * **Why:** Unlocks recipes and food articles behind metered or soft paywalls (such as NYT Cooking, Bon Appétit, Epicurious, and The Telegraph) so you can read and download them directly inside Paprika.
  * Recommended to 1. Enable "Check for rule updates at startup" then 2. Go to bottom, 3. Select all sites, 4. Save.
  * Also highly recommended to enable all custom site options and accept all permissions.
  * There is little risk in doing so, since you won't be accessing anything other than recipe pages from within Paprika, and BPC is a well trusted extension in the community, but please do so at your own discretion.
* **[Consent-O-Matic](https://github.com/cavi-au/Consent-O-Matic/releases/latest)** (download the `*unpacked-release-chromium.zip` file) *OR* **[I still don't care about cookies](https://github.com/OhMyGuus/I-Still-Dont-Care-About-Cookies/releases/latest)** (download the `ISDCAC-chrome-source.zip` file)
  * **Why:** Automatically dismisses annoying cookie dialogs that add yet more barriers to sifting through thousands of meal prep recipes.
  * Consent-O-Matic is known to be more lightweight than the latter extension.

---

## Mod settings

> **Note:** Paprika 4 must be restarted to reflect new mod settings.

### Extensions Folder

Folder scanned for unpacked extensions, .zip, and .crx files. Defaults to `%LocalAppData%\Paprika Browser Extensions` (remains saved if the mod is uninstalled). Requires restarting Paprika.

### Extra Extension Paths

Optional semicolon-separated list of additional unpacked folders, .zip files, or .crx files outside Extensions Folder. Requires restarting Paprika.

### Excluded Extension IDs

Optional comma-separated extension IDs, folder names, archive names, or manifest names to skip and uninstall. Requires restarting Paprika.

### Allow Legacy Manifest V2 Extensions

Appends --disable-features=ExtensionManifestV2Disabled to AdditionalBrowserArguments so Manifest V2 extensions load alongside Manifest V3 extensions on WebView2 v158+. Requires restarting Paprika.

### Default Right-Click Menu

Choose which right-click menu opens normally in Paprika's browser; hold Shift while right-clicking to open the other menu. Takes effect immediately.

---

## Uninstallation

To disable all extensions, you can simply quit Paprika and remove the mod.

> **Note:** Your extension collection in `%LocalAppData%\Paprika Browser Extensions` (or your custom extensions folder) remains saved when you uninstall the mod, so you will not lose your downloaded extensions. The mod's internal extracted cache and state files in Windhawk's mod storage are removed automatically.

Installed extension files will remain in Paprika's WebView2 profile directory, but no longer load at startup.

If you would still like to remove all extension files from Paprika's profile (unnecessary), follow the below steps. This procedure allows the mod to perform its own cleanup.

1. Ensure the mod is **enabled** (!)
2. Open Paprika and navigate to the browser.
3. Open your extensions folder via `Shift + Right-Click` (or `Ctrl + Shift + E`) → **Extensions** → **Open Extensions Folder...**.
4. Quit Paprika.
5. Empty the extensions folder you opened.
6. Restart Paprika again and navigate to the browser.
7. Quit Paprika.
8. Remove the mod.

---

## Technical Details

Loads unpacked folders, `.zip` archives, and `.crx` packages into Paprika Recipe Manager 4's
embedded WebView2 browser using WebView2's official `ICoreWebView2Profile7::AddBrowserExtension`
API, and lets you switch between Paprika's right-click menu and the native Edge WebView2
right-click menu (with an **Extensions ▸** submenu).

### How It Works Internally

1. **Official WebView2 Extension API (No Chromium Internals)**
   - Hooks `WebView2Loader.dll`'s `CreateCoreWebView2EnvironmentWithOptions` and `CreateCoreWebView2Environment` (including delayed `LoadLibraryExW` loads) to enable `ICoreWebView2EnvironmentOptions6::put_AreBrowserExtensionsEnabled(TRUE)` directly on Paprika's options object (avoiding retained mod-owned COM wrappers across unload) and optionally merge `--disable-features=ExtensionManifestV2Disabled` into `AdditionalBrowserArguments` without clobbering existing flags.
   - Wraps the environment and controller completion handlers across all four WebView2 controller creation paths (`CreateCoreWebView2Controller`, `CreateCoreWebView2CompositionController`, and both `*WithOptions` variants) to reach `ICoreWebView2_13::get_Profile` → `ICoreWebView2Profile7`.
   - Reconciles extensions through the official profile API: `GetBrowserExtensions` → `Remove` (for deleted or excluded extensions) → `AddBrowserExtension` (for new or updated ones).

2. **Background Archive Extraction & Stable Mod-Storage Cache**
   - Unpacked folders load directly. `.zip` and `.crx` packages (CRX2/CRX3 header-parsed with a `PK\x03\x04` fallback) are extracted on a background worker thread using `%windir%\System32\tar.exe` into stable per-extension folders under Windhawk's dedicated mod storage (`Wh_GetModStoragePath`, `cache\<SanitizedManifestName>`), so Paprika's UI thread never freezes and archive updates keep the same path, extension ID, and saved settings/filter lists.
   - Lightweight `archive_cache.tsv` and `installed.tsv` files in Windhawk's mod storage track archive signatures and `extension_id` → path + `manifest.json` signature, keeping unchanged extensions in place while cleanly uninstalling removed ones and pruning orphaned cache folders without following symlinks or junctions.

3. **Standalone Extension Windows, Context Menu Switcher & Safe Unloading**
   - Opening an extension from the **Extensions ▸** submenu or `Ctrl + Shift + E`—as well as extension/onboarding navigations intercepted via `ICoreWebView2::add_NavigationStarting` and `ICoreWebView2::add_NewWindowRequested`—launches a dedicated resizable WebView2 popup window sharing Paprika's environment/profile so your open recipe page is never replaced.
   - Wraps Paprika's `ICoreWebView2_11::add_ContextMenuRequested` handler in a COM proxy. When Paprika's menu is active, the event forwards untouched; when Edge's native menu is active (via setting or `Shift + Right-Click`), Paprika's handler is bypassed (`put_Handled(FALSE)`) and an **Extensions ▸** submenu is inserted via `ICoreWebView2Environment9::CreateContextMenuItem`.
   - `Ctrl + Shift + E` uses `WindhawkUtils::SetWindowSubclassFromAnyThread` on `HwndWrapper[Paprika...]` paired with `ICoreWebView2Controller::add_AcceleratorKeyPressed` (posting out of the WebView2 callback before calling `TrackPopupMenuEx` to avoid re-entrant modal loops).
   - During `Wh_ModUninit`, a per-UI-thread `HWND_MESSAGE` cleanup window dismisses any open popup menu (`EndMenu`), destroys open extension popup windows, unregisters all WebView2 event callbacks (restoring Paprika's original handlers), releases all WebView2 COM references on their owning UI thread, and removes subclasses synchronously via `WindhawkUtils::RemoveWindowSubclassFromAnyThread`.

### Why This Approach Holds Up Across Paprika Updates

- **No Paprika-specific offsets or patching:** The mod never hooks `Paprika.dll` internals, WPF visual trees, or private Chromium symbols. As long as Paprika hosts WebView2, Paprika updates will not break it.
- **Immutable COM ABI:** Every hooked interface (`ICoreWebView2Environment*`, `ICoreWebView2_11`, `ICoreWebView2_13`, `ICoreWebView2Profile7`) is a published, versioned Microsoft COM contract whose IIDs and vtable layouts remain stable across WebView2 Runtime updates.
- **Compile-time vtable verification:** Every inline COM vtable slot is verified against `Microsoft.Web.WebView2.Core.dll` metadata and enforced with `static_assert(offsetof(...))`, preventing silent ABI mismatches without requiring external WebView2 SDK headers.
- **Zero external dependencies:** Self-contained C++23 using only standard Windows/COM libraries (`ole32`, `shell32`, `comctl32`) and built-in `%windir%\System32\tar.exe`, compiling cleanly under Windhawk's Clang toolchain with zero warnings.
