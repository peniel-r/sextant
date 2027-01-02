# Sextant

A launcher for Windows 11 in C3. Read [the design](docs/superpowers/specs/2026-12-30-sextant-design.md) before you change how something works, [the plan](PLAN.md) for what is done and next, and `D:\repo\AppDesign\AGENTS.md` before you change what the user sees. Name the rule if you deviate from it.

## Commands

- `./build.ps1 test` after each change, `-Filter name` for some of them.
- `./build.ps1 check` before a commit.
- `./build.ps1 run` starts it with settings of its own in `build/data`: no shortcut and no icon in the tray, so it does not get in the way of an installed one.
- `--data folder --show --quiet --type text` shows it with a text typed, without taking the focus. `--view clipboard`, `snippets` or `settings` begins there. There, "Start with Windows" is only pretended, and so is locking, sleeping, shutting down and the like. Next to an installed one it neither listens to the clipboard nor to shortcuts, unless `--clipboard` or `--keys` says so. `--look light,accent=FFE600,scale=1.5` tries other settings of Windows: `light`, `dark`, `contrast`, `still`, `opaque`, `accent`, `scale`.

## Never

- Commit, push, make a repository on GitHub or publish a release without being asked.
- Add GitHub Actions or another hosted build.
- Raise a budget, disable a warning or skip a check to make something pass.
- Keep what a program has marked as private on the clipboard.
- Use the network.

## Where things are

| | |
| --- | --- |
| `src/data` | Matching, what was picked, shortcuts, settings, files, `clips.c3`, `snippets.c3`, `placeholders.c3` what stands in braces in them, `typing.c3` the last letters typed, `calculator.c3` numbers, units and dates, `system.c3` what Windows itself can do and the pages of its settings, `actions.c3` what can be done with a result, `svg.c3` which drawing of an icon fits. Knows nothing of windows. Every change needs a test |
| `src/look` | Colors and springs of AppDesign, and `themes.c3`, those of Brim. The `id` of a theme or backdrop is saved, so it never changes |
| `src/render` | The only place that knows Direct2D. Interfaces are called by their slot; compare with the headers of the SDK |
| `src/ui` | `app.c3` what the user does, `results.c3` files among the results, `sums.c3` what the calculator says, `system.c3` Windows itself among the apps, `deeds.c3` the menu of actions and doing them, `panel.c3` shortcuts of apps, `history.c3` clips and pasting, `editor.c3` writing a snippet, `asking.c3` its placeholders and the form for values, `preferences.c3` the settings, `draw.c3` one frame, `widgets.c3`. `edit.c3` and `parts.c3` need no window |
| `icons/oxygen` | The symbolic icons, from `D:\repo\AppDesign\icons` with `take.ps1 -OneColor`. They stay files beside the program: that is what their license asks for. `ICON_FILES` in `widgets.c3` names them |
| `src/win` | Windows: messages, tray, the apps and their icons, `index.c3` Windows Search, `everything.c3` Everything, if it is running, `clipboard.c3` reading and pasting, `pictures.c3` images in bands so that they never fill our memory, `keyboard.c3` the hook for CapsLock and keywords, `switch.c3` finding the window of an app, `power.c3` lock, sleep, shut down and volume, UI Automation |

## Rules

- Everything that is drawn and can be used goes through `add_part`. So mouse, keyboard and screen readers get it at the same time.
- Draw only when something changed (`is_dirty`, `is_moving`). No timers.
- What can take longer than a frame runs on a thread that ends afterwards. It sends its result to the window as a message, and the window owns it from then on.
- A spring for what moves, `fade` for color. Set only `target` and `rate` midway.
- Memory of a frame or a message comes from `tmem`. A `List` needs `init(mem)`, or it takes temporary memory. Texts of a struct are changed with `files::set_text`.
- The thread of the keyboard hook takes no memory and never waits: every key of every program passes through it.
- A test that copies something saves the clipboard of the person first and puts it back.
- Say after a change what you did not try, with the list in AppDesign.
