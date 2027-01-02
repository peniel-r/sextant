# Plan: a small launcher for Windows 11, in C3

Its name is **Sextant**. Approved and started on 2026-12-30.

**Goal:** one app instead of Flow Launcher, AutoHotkey and Ditto, always under 50 MB of private memory.
**Left out:** Raycast import and quicklinks. Also extensions, accounts, telemetry, network access and hosted builds.
**Approach:** copy Almanac's renderer, look, text field, screen reader support and build script, then adapt them. A shared library can wait until a third app needs the same parts.

## Steps, each ending with `./build.ps1 check` passing

1. [x] **Try the risks first, in throwaway code.** Measured on 2026-12-30, each in a small program of its own that needs 1.7 MB:
   - Windows Search from C3: 3.2 MB, and 19 to 48 ms for a word. A single letter took 302 ms.
   - The data for dragging a file: 3.0 MB. An actual drag is not tried yet; that comes with step 6.
   - A still frame of a video: 4.2 MB, 10.9 MB for a moment, 0.3 to 0.6 s.
   - Playing a video: 42 MB at 1080p and 69 MB at 1440p, without the window's own 13 MB. **So there is no inline playback:** a copied video shows a still frame, and Enter opens your player.
2. [x] **Start the project.** Design document, `AGENTS.md`, `project.json`, `build.ps1` and `budgets.json`, with the tasks Almanac has. Only a person can run `publish`.
3. [x] **Window.** Alt+Space fades it in, Esc closes it. Frost header and footer, pastel list, glaze rows. One instance, a tray icon, and starting with Windows as a setting that is off at first.
   Tried by a person on 2026-12-30: Alt+Space, the menu of the tray icon, and closing by a click elsewhere.
4. [x] **Apps.** Start menu and Store apps with icons, fuzzy search, and an order that learns from what you pick.
5. [x] **Shortcuts for apps.** Record one in the Shortcuts panel (Ctrl+K), CapsLock combinations included. It focuses the app, or starts it if it isn't running. Shortcuts already taken are reported.
   Not tried yet: recording with the hands on a keyboard instead of simulated keys, and apps of the Store.
6. [x] **Files.** Results from Windows Search, `f` for files only, aliases you can change, and dragging into other apps. The search sits behind one small interface, so Everything can be added without touching the rest.
   Files opened before are found at once, all others after the apps. An actual drag works. Not tried yet: files on a network drive, and Windows Search turned off.
7. [x] **Clipboard.** Text, images and files, searchable, with previews. Kept on disk for 90 days or up to 1 GB, both adjustable. Skips what password managers mark as private.
   **Snippets** come with it, since both paste into the app you were in: write them in the app, find them by name or keyword, and Enter pastes. Expanding a keyword as you type it anywhere is a setting, off at first because it has to watch the keyboard.
   A copied video shows a still frame; Enter opens the player and Ctrl+Enter pastes the file. Folders that programs fill (`build`, `node_modules`) now come last among the files.
   Not tried yet: a real password manager (only the marks they set), copying from Office or a browser, pasting into a program that runs as administrator, expanding with other keyboard layouts, and a video actually opening in the player.
8. [x] **Finish.** Contrast theme, keyboard only, animation off, 100 to 200% scaling, README, and a zip from `release`.
   Every view in light, dark, contrast, with a yellow and a gray accent, without animation and transparency, and at 100, 150 and 200%, with `--look`. Everything with simulated keys only, and pressing the shortcut three times while it opens. Later also on a second screen at 150%, next to one at 100%: opened on one and then on the other, four times in one run. Not tried yet: switching the real settings of Windows while it runs, and a screen reader read aloud.
9. [x] **Settings.** Asked for after step 8: a view of their own, from the menu of the tray icon, with Ctrl+, and by name. Changes count at once, without starting again.
10. [x] **Everything.** If it is running, it is asked instead of Windows Search. Nothing is bundled or installed.
    Tried with a program that answers as its SDK says, also with wrong, late and no answers. And with the real one, 1.4.1.1032, in three folders. Not tried yet: the alpha of 1.5, and whole drives.
    Found on the way and fixed: next to another program that reads the clipboard, some copies were missed. And if fewer files arrived than were shown, Sextant could end or choose another file.
