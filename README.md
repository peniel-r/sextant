# Sextant

A small launcher for Windows 11. Press Alt+Space, type a few letters, press Enter.

- **Finds apps** from the Start menu and the Store, also by initials (`vsc`) or without accents, and learns what you pick for which letters.
- **Finds files and folders** by the words in their names, as far as Windows Search has them in its index. Drag one into another app to copy it there.
- **Shortcuts for apps**, also with CapsLock held down. They bring the app to the front, or start it.
- **Small.** One program that needs nothing else, stays far below 50 MB, and does nothing while you don't use it.
- **Private.** No account, no telemetry, no network access.

The clipboard and snippets are [planned](PLAN.md).

## Keys

| | |
| --- | --- |
| Alt+Space | Open, close |
| Up, Down, Page Up, Page Down | Choose |
| Enter | Start the chosen app, open the chosen file |
| `f` and a space | Only files and folders |
| Ctrl+K | Shortcuts of apps. Enter records one for the chosen app |
| Esc | Back, close |

CapsLock pressed alone works as always. Windows shows Sextant every key while a shortcut with CapsLock is set or one is being recorded, and only then. No key is kept.

A file is missing? Windows may not have its folder in the index: Settings, Privacy & security, Searching Windows. A letter or word other than `f` can be set as `files` in `%APPDATA%\Sextant\settings.json`, for example `"files": "file"`. With `""` there is none.

If another app has Alt+Space, close that app, or change `open` in `%APPDATA%\Sextant\settings.json`, for example to `"Ctrl+Space"`. Then start Sextant again. A right click on its icon next to the clock has "Start with Windows" and "Exit".

## Build

Needs [C3](https://c3-lang.org) 0.8.7 (`scoop install main/c3`) and the Build Tools of Visual Studio with the Windows SDK.

```powershell
./build.ps1 run      # next to an installed one, with settings of its own
./build.ps1 check    # tests, AddressSanitizer and budgets
./build.ps1 install  # for this user
```

`Get-Help ./build.ps1` lists the rest. The [design](docs/superpowers/specs/2026-12-30-sextant-design.md) says why things are as they are.
