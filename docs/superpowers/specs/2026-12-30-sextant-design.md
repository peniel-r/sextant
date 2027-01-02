# Sextant: design

Approved as a plan on 2026-12-30, with the name, the limits of the clipboard and snippets confirmed in comments. Points marked **(call)** were decided while writing this down. What is done and what is next is in [PLAN.md](../../../PLAN.md).

## Why

One small program instead of Flow Launcher, AutoHotkey and Ditto: it starts apps, finds files, keeps what was copied and pastes snippets. It does what Tinycast does on a Mac, as far as the analysis of 2026-12-30 lists it, and looks like [AppDesign](../../../../AppDesign/README.md).

**Not wanted:** accounts, telemetry, network access, extensions, Raycast import, quicklinks, hosted builds, other systems than Windows 11.

**It has failed if** it needs more than 50 MB, if it costs anything while nobody uses it, if it keeps a password that its program marked as private, or if typing has to wait for a search.

## What the user sees

```text
┌ pastel ─────────────────────────────┐
│   Search…                           │
├─────────────────────────────────────┤
│ ▌Zed                  App   Caps+Z  │
│  zed-notes.md         File          │
├ frost ──────────────────────────────┤
│ Enter Open                 Actions  │
└─────────────────────────────────────┘
```

| Part | Behaves | Rule |
| --- | --- | --- |
| Window | Alt+Space fades it in where it is, and again closes it. So does Esc, or a click elsewhere | V6: a shortcut is no origin |
| Search field | On the same surface as the results, without a well of its own, separated by a hairline. It always has the keyboard while the window is open | Against M3 and M4, like Tinycast and Raycast |
| Results | Rows of glaze on pastel. The current one is filled with the accent color | M2, M5, M7 |
| Footer | Frost over the acrylic of Windows, 90% opaque, unless a theme or the user wants it otherwise | M4 |
| Keyboard, contrast theme, "Animation effects" off | Everything works | W1 to W4 |

**(call)** The current row is moved by the arrow keys while the field keeps the focus, as in every launcher. Screen readers are told about the current row.

**(call)** An icon that cannot be seen on its row, such as a white one in the light theme, gets a plate behind it (W4). In a contrast theme nothing is veiled while a shortcut is recorded; the question has a thick frame instead (W1).

## Behavior

