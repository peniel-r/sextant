<div align="center">

<img src="assets/sextant.svg" width="96" height="96" alt="Sextant">

# Sextant

**A tiny native launcher for Windows 11 — apps, files, shortcuts, clipboard history, and snippets in ~6 MB of RAM.**

![Platform](https://img.shields.io/badge/platform-Windows%2011-0078D4)
![Language](https://img.shields.io/badge/language-C3%200.8.7-555)
![Binary](https://img.shields.io/badge/binary-~500%20KB-2ea44f)
![Memory](https://img.shields.io/badge/memory-%3C%2050%20MB%20budget-0369A1)
![License](https://img.shields.io/badge/license-MIT-green)

![Sextant searching apps, commands, folders, and files](docs/images/search.png)

</div>

One small standalone executable instead of Flow Launcher, AutoHotkey, and Ditto. Press <kbd>Alt</kbd>+<kbd>Space</kbd>, type a few letters, press <kbd>Enter</kbd>.

- **Finds apps** from the Start menu and Microsoft Store — by fuzzy match, initials (`vsc`), or without accents — and learns what you pick for each query.
- **Finds files and folders** through the Windows Search index, or automatically through [Everything](https://www.voidtools.com) when it is running for instant whole-drive results. Drag any file result straight into another app.
- **Web search fallback** opens your query in your default browser with a selectable search engine (DuckDuckGo by default, plus Google, Brave Search, Bing, Kagi, Startpage, Wikipedia, GitHub, YouTube, or Off) — automatically first when nothing local matches, or web-only with `?`.
- **Global shortcuts for apps**, including <kbd>CapsLock</kbd> combinations. Pressing an app's shortcut focuses its window if it is already open, or launches it.
- **Clipboard history** for text, images, videos (still-frame preview), and file lists — kept locally for 90 days or up to 1 GB by default, with split-pane previews.
- **Snippets** for reusable text blocks, searchable by name or keyword, with optional live keyword expansion as you type in any app.
- **21 built-in themes** from Brim, with Windows 11 Acrylic, Glass, and Mica backdrops, adjustable transparency, and automatic contrast enforcement.
- **Tiny and idle when unused**: ~500 KB static binary, Direct2D + DirectComposition rendering with no timers, 0% idle CPU between interactions, and strictly under [50 MB of private memory](budgets.json).
- **Private by design**: no accounts, no telemetry, no extensions, and **no network access**. Password-manager clips marked as private are never stored.

## Screenshots

| Clipboard history & split preview | Instant-apply settings & glass themes |
| :---: | :---: |
| ![Clipboard history with image preview](docs/images/clipboard.png) | ![Settings in the Aurora glass theme](docs/images/settings.png) |
| Searchable history of copied images, text, and files with dimensions and timestamps. | 21 compiled-in themes, Windows 11 backdrops, clipboard limits, and shortcut bindings. |

## Keys

| Shortcut | Action |
| --- | --- |
| <kbd>Alt</kbd>+<kbd>Space</kbd> | Open or close Sextant (customizable in Settings) |
| <kbd>↑</kbd> <kbd>↓</kbd> <kbd>PgUp</kbd> <kbd>PgDn</kbd> <kbd>Tab</kbd> | Move selection through results |
| <kbd>Enter</kbd> | Launch app, open file/video, paste clip or snippet, or change setting |
| `f` + <kbd>Space</kbd> | Search files and folders only (alias customizable in Settings) |
| `?` + query | Search the web only with your chosen search engine |
| <kbd>Ctrl</kbd>+<kbd>K</kbd> | Open the App Shortcuts panel (<kbd>Enter</kbd> records a shortcut for the selected app) |
| <kbd>Ctrl</kbd>+<kbd>,</kbd> | Open Settings (<kbd>←</kbd> and <kbd>→</kbd> cycle themes, backdrops, transparency, and text color live) |
| <kbd>Ctrl</kbd>+<kbd>N</kbd> / <kbd>Ctrl</kbd>+<kbd>E</kbd> | In Snippets: create a new snippet or edit the selected one |
| <kbd>Shift</kbd>+<kbd>Del</kbd> | Permanently delete the selected clip or snippet |
| <kbd>Ctrl</kbd>+<kbd>Enter</kbd> | Paste a copied video file (while <kbd>Enter</kbd> opens it in your player) or save in the snippet editor |
| <kbd>Esc</kbd> | Return from a subview (saving snippet edits) or close the window |

> [!NOTE]
> Everything works with the keyboard alone, with Windows Contrast themes, with `"Animation effects"` or `"Transparency effects"` turned off, and with UI Automation screen readers. <kbd>CapsLock</kbd> tapped alone behaves normally; Sextant installs a low-level keyboard hook **only** while a <kbd>CapsLock</kbd> shortcut is bound, a shortcut is being recorded, or live snippet expansion is turned on — and never logs or writes keystrokes anywhere.

## Iconography

Sextant uses a two-tier vector icon system designed for crispness at every Windows DPI scale (`100%`–`225%+`) without bundling external icon fonts or image packs:

### Application Mark

| Icon | Asset & Generator | Design Details |
| :---: | --- | --- |
| <img src="assets/sextant.svg" width="56" height="56" alt="Sextant app icon"> | [`assets/sextant.svg`](assets/sextant.svg)<br>`assets/sextant.ico` (`tools/icon.ps1`) | A brass navigational sextant (`#F0B448`, round-capped 3 px limb and arms) beneath a guiding apex star (`#FAF6EE`) on a deep night-sky disc (`#262E5C`). Uses a self-contained circular silhouette so it reads identically on light and dark taskbars, Start menus, and result rows from `16 px` up to `256 px`. |

### Built-In Symbolic UI Glyphs

All interface symbols are drawn procedurally in Direct2D (`src/ui/widgets.c3`, `draw_icon`) as `12 px` drawings centered on a `16×16` grid, using `1 px` physical-pixel-snapped hairlines (`hair()`, `crisp()`) with round line caps. Third-party app or file icons whose pixels lack `3:1` contrast against their row surface automatically receive a contrast plate behind them (`Tone.is_lost_on` in `src/look/color.c3`).

| Glyph | Kind | Reference | Where It Appears |
| :---: | --- | --- | --- |
| <img src="docs/icons/search.svg" width="24" height="24" alt="Search"> | `SEARCH` | [`docs/icons/search.svg`](docs/icons/search.svg) | Leading prompt glyph in the seamless search bar across Apps, Shortcuts, Clipboard, and Snippets views |
| <img src="docs/icons/clipboard.svg" width="24" height="24" alt="Clipboard"> | `CLIPBOARD` | [`docs/icons/clipboard.svg`](docs/icons/clipboard.svg) | Built-in **Clipboard history** command row in the launcher |
| <img src="docs/icons/lines.svg" width="24" height="24" alt="Text and snippets"> | `LINES` | [`docs/icons/lines.svg`](docs/icons/lines.svg) | Built-in **Snippets** command row, snippet entries, and copied plain-text clips |
| <img src="docs/icons/sliders.svg" width="24" height="24" alt="Settings"> | `SLIDERS` | [`docs/icons/sliders.svg`](docs/icons/sliders.svg) | Built-in **Sextant settings** command row |
| <img src="docs/icons/globe.svg" width="24" height="24" alt="Web search"> | `GLOBE` | [`docs/icons/globe.svg`](docs/icons/globe.svg) | Web search fallback and `?` web-only result row |
| <img src="docs/icons/image.svg" width="24" height="24" alt="Image clip"> | `IMAGE` | [`docs/icons/image.svg`](docs/icons/image.svg) | Copied bitmap/screenshot entries in Clipboard history |
| <img src="docs/icons/files.svg" width="24" height="24" alt="Files clip"> | `FILES` | [`docs/icons/files.svg`](docs/icons/files.svg) | Copied file, folder, and video entries in Clipboard history |
| <img src="docs/icons/warning.svg" width="24" height="24" alt="Warning"> | `WARNING` | [`docs/icons/warning.svg`](docs/icons/warning.svg) | Inline shortcut conflict, keyword validation, and status alerts (paired with text, never color alone) |

## Clipboard and Snippets

Type `clipboard` or `snippets` in the search bar to open either view, or assign dedicated global shortcuts to them via <kbd>Ctrl</kbd>+<kbd>K</kbd>.

> [!IMPORTANT]
> **Privacy & Storage**
> - Anything marked as sensitive by password managers (`ExcludeClipboardContentFromMonitorProcessing`, `Clipboard Viewer Ignore`, or `CanIncludeInClipboardHistory = 0`) is **ignored and never written to disk**.
> - Regular text you copy yourself (including passwords copied from plain text) is stored unencrypted in `%LOCALAPPDATA%\Sextant\clipboard`, protected by your Windows user profile permissions.
> - Lowering retention time or storage space deletes older clips immediately; choosing **Nothing** wipes the history on disk.

- **Limits:** Plain text is pasted without rich formatting. Texts over 8 MB are skipped, and fuzzy search scans the first 1,000 bytes of each clip. Copied files are stored as paths rather than duplicated payloads, so deleted files can no longer be pasted.
- **Videos:** Copied video files display a decoded still frame in the preview pane (inline playback is intentionally omitted to stay under the [50 MB memory budget](docs/superpowers/specs/2026-12-30-sextant-design.md#measured-before-the-start)).
- **Live snippet expansion:** Disabled by default. When enabled in Settings, choose distinct keywords you would not type inside ordinary words, such as `;mail` or `;addr`.

## Settings and Themes

Press <kbd>Ctrl</kbd>+<kbd>,</kbd>, search `sextant settings`, or right-click the tray icon next to the Windows clock. Every change applies and saves immediately to `%APPDATA%\Sextant\settings.json`:

- **Shortcut that opens Sextant** and **Start with Windows**.
- **Theme**: 21 compiled-in palettes (`As Windows`, `Dark blue`, `Light gray`, `Nord`, `Catppuccin` Latte/Frappé/Macchiato/Mocha, `Aurora`, `Capsules`, `Confetti`, `Dock`, `Ember`, `Frost`, `Graphite`, `Grove`, `Lagoon`, `Neon`, `Parchment`, `Phosphor`, `Sakura`).
- **Backdrop** (`From the theme`, `None`, `Acrylic`, `Glass`, `Mica`, `Mica, stronger`), **Transparency** (`0%`–`100%`), and **Text** (`From the theme`, `Dark`, `Light` for translucent glass over bright or dark wallpapers).
- **Clipboard retention** (`7 days` to `365 days`, or `Nothing`) and **Space limit** (`100 MB` to `5 GB`).
- **Expand snippets while typing**, **Search the web with** (`DuckDuckGo`, `Google`, `Brave Search`, `Bing`, `Kagi`, `Startpage`, `Wikipedia`, `GitHub`, `YouTube`, or `Off`), and **Word for files only** (default `f`).

> [!TIP]
> **Missing a file or hotkey?**
> - Without Everything running, Sextant queries Windows Search, which only returns folders included in **Windows Settings → Privacy & security → Searching Windows**. Install and run [Everything](https://www.voidtools.com) (1.4.1+) for instant whole-drive search with zero setup in Sextant.
> - If another launcher (such as Flow Launcher or PowerToys Run) already holds <kbd>Alt</kbd>+<kbd>Space</kbd>, close that app and restart Sextant, or right-click Sextant's tray icon → **Settings** to record a different opener shortcut.

## Performance and Budgets

Measured on the release build via `./build.ps1 bench` and enforced automatically on every `./build.ps1 check` against [`budgets.json`](budgets.json):

| Metric | Measured (`0.1.1`) | Hard Budget ([`budgets.json`](budgets.json)) |
| --- | ---: | ---: |
| Private memory — hidden in tray | ~5.9 MB | 50 MB |
| Private memory — open with app & file results | ~16.3 MB | 50 MB |
| Private memory — 3,000 clips + 4K image preview | ~13.2 MB | 50 MB |
| Idle CPU (share of one core) | < 0.16% (0.00% at rest) | 0.2% |
| Shortcut to first rendered frame | ~18 ms | 100 ms |
| Frame render time | ~9 ms | 12 ms |
| Standalone executable (`sextant.exe`) | 0.49 MB | 1.5 MB |

## Install

1. Download `sextant-<version>-windows-x64.zip` from the [latest release](https://github.com/peniel-r/sextant/releases/latest) and extract it wherever you want Sextant to live.
2. Run `sextant.exe` (the binary is unsigned, so Windows SmartScreen may ask you to confirm on first launch).
3. **Uninstall:** Turn off **Start with Windows** in Settings, right-click the tray icon → **Exit**, and delete the program folder along with `%APPDATA%\Sextant` and `%LOCALAPPDATA%\Sextant`.

## Build

Requires PowerShell 7 (`pwsh`), [C3](https://c3-lang.org) **0.8.7** (`scoop install main/c3`), and the Visual Studio Build Tools with the Windows 11 SDK (`rc.exe` and system libraries).

```powershell
pwsh -File ./build.ps1 run      # debug build with isolated data in build/data, alongside an installed copy
pwsh -File ./build.ps1 test     # unit tests + leak checks (-Filter name to run a subset)
pwsh -File ./build.ps1 check    # unit tests, AddressSanitizer, and release budget benchmarks
pwsh -File ./build.ps1 release  # package dist/sextant-<version>-windows-x64.zip + SHA-256
pwsh -File ./build.ps1 install  # build release and install to %LOCALAPPDATA%\Programs\sextant
```

Run `Get-Help ./build.ps1` for all build tasks, and see [`AGENTS.md`](AGENTS.md#commands) for isolated UI preview flags (`--data`, `--show`, `--quiet`, `--type`, `--view`, `--look`).

## Documentation

| Document | Contents |
| --- | --- |
| **[Design Specification](docs/superpowers/specs/2026-12-30-sextant-design.md)** | Why Sextant exists, non-goals, [visual layout & material rules](docs/superpowers/specs/2026-12-30-sextant-design.md#what-the-user-sees), [search, Everything, clipboard, snippet & theme decisions](docs/superpowers/specs/2026-12-30-sextant-design.md#behavior), [pre-build memory/time measurements](docs/superpowers/specs/2026-12-30-sextant-design.md#measured-before-the-start), and [architecture trade-offs](docs/superpowers/specs/2026-12-30-sextant-design.md#approaches) |
| **[Implementation Plan](PLAN.md)** | Step-by-step milestone log (steps 1–11), risk spikes, multi-monitor & scaling verification notes, and confirmed constraints |
| **[Architecture & Contributor Guide](AGENTS.md)** | Development commands, `--look` simulation flags, [codebase module map](AGENTS.md#where-things-are) (`src/data`, `src/look`, `src/render`, `src/ui`, `src/win`), and [threading, memory, animation & accessibility rules](AGENTS.md#rules) |
| **[Resource Budgets](budgets.json)** | Machine-readable memory, CPU, latency, frame-time, and binary-size thresholds enforced by `tools/bench.ps1` |

## License

[MIT](LICENSE) © 2026 Peniel
