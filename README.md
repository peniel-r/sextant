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
- **Actions for every result** with <kbd>Ctrl</kbd>+<kbd>K</kbd> or a right click: show it in Explorer, copy the file or its path, move it to the Recycle Bin, run an app as administrator, or give it a shortcut.
- **Calculator** while you type: `12% of 80`, `sqrt(2)*3`, `5 ft 3 in in cm`, `72 f in c`, `today + 3 weeks`, `days until 24 dec`. <kbd>Enter</kbd> copies the result, <kbd>Ctrl</kbd>+<kbd>Enter</kbd> pastes it. It uses the decimal mark of Windows, `GB` counts in thousands and `GiB` in 1024s, gallons, pints and cups are those of the US, and there are no currencies, as those would need the network.
- **Windows itself**: lock, sleep, turn off the screen, sign out, restart, shut down, empty the Recycle Bin, volume and music, and over 60 pages of the Windows settings, also by other words (`reboot`, `wifi`, `dark mode`). Signing out, restarting, shutting down and emptying the bin ask first. Each can have a global shortcut.
- **Web search fallback** opens your query in your default browser with a selectable search engine (DuckDuckGo by default, plus Google, Brave Search, Bing, Kagi, Startpage, Wikipedia, GitHub, YouTube, or Off) — automatically first when nothing local matches, or web-only with `?`.
- **Global shortcuts for apps**, including <kbd>CapsLock</kbd> combinations. Pressing an app's shortcut focuses its window if it is already open, or launches it.
- **Clipboard history** for text, images, videos (still-frame preview), and file lists — kept locally for 90 days or up to 1 GB by default, with split-pane previews. Pin what you need again and again, or show only text, links, images or files.
- **Snippets** for reusable text blocks, searchable by name or keyword, with optional live keyword expansion as you type in any app, and placeholders for dates, the clipboard and values it asks you for.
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
| <kbd>Ctrl</kbd>+<kbd>K</kbd>, right click or the menu key | Show what can be done with the selected result |
| <kbd>Ctrl</kbd>+<kbd>Enter</kbd> | Show the selected file or app in Explorer |
| <kbd>Ctrl</kbd>+<kbd>C</kbd> / <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>C</kbd> | Copy the selected file, clip or snippet without pasting it (if no text is selected in the search field) / copy the path of a file |
| <kbd>Ctrl</kbd>+<kbd>P</kbd> / <kbd>Ctrl</kbd>+<kbd>F</kbd> | In the clipboard history: pin the selected clip to the top, or unpin it / show only one kind |
| <kbd>Enter</kbd> / <kbd>Ctrl</kbd>+<kbd>Enter</kbd> on a calculation | Copy / paste the result |
| <kbd>Ctrl</kbd>+<kbd>K</kbd> in the snippet editor | Insert a placeholder |
| <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>K</kbd> | Open the App Shortcuts panel (<kbd>Enter</kbd> records a shortcut for the selected app) |
| <kbd>Ctrl</kbd>+<kbd>,</kbd> | Open Settings (<kbd>←</kbd> and <kbd>→</kbd> cycle themes, backdrops, transparency, and text color live) |
| <kbd>Ctrl</kbd>+<kbd>N</kbd> / <kbd>Ctrl</kbd>+<kbd>E</kbd> | In Snippets: create a new snippet or edit the selected one |
| <kbd>Shift</kbd>+<kbd>Del</kbd> | Permanently delete the selected clip or snippet |
| <kbd>Ctrl</kbd>+<kbd>Enter</kbd> in the clipboard or the snippet editor | Paste a copied video file (while <kbd>Enter</kbd> opens it in your player) or save in the snippet editor |
| <kbd>Esc</kbd> | Return from a subview (saving snippet edits) or close the window |

> [!NOTE]
> Everything works with the keyboard alone, with Windows Contrast themes, with `"Animation effects"` or `"Transparency effects"` turned off, and with UI Automation screen readers. <kbd>CapsLock</kbd> tapped alone behaves normally; Sextant installs a low-level keyboard hook **only** while a <kbd>CapsLock</kbd> shortcut is bound, a shortcut is being recorded, or live snippet expansion is turned on — and never logs or writes keystrokes anywhere.

## Iconography

Apps and files show their own icons. Everything else has symbolic ones, drawn from vectors so that they are crisp at every scale of Windows:

### Application Mark

| Icon | Asset & Generator | Design Details |
| :---: | --- | --- |
| <img src="assets/sextant.svg" width="56" height="56" alt="Sextant app icon"> | [`assets/sextant.svg`](assets/sextant.svg)<br>`assets/sextant.ico` (`tools/icon.ps1`) | A brass navigational sextant (`#F0B448`, round-capped 3 px limb and arms) beneath a guiding apex star (`#FAF6EE`) on a deep night-sky disc (`#262E5C`). Uses a self-contained circular silhouette so it reads identically on light and dark taskbars, Start menus, and result rows from `16 px` up to `256 px`. |

### Symbolic Icons

The symbolic icons are SVG files of KDE's [Oxygen](https://invent.kde.org/frameworks/oxygen-icons), in [`icons/oxygen`](icons/oxygen/NOTICE.md) beside `sextant.exe`. Direct2D draws each one in the accent color of the theme, or of Windows if the theme is **As Windows**, from the drawing nearest to the physical size (`16`, `22`, `24` or `32 px`), and only at whole multiples, so its lines stay sharp. You can replace any of the files.