- **Apps** come from the Apps folder of Windows, which has both the Start menu and the Store. Fuzzy search; what was picked for the same letters before comes first.
- **Shortcuts for apps** are recorded in a panel, combinations with CapsLock included. A shortcut focuses the app, or starts it. One that is taken is reported and not stored.
- **Actions** of the chosen result are in a menu of Windows (W8), with Ctrl+K, the menu key or a right click. It waits while messages go on, so the result is looked up again before anything is done with it. Copying closes the window, as what was copied is wanted elsewhere. **(call)** Moving to the Recycle Bin has no key: Shift+Del deletes for good in the Explorer, and a file is too much to lose by a slip. Windows asks first if the file would not fit into the bin. Running as administrator is offered for the same apps as in the menu of Windows itself: programs, also those in a package, but not other apps of the Store. Windows asks before it does it, on a thread of ours, and no is an answer, not an error. The panel with all shortcuts has Ctrl+Shift+K since then.
- **Files** come from the index of Windows Search. `f` and a space searches only files; aliases can be changed. A result can be dragged into another app. The search runs on a thread of its own, behind one interface: `start(text)`, and an answer as a message. There is one search at a time, and an answer that nobody wants any more is ignored, so nothing has to be cancelled. Files in folders that programs fill, such as `build` or `node_modules`, come last. **(call)** Files come after the apps, because they arrive later and must not push away what Enter would open. Files opened before are known at once, so they are ranked like apps.
- **Everything** (voidtools.com) is asked instead of Windows Search while it runs, by the messages of its SDK, without its library. Nothing is bundled, installed or set. **(call)** It knows whole drives, where the newest files are those that programs write all day. So the folders of programs, now also `AppData`, `Windows` and `Program Files`, are asked for on their own, and only if there are fewer than 40 others. If it is not ready or refuses, Windows Search is asked. If it does not answer for 2 seconds, too, and then it is left alone for a minute.
- **Windows itself:** what it can do and the pages of its settings are found like apps, so they learn and can have shortcuts like them. There are many, and nobody has installed them: so they are not in the list before something is typed, unless they were used, and an app that fits as well comes first. **(call)** Signing out, restarting and shutting down ask with a message box of Windows (W8), where Cancel is chosen at first; Windows asks itself before it empties its bin. Locking and sleeping cost nothing, so they do not ask. The window stays open for the volume, as one press is rarely enough. Programs are never forced to close.
- **Calculator:** if what was typed is a calculation, its result is the first one. It is known at once, so nothing that arrives later takes its place. Most of what is typed is a name, so whatever could be one has no result: a number or a unit alone, `7-zip`, `2027-03-01`, and a function without brackets. **(call)** Enter copies and Ctrl+Enter pastes, as in other launchers. A number is copied without marks between its thousands, and a date in the short form of Windows. Temperatures are converted, but not added, as nobody can know if a difference was meant. There are no currencies: their rates would need the network.
- **Web search:** what is typed also offers a search on the web after the local results, or alone with `?` in front, and becomes the first result when nothing local fits. That is only known once the apps are read and the search for files has answered, so until then it is not offered: otherwise a file could take its place just before Enter. `?` means this only in the search, not in the clipboard, the snippets or the shortcuts. Enter asks Windows to open the URL in the user's browser, so Sextant itself still never uses the network. The engine (DuckDuckGo at first, or Google, Brave Search, Bing, Kagi, Startpage, Wikipedia, GitHub, YouTube, or Off) is chosen in the settings.
- **Clipboard:** text, images and lists of files, on disk in `%LOCALAPPDATA%\Sextant`, for 90 days and up to 1 GB, both adjustable. Never what carries `ExcludeClipboardContentFromMonitorProcessing`, `Clipboard Viewer Ignore`, or `CanIncludeInClipboardHistory` with 0. It is read once it has been quiet for 100 ms, because many programs change it several times for one copy. **(call)** The history is not encrypted, as Windows protects the folder of a user from others. Files are kept as paths, not as copies.
- **Pinned clips** come first, in the order they were pinned, and stay there when they are pasted or copied again. Neither age nor space deletes them, and they do not count towards the space, or a few large ones would push out everything else. **(call)** Keeping "Nothing" deletes them, too: who chooses that wants nothing left on the disk. Ctrl+F shows only text, links, images or files, until the window is opened again. A link is a text that is nothing but a web address.
- **Copied videos** show a still frame. Enter opens the player, Ctrl+Enter pastes the file. **(call)** Known by the end of its name.
- **Snippets** are written in the app and found by name or keyword. Enter pastes into the app that was in front. Expanding a keyword while typing anywhere is off at first. **(call)** The editor saves when it closes, whatever closes it. A snippet without a text is not kept.
- **Placeholders** in snippets are filled in when one is pasted or copied: dates, the time, the clipboard, and values that a form asks for. What is none of them stays as it was written, as snippets are often code with braces. What is filled in is not looked at again. **(call)** `{clipboard}` means what another program has copied last, and not the snippet that was pasted just before, which is on the clipboard, too. The caret gets to `{cursor}` with the left arrow key, as no other way works in every program; that fails where a program changes the text on its own. If a keyword was typed somewhere and there is something to ask for, the form opens and the keyword is already gone, also if the form is closed again.
- **Settings** are in `%APPDATA%\Sextant\settings.json` and have a view of their own. **(call)** A change counts and is saved at once, so there is no button to confirm. How much of the clipboard is kept is chosen from a menu of Windows (W8): stepping through the values would delete clips on the way.
- **Icons** of actions, states and settings are those of Oxygen from AppDesign (I1), as SVG files beside the program, since they are under the LGPL and the user has to be able to replace them. Direct2D draws each of them once for a size and a color, and the picture is kept. All of an icon has the accent color, of the theme or of Windows, against I3, which keeps it for the action: the user asked for the tint. It gets lighter or darker until it has the 4.5:1 of text, as the lines are thin. On a row that is chosen it has the color of the text there, in a contrast theme the text color (W1), and a warning keeps its own. If the user chose the color of the text on glass, the accent gets lighter or darker to suit it. **(call)** Without the files there are lines of our own for the most important ones, so the program alone is still complete (W7). Buttons in the footer have words and their key, and no icon.
- **Themes, backdrop, transparency and the color of the text** are those of Brim, chosen in the settings instead of a file. The themes are compiled in, with the names they have there. Backdrop and transparency come from the theme until the user chooses them. At first everything is as Windows is. **(call)** Only colors, backdrop and opacity are taken over; fonts, icons and what belongs to a bar are not. Colors that could not be read are made darker or lighter, as W4 asks. **(call)** With a transparency of their own, the list is translucent too, against M2, and may be less than 90% opaque, against M4: that is what the user asked for. Then nobody can promise the contrast of W4, and the setting says so. Wells and questions stay opaque and keep the text of the theme, so a color chosen for the text only counts on glass, and not while the list is opaque. A contrast theme, or "Transparency effects" off in Windows, wins over all of it (W1). "Glass" uses a function that Windows does not document; without it, it is acrylic.

## Measured before the start

On 2026-12-30, in small programs that need 1.7 MB themselves:

| | Memory | Time |
| --- | --- | --- |
| Windows Search, called through OLE DB from C3 | 3.2 MB | 19 to 48 ms for a word, 302 ms for one letter |
| Data for dragging a file | 3.0 MB | |
| Still frame of a video | 4.2 MB, 10.9 MB for a moment | 0.3 to 0.6 s |
| Playing 1080p, decoded by the processor | 41 to 43 MB | 5.8 ms a frame |
| Playing 1440p | 67 to 70 MB | 9.7 ms a frame |

The window of Almanac needs 13 MB. So a video cannot play inside the budget. **(call)** A single letter searches only apps, as Windows Search is too slow for it.

## Approaches

| | For | Against |
| --- | --- | --- |
| **Copy what Almanac has and adapt it** | It exists, is tested, and needs 13 MB | Two copies to keep |
| A library for both | One copy | Its shape is a guess until a third app needs it. AppDesign says the same |
| An app for Lunette | Least code | No C3, and no global shortcuts, clipboard or drag |

Chosen: the first.

For files: Windows Search, because an index of our own does not fit. Drive C: has over a million files, and Everything needs about 100 MB for a million.

## Build and release

As in Almanac: `project.json` describes the build and has the version, `build.ps1` is the one command, `check` runs tests, AddressSanitizer and budgets, `publish` creates the release on GitHub. No GitHub Actions.

## Budgets

| | Limit |
| --- | --- |
| Private memory: hidden, with results, and in the clipboard | 50 MB |
| Idle | 0.2% of a core |
| From the shortcut to the first frame | 100 ms |
| A frame | 12 ms |
| Program | 1.5 MB |

## Left to the builder

The layout in detail, how results of different kinds are ordered, the format of the files, and the icons.