11. [x] **Themes, backdrop, transparency and the color of the text**, as in Brim, but chosen in the settings. Asked for after step 10.
    Tried over a busy background on two screens, at 100% and 150%: all five backdrops, switched while it was open and after closing it, and with a contrast theme and without transparency, both with `--look`. Not tried yet: Windows before 11 22H2, and all 21 themes by eye; a test measures the contrast of each.
12. [x] **Web search.** After the local results, first if there are none, or alone with `?` in front. It opens in the browser, so Sextant itself still uses no network. The engine is a setting, and can be off.
    Tried with simulated keys: results that arrive late, every view with `?`, turned off, light with a yellow accent at 150%, dark with a gray one at 100%, and contrast at 200%. Not tried yet: a screen reader read aloud, and the menu of the engines with a mouse.
13. [x] **Icons of AppDesign**, from Oxygen: in the settings, the search field, our own rows, the clipboard, snippets, web search and messages. They are files beside the program; without them it draws the most important ones itself. Asked for later: they have the accent color of the theme or of Windows.
    Tried in light, dark and contrast at 100, 125, 150 and 200%, and without the files. Not tried yet: on a second screen with another scaling.

Chosen on 2027-01-01 after comparing with Tinycast 0.23. Its code is under the AGPL, so only ideas come from there. All of it stays offline and within the budgets.

14. [x] **Actions.** Ctrl+K or a right click shows what can be done with a result: show it in the Explorer, copy the file or its path, move it to the Recycle Bin, give an app a shortcut. The panel with all shortcuts moved to Ctrl+Shift+K.
    Tried with simulated keys and clicks, and through UI Automation: every action but Open and Paste, which do what Enter does, a file that is missing, and the menu at 100, 150 and 200%. Not tried yet: a file that does not fit into the bin, network drives, files that arrive while the menu is open, and a screen reader read aloud.
15. [x] **Clipboard, continued.** Pin clips (Ctrl+P), show only one kind (Ctrl+F), and copy without pasting (Ctrl+C), which works for snippets, too.
    Tried with simulated keys: all of it, also after starting again, in light, dark and contrast at 100, 150 and 200%. Not tried yet: a pinned clip that gets too old in a real history, and a screen reader read aloud.
16. [x] **Placeholders in snippets.** Date, time, the clipboard, where the caret goes, and values that are asked for in a form.
    Tried in a text field of Windows, pasted from the window and with keywords typed there, with simulated keys. Not tried yet: where the caret goes in Office, browsers, terminals and editors that indent by themselves, more than 8 values, and a screen reader read aloud.
17. [x] **Calculator.** Numbers, units and dates while typing. No live currencies, as they need the network.
    Tried with simulated keys: a number, a unit and a date, copied and pasted into a text field of Windows. Not tried yet: a PC that writes numbers with a comma (only its tests), and a screen reader read aloud.
18. [x] **Windows itself.** Lock, sleep, volume and the like, and the pages of the Windows settings. What would be costly by mistake asks first.
    Tried for real: mute and volume, and the question before shutting down. The addresses of the pages were compared with the list that Windows has. Not tried yet, as a test only pretends them: lock, sleep, hibernate, turning off the screen, signing out, restarting, shutting down and emptying the Recycle Bin. Nor opening a page, the keys for music, and a shortcut for one of these.
19. [ ] **Windows that are open.** Find one by its title and switch to it.

## Budgets that `check` enforces

- Private memory under 50 MB: idle, with results, and while browsing the clipboard. My target for idle is 20 MB. On 2026-12-30: 6 MB hidden, 16 MB with results, 13 MB in a history of 3,000 clips with a 4K image.
- Idle 0.2% of a core, first frame after the shortcut 100 ms, program 1.5 MB.

## Good to know

- Without Everything, files that Windows doesn't index won't be found. My test found no "render" file in `D:\repo`, though Almanac has one. You can add folders in Windows' search settings.
- Flow Launcher also uses Alt+Space, so close it or choose another shortcut before step 3.

## Confirmed

- The name Sextant, and the clipboard limits of 90 days and 1 GB.