| Icon | Where It Appears |
| --- | --- |
| `zoom` | The search field, in every view |
| `edit-paste`, `text-field`, `configure` | The built-in rows **Clipboard history**, **Snippets** and **Sextant settings** |
| `internet-amarok` | Web search |
| `format-justify-left`, `viewimage`, `document-multiple`, `videoclip-amarok` | Copied text, images, files and videos |
| `window-pin` | Pinned clips |
| `formula` | Calculator |
| `system-lock-screen`, `system-suspend`, `system-hibernate`, `system-log-out`, `system-reboot`, `system-shutdown`, `trash-empty`, `player-volume`, `player-volume-muted`, `media-playback-start`, `media-skip-forward`, `media-skip-backward` | What Windows itself can do. The pages of its settings have `configure` |
| `dialog-warning` | Shortcut conflicts and other messages, always with words |
| `configure-shortcuts`, `system-run`, `format-fill-color`, `dialog-layers`, `edit-opacity`, `format-text-color`, `clock`, `drive-harddisk`, `edit-rename`, `internet-amarok`, `folder` | The rows of the settings, from top to bottom |

Without the folder, `sextant.exe` still works alone. It then draws the most important icons itself, as `1 px` lines (`draw_lines` in `src/ui/widgets.c3`):

<img src="docs/icons/search.svg" width="24" height="24" alt="Search"> <img src="docs/icons/clipboard.svg" width="24" height="24" alt="Clipboard"> <img src="docs/icons/lines.svg" width="24" height="24" alt="Text and snippets"> <img src="docs/icons/sliders.svg" width="24" height="24" alt="Settings"> <img src="docs/icons/globe.svg" width="24" height="24" alt="Web search"> <img src="docs/icons/image.svg" width="24" height="24" alt="Image"> <img src="docs/icons/files.svg" width="24" height="24" alt="Files"> <img src="docs/icons/warning.svg" width="24" height="24" alt="Warning">

App and file icons whose pixels lack `3:1` contrast against their row get a plate behind them (`Tone.is_lost_on` in `src/look/color.c3`).

## Clipboard and Snippets

Type `clipboard` or `snippets` in the search bar to open either view, or assign dedicated global shortcuts to them via <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>K</kbd>.

> [!IMPORTANT]
> **Privacy & Storage**
> - Anything marked as sensitive by password managers (`ExcludeClipboardContentFromMonitorProcessing`, `Clipboard Viewer Ignore`, or `CanIncludeInClipboardHistory = 0`) is **ignored and never written to disk**.
> - Regular text you copy yourself (including passwords copied from plain text) is stored unencrypted in `%LOCALAPPDATA%\Sextant\clipboard`, protected by your Windows user profile permissions.
> - Lowering retention time or storage space deletes older clips immediately; choosing **Nothing** wipes the history on disk.

- **Limits:** Plain text is pasted without rich formatting. Texts over 8 MB are skipped, and fuzzy search scans the first 1,000 bytes of each clip. Copied files are stored as paths rather than duplicated payloads, so deleted files can no longer be pasted.
- **Pinned clips** are never deleted for their age or for space, and take none from the others. Only <kbd>Shift</kbd>+<kbd>Del</kbd>, or keeping **Nothing**, deletes them.
- **Videos:** Copied video files display a decoded still frame in the preview pane (inline playback is intentionally omitted to stay under the [50 MB memory budget](docs/superpowers/specs/2026-12-30-sextant-design.md#measured-before-the-start)).
- **Placeholders in snippets:** <kbd>Ctrl</kbd>+<kbd>K</kbd> in the snippet editor inserts one. Anything else in braces is pasted as it is written.

  | Placeholder | Becomes |
  | --- | --- |
  | `{date}`, `{time}`, `{day}` | The date, the time and the day of the week, as Windows writes them |
  | `{date+7}`, `{date-1}`, `{day+1}` | The same, so many days later or earlier |
  | `{date:yyyy-MM-dd}`, `{time:HH:mm}` | In a [format](https://learn.microsoft.com/windows/win32/intl/day--month--year--and-era-format-pictures) of your own, also as `{date+7:d MMMM}` |
  | `{clipboard}` | The text that was copied last |
  | `{ask:Name}`, `{ask:Name=Ada}` | A value that Sextant asks for before it pastes, with a suggestion if you like. The same name is asked for once; up to 8 |
  | `{cursor}` | Nothing, but the caret goes there |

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

| Metric | Measured (`0.1.6`) | Hard Budget ([`budgets.json`](budgets.json)) |
| --- | ---: | ---: |
| Private memory — hidden in tray | ~5.9 MB | 50 MB |
| Private memory — open with app & file results | ~18.5 MB | 50 MB |
| Private memory — 3,000 clips + 4K image preview | ~13.7 MB | 50 MB |
| Idle CPU (share of one core) | < 0.16% (0.00% at rest) | 0.2% |
| Shortcut to first rendered frame | ~18 ms | 100 ms |
| Frame render time | ~9 ms | 12 ms |
| Standalone executable (`sextant.exe`) | 0.60 MB | 1.5 MB |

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

[MIT](LICENSE) © 2026 Peniel. The icons in `icons/oxygen` are from [Oxygen](https://invent.kde.org/frameworks/oxygen-icons) by KDE, under the LGPL 3 or later: see the [third-party notices](THIRD_PARTY_NOTICES.md).
