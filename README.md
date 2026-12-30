# Sextant

A small launcher for Windows 11. Press Alt+Space, type a few letters, press Enter.

- **Finds apps** from the Start menu and the Store, also by initials (`vsc`) or without accents, and learns what you pick for which letters.
- **Finds files and folders** by the words in their names, as far as Windows Search has them in its index. If [Everything](https://www.voidtools.com) is running, Sextant asks it instead, and finds files on all drives. Drag one into another app to copy it there.
- **Shortcuts for apps**, also with CapsLock held down. They bring the app to the front, or start it.
- **Keeps what you copy**: texts, images and files, for 90 days or up to 1 GB, with a preview. Enter pastes one into the app you were in.
- **Snippets**: texts that you need again and again, found by name or keyword.
- **Small.** One program that needs nothing else, stays far below 50 MB, and does nothing while you don't use it.
- **Private.** No account, no telemetry, no network access.

What is next is in the [plan](PLAN.md).

## Keys

| | |
| --- | --- |
| Alt+Space | Open, close |
| Up, Down, Page Up, Page Down | Choose |
| Enter | Start the chosen app, open the chosen file |
| `f` and a space | Only files and folders |
| Ctrl+K | Shortcuts of apps. Enter records one for the chosen app |
| Shift+Del | Delete the chosen clip or snippet, at once and for good |
| Ctrl+, | Settings |
| Ctrl+N, Ctrl+E | In the snippets: write a new one, change the chosen one |
| Ctrl+Enter | Paste a copied video. Enter opens it |
| Esc | Back, close |

Everything works without a mouse. In the editor of a snippet, Tab goes to the next field, and Esc or Ctrl+Enter saves.

CapsLock pressed alone works as always. Windows shows Sextant every key while a shortcut with CapsLock is set, one is being recorded, or snippets expand while you type, and only then. No key is written anywhere.

## Clipboard and snippets

Type `clipboard` or `snippets` to open them, or give them a shortcut of their own with Ctrl+K.

- **Private.** What a password manager marks as private is not kept. Everything else is, also a password that you copy from a text. The history is in `%LOCALAPPDATA%\Sextant\clipboard`, not encrypted.
- **Limits.** Texts are pasted without their formatting. Texts over 8 MB are not kept, and the search looks at the first 1,000 bytes of each. Files are kept as paths, so one that you delete cannot be pasted any more.
- **Pasting** replaces what is on the clipboard.

## Settings

Press Ctrl+, in Sextant, type `sextant settings`, or right-click its icon next to the clock. A change counts at once.

- **Shortcut that opens Sextant**, for example if another app has Alt+Space.
- **Start with Windows.**
- **Theme**: 21 of them, those of Brim. "As Windows" follows its light or dark mode and its accent color. Left and Right try one after the other.
- **Backdrop**, what Windows shows behind the window: blurred (acrylic, or glass without a tint), the colors of the wallpaper (mica), or simply what is there (none).
- **Transparency**, from 0 to 100%. The higher it is, the more what is behind decides what can be read.
- **Text**: dark or light where the window is transparent, to suit what is behind it. Without transparency, the theme decides.
- **How long, and how much, of what you copy is kept.** A shorter time or less space deletes the oldest at once, and "Nothing" deletes all of it.
- **Expand snippets while typing.** Choose keywords that you never type otherwise, such as `;mail`.
- **Word for files only**, instead of `f`.

They are saved in `%APPDATA%\Sextant\settings.json`. Exit Sextant before you change that file yourself.

## Good to know

A file is missing? Windows may not have its folder in the index: Settings, Privacy & security, Searching Windows. Or install Everything (1.4.1 or newer) and let it run; there is nothing to set up in Sextant.

If another app has Alt+Space, close that app and start Sextant again, or choose another shortcut in the settings.

## Install

Unzip `sextant-…-windows-x64.zip` where it should stay, and start `sextant.exe`. It is not signed, so Windows may ask whether you trust it. To remove it, turn off "Start with Windows", choose Exit, and delete its folder, `%APPDATA%\Sextant` and `%LOCALAPPDATA%\Sextant`.

## Build

Needs [C3](https://c3-lang.org) 0.8.7 (`scoop install main/c3`) and the Build Tools of Visual Studio with the Windows SDK.

```powershell
./build.ps1 run      # next to an installed one, with settings of its own
./build.ps1 check    # tests, AddressSanitizer and budgets
./build.ps1 install  # for this user
```

`Get-Help ./build.ps1` lists the rest. The [design](docs/superpowers/specs/2026-12-30-sextant-design.md) says why things are as they are.
