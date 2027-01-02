// The window and its messages. It draws only when something has changed, and otherwise sleeps until Windows wakes it.
module sextant;
import sextant::accessible, sextant::app, sextant::clipboard, sextant::clips, sextant::files, sextant::index, sextant::keys, sextant::look, sextant::render, sextant::settings, sextant::shell, sextant::system;
import sextant::win, std::os::win32, std::io, std::math, std::sort;

struct Main
{
	win::Window window;
	win::Screen screen;
	float scale;       // Physical pixels for one of ours, with the text size of Windows
	bool is_drawn;     // The device is ready
	bool is_visible;
	bool is_tracking;  // The mouse is known to be inside
	Char16 half;       // The first half of a character of two units
	uint tray_was_made;
	String folder;     // Of the settings
	bool is_apart;     // --data: with settings of its own, next to an installed one
	bool is_quiet;     // --quiet: does not take the focus, and stays when it loses it. For tests
	bool is_asking;    // A question is shown, and nothing else until it is answered
	bool is_bench;
	bool takes_keys;   // --keys: with --data, shortcuts work all the same
	bool takes_clips;  // --clipboard: with --data, what is copied is kept all the same
}

Main main_window;

fn int main(String[] arguments) @winmain
{
	Main* m = &main_window;
	bool is_shown = false;
	String typed;
	View view = SEARCH;
	for (sz i = 0; i < arguments.len; i++) // Without the name of the program: @winmain leaves it out
	{
		bool has_more = i + 1 < arguments.len;
		switch (arguments[i])
		{
			case "--data": if (has_more) m.folder = arguments[++i].copy(mem);
			case "--look": if (has_more) win::pretended = arguments[++i];
			case "--type": if (has_more) typed = arguments[++i];
			case "--show": is_shown = true;
			case "--quiet": m.is_quiet = true;
			case "--keys": m.takes_keys = true;
			case "--clipboard": m.takes_clips = true;
			case "--view":
				if (has_more) view = view_named(arguments[++i]);
			case "--bench": m.is_bench = m.is_quiet = true;
		}
	}
	m.is_apart = m.folder.len > 0;
	if (!m.is_apart && !win::is_first()) return 0;
	win::start_com();
	app::start();
	read_settings();
	if (!open_window())
	{
		win::say("Sextant could not open its window.");
		return 1;
	}
	app::app.is_apart = m.is_apart;
	app::app.takes_keys = !m.is_apart || m.takes_keys;
	app::app.takes_clips = !m.is_apart || m.takes_clips;
	if (m.is_apart) { app::bind_opener(); } else { set_up(); }
	set_up_shortcuts();
	set_up_clipboard();
	app::read_apps();
	if (is_shown) show(view);
	if (typed.len > 0) app::on_text(typed);
	int code = m.is_bench ? bench() : run();
	if (!m.is_apart) win::hide_tray(m.window);
	win::stop_watching();
	app::end_editing();
	save();
	app::stop();
	render::close();
	m.folder.free(mem);
	return code;
}

fn View view_named(String name)
{
	switch (name)
	{
		case "clipboard": return CLIPBOARD;
		case "snippets": return SNIPPETS;
		case "settings": return SETTINGS;
		default: return SEARCH;
	}
}

fn void set_up() // What only one of them can have
{
	Main* m = &main_window;
	m.tray_was_made = win::tray_was_made();
	win::show_tray(m.window);
	if (app::bind_opener()) return;
	@pool()
	{
		String text = string::tformat(`%s belongs to another app. Close that app and start Sextant again, or choose another one in the settings: right click on this icon`,
			app::app.settings.open.text());
		win::notify(m.window, text);
	};
}

fn void set_up_shortcuts()
{
	sz missing = app::bind_shortcuts();
	if (missing == 0) return;
	const String ONE = "The shortcut of one app cannot be used, because something else has it. Ctrl+Shift+K in Sextant shows them.";
	const String MANY = "The shortcuts of some apps cannot be used, because something else has them. Ctrl+Shift+K in Sextant shows them.";
	win::notify(main_window.window, missing == 1 ? ONE : MANY);
}

fn void set_up_clipboard() => @pool()
{
	Main* m = &main_window;
	String folder = m.folder;
	win::make_folder(folder);
	if (!m.is_apart) // Not in the settings, which may go to other PCs
	{
		folder = string::tformat(`%s\Sextant`, win::local_app_data());
		win::make_folder(folder);
	}
	app::load_clips(string::tformat(`%s\clipboard`, folder));
	if (!app::listen_to_clips()) win::notify(m.window, "Windows does not tell Sextant what is copied, so there is no history");
}

fn void read_settings() => @pool()
{
	Main* m = &main_window;
	if (m.folder.len == 0) m.folder = string::format(mem, `%s\Sextant`, win::app_data());
	app::app.settings.read(files::read(string::tformat(`%s\settings.json`, m.folder)));
	app::app.picks.read(files::read(string::tformat(`%s\picks.jsonl`, m.folder)));
	app::app.shortcuts.read(files::read(string::tformat(`%s\shortcuts.jsonl`, m.folder)));
	app::app.snippets.read(files::read(string::tformat(`%s\snippets.jsonl`, m.folder)));
	app::on_look_changed();
}

fn void save() => @pool()
{
	Main* m = &main_window;
	win::make_folder(m.folder);
	String path = string::tformat(`%s\settings.json`, m.folder);
	if (app::app.has_new_settings || !file::exists(path))
	{
		if (catch files::replace(path, app::app.settings.write())) app::report("The settings could not be saved");
		app::app.has_new_settings = false;
	}
	if (app::app.must_save)
	{
		app::app.must_save = false;
		if (catch files::replace(string::tformat(`%s\shortcuts.jsonl`, m.folder), app::app.shortcuts.write())) app::report("The shortcuts could not be saved");
		if (catch files::replace(string::tformat(`%s\snippets.jsonl`, m.folder), app::app.snippets.write())) app::report("The snippets could not be saved");
	}
	if (!app::app.has_picked) return;
	app::app.has_picked = false;
	(void)files::replace(string::tformat(`%s\picks.jsonl`, m.folder), app::app.picks.write());
}

// ---- The window

fn bool open_window()
{
	Main* m = &main_window;
	m.window = win::create_window(&on_message, m.is_apart ? "SextantApart" : "Sextant");
	if (!m.window) return false;
	app::app.window = m.window;
	win::set_backdrop(m.window, &app::app.look);
	put_in_place();
	m.is_drawn = @ok(render::open(m.window, physical(app::WIDTH), physical(app::HEIGHT), m.scale));
	return m.is_drawn;
}

fn uint physical(float length) => (uint)math::max(1.0f, math::round(length * main_window.scale));

fn void put_in_place() // On the screen with the pointer, a little above the middle
{
	Main* m = &main_window;
	win::Screen screen = win::screen_of_pointer();
	float scale = win::pretended_scale() > 0 ? win::pretended_scale() : screen.scale * app::app.look.text_scale;
	// On a small screen everything is a little smaller, so that nothing is cut off
	scale = math::min(scale, (float)screen.width / app::WIDTH, (float)screen.height / app::HEIGHT);
	bool is_new = scale != m.scale;
	m.scale = scale;
	int width = (int)physical(app::WIDTH);
	int height = (int)physical(app::HEIGHT);
	win::place(m.window, screen.x + (screen.width - width) / 2, screen.y + (screen.height - height) * 2 / 5, width, height);
	if (!is_new || !m.is_drawn) return;
	app::drop_pictures();
	if (catch render::resize((uint)width, (uint)height, scale)) reopen();
}

fn void reopen() // The device was lost
{
	Main* m = &main_window;
	app::drop_pictures();
	render::close();
	m.is_drawn = @ok(render::open(m.window, physical(app::WIDTH), physical(app::HEIGHT), m.scale));
	app::app.is_dirty = true;
}

fn void show(View view = SEARCH)
{
	Main* m = &main_window;
	if (m.is_asking) return;
	win::Window front = win::front();
	if (front != m.window) app::app.previous = front;
	put_in_place();
	app::open(view);
	draw(); // Before it is shown, so it never shows what was there the last time
	m.is_visible = true;
	win::show(m.window, !m.is_quiet);
}

fn void toggle()
{
	if (app::app.is_open) { app::close(); } else { show(); }
}

fn void show_wanted() // A shortcut of our own. The same one closes it again
{
	View view = app::app.wanted_view;
	app::app.is_wanted = false;
	if (!app::app.is_open)
	{
		show(view);
		// Nobody has pressed a shortcut for it, so Windows may leave the other window in front
		if (view == ASK && !main_window.is_quiet && win::front() != main_window.window) shell::bring_to_front(main_window.window);
		return;
	}
	if (app::app.view == view && app::app.home == view)
	{
		app::close();
		return;
	}
	app::end_editing();
	app::app.home = view;
	app::app.query.init("");
	app::show_view(view);
}

fn void paste() // The window goes away first, so that the other one has the keyboard
{
	Main* m = &main_window;
	Paste* p = &app::app.paste;
	p.is_wanted = false;
	app::close();
	app::app.shown = 0;
	hide_if_done();
	if (app::app.previous) shell::bring_to_front(app::app.previous);
	if (!clipboard::start_pasting(m.window, p.is_only_copied ? null : app::app.previous, p.kind, p.text, p.path, p.left)) tell_not_pasted();
}

fn void do_command() => @pool() // What Windows itself can do
{
	Main* m = &main_window;
	Command* command = system::find(app::app.command.tcopy());
	files::set_text(&app::app.command, "");
	if (!command) return;
	bool is_pretended = app::app.is_apart && !command.is_harmless(); // Then the window says so
	if (!command.stays() && !is_pretended)
	{
		app::close();
		app::app.shown = 0;
		hide_if_done();
	}
	if (command.question().len > 0)
	{
		m.is_asking = true;
		bool is_wanted = win::ask(command.question());
		m.is_asking = false;
		if (!is_wanted) return;
	}
	app::obey(command);
}

fn void tell_not_pasted() => win::notify(main_window.window, "It could not be put on the clipboard. Another app may be using it");

fn void draw()
{
	if (!main_window.is_drawn) return;
	if (catch app::frame()) reopen();
	accessible::tell();
	win::place_candidates(main_window.window, app::app.caret, main_window.scale);
}

fn void hide_if_done()
{
	Main* m = &main_window;
	if (app::app.is_open || app::app.shown > 0) return;
	m.is_visible = false;
	win::hide(m.window);
	save();
}

fn void drag() // The window goes away at once, or it would be over the place where the file should go
{
	win::release_capture();
	app::close();
	app::app.shown = 0;
	hide_if_done();
	app::on_dragged(shell::drag(main_window.window, app::app.dragged));
	save();
}

fn int run()
{
	Main* m = &main_window;
	while (true)
	{
		while (try message = win::next_message())
		{
			if (!message) return 0;
		}
		if (app::app.is_wanted) show_wanted();
		if (app::app.paste.is_wanted) paste();
		if (app::app.command.len > 0) do_command();
		if (app::app.wants_choice) app::choose_value();
		if (app::app.wants_placeholder) app::choose_placeholder();
		if (app::app.wants_filter) app::choose_filter();
		if (app::app.wants_actions) app::ask_what_to_do();
		if (app::app.must_save) save();
		if (m.is_visible && (app::app.is_dirty || app::app.is_moving))
		{
			draw();
			hide_if_done();
			if (m.is_visible && app::app.is_moving)
			{
				win::wait_for_screen(); // One frame for each picture of the screen
				continue;
			}
			if (m.is_visible && app::app.is_dirty) continue;
		}
		win::wait();
	}
}

// ---- Messages

fn Win32_LRESULT on_message(win::Window window, Win32_UINT message, Win32_WPARAM w, Win32_LPARAM l) => @pool()
{
	Main* m = &main_window;
	if (m.window == null) return win32::defWindowProcW(window, message, w, l);
	if (message == m.tray_was_made && message != 0)
	{
		win::show_tray(window);
		return 0;
	}
	float x = (float)(short)(l & 0xFFFF) / m.scale;
	float y = (float)(short)(l >> 16 & 0xFFFF) / m.scale;
	switch (message)
	{
		case win::WM_HOTKEY:
			if (w == app::OPEN_ID) { toggle(); } else { app::on_shortcut((sz)w - app::FIRST_ID); }
			return 0;
		case win::WM_SHORTCUT:
			Shortcut keys = keys::unpack((uint)w);
			if (keys.is_same(app::app.settings.open)) { toggle(); } else { app::on_caps_shortcut(keys); }
			return 0;
		case win::WM_RECORDED:
			app::on_recorded(keys::unpack((uint)w));
			return 0;
		case win::WM_LOCK:
			win::tap((ushort)keys::CAPS);
			return 0;
		case win::WM_OPEN:
			if (!app::app.is_open) show();
			return 0;
		case win::WM_TRAY:
			on_tray((uint)l & 0xFFFF);
			return 0;
		case win::WM_APPS:
			app::on_apps((Apps*)(uptr)l);
			return 0;
		case win::WM_ICONS:
			app::on_icons((Icons*)(uptr)l);
			return 0;
		case win::WM_NOT_DONE:
			app::on_not_done((Act)(int)w);
			return 0;
		case win::WM_ELEVATED:
			app::on_elevated((Elevation)(int)w);
			return 0;
		case win::WM_CLIPBOARDUPDATE:
			app::on_copied();
			return 0;
		case win::WM_CLIP:
			app::on_clip((uint)w, (Clip*)(uptr)l);
			return 0;
		case win::WM_PREVIEW:
			app::on_preview((Preview*)(uptr)l);
			return 0;
		case win::WM_NOT_PASTED:
			tell_not_pasted();
			return 0;
		case win::WM_EXPAND:
			app::on_expand((sz)w);
			return 0;
		case win::WM_RECYCLED:
			app::on_recycled((Recycled*)(uptr)l);
			return 0;
		case win::WM_CONTEXTMENU: // The menu key. A right click was handled already
			app::want_actions();
			return 0;
		case win::WM_FILES:
			app::on_files((Answer*)(uptr)l);
			return 0;
		case win::WM_ACTIVATE:
			if ((w & 0xFFFF) == 0 && !m.is_quiet && app::app.is_open) app::close();
			return 0;
		case win::WM_SYSCOMMAND:
			if ((w & 0xFFF0) == 0xF060) // Alt+F4 closes the window, not the program
			{
				app::close();
				return 0;
			}
			if ((w & 0xFFF0) == 0xF100) return 0; // Letting go of Alt after the shortcut would wait for a menu
		case win32::WM_MOUSEMOVE:
			if (!m.is_tracking)
			{
				win::track_mouse(window);
				m.is_tracking = true;
			}
			if (app::on_mouse_move(x, y)) app::app.is_dirty = true;
			if (app::app.dragged.len > 0) drag();
			return 0;
		case win32::WM_MOUSELEAVE:
			m.is_tracking = false;
			app::on_mouse_leave();
			return 0;
		case win32::WM_LBUTTONDOWN:
		case win::WM_LBUTTONDBLCLK:
			win::capture(window);
			app::on_mouse_down(x, y, message == win::WM_LBUTTONDBLCLK);
			return 0;
		case win32::WM_LBUTTONUP:
			app::on_mouse_up(x, y);
			win::release_capture();
			return 0;
		case win32::WM_RBUTTONUP:
			app::on_right_click(x, y);
			return 0;
		case win32::WM_CAPTURECHANGED:
			app::app.is_selecting = false;
			app::app.pressed = 0;
			app::app.is_dirty = true;
			return 0;
		case win32::WM_MOUSEWHEEL:
			app::on_wheel((float)(short)(w >> 16 & 0xFFFF) / 120);
			return 0;
		case win32::WM_KEYDOWN:
			if (app::on_key((win::Key)(int)w, win::is_down(CONTROL), win::is_down(SHIFT))) return 0;
		case win32::WM_CHAR:
			on_unit((Char16)w);
			return 0;
		case win32::WM_PAINT:
			win::validate(window);
			app::app.is_dirty = true;
			return 0;
		case win::WM_ERASEBKGND: return 1;
		case win::WM_NCACTIVATE: return win32::defWindowProcW(window, message, 1, l); // The backdrop stays
		case win::WM_DISPLAYCHANGE:
		case win::WM_DPICHANGED:
			if (!m.is_visible) return 0; // It gets its place when it is shown
			put_in_place();
			app::app.is_dirty = true;
			return 0;
		case win::WM_SETTINGCHANGE:
		case win32::WM_DWMCOLORIZATIONCOLORCHANGED:
		case win::WM_THEMECHANGED:
			if (!app::on_look_changed()) return 0;
			win::set_backdrop(window, &app::app.look);
			if (m.is_visible) put_in_place();
			return 0;
		case win::WM_GETOBJECT:
			Win32_LRESULT? provider = accessible::answer(window, w, l);
			if (try provider) return provider;
		case win32::WM_CLOSE:
			win32::postQuitMessage(0);
			return 0;
	}
	return win32::defWindowProcW(window, message, w, l);
}

fn void on_unit(Char16 unit)
{
	Main* m = &main_window;
	if (unit < 0x20 || unit == 0x7F) return;
	if (unit >= 0xD800 && unit < 0xDC00)
	{
		m.half = unit;
		return;
	}
	Char16[2] units = { m.half, unit };
	bool is_pair = m.half != 0 && unit >= 0xDC00 && unit < 0xE000;
	m.half = 0;
	String? text = string::tfrom_utf16(is_pair ? units[:2] : units[1:1]);
	if (try text) app::on_text(text);
}

fn void on_tray(uint event)
{
	Main* m = &main_window;
	if (event == win32::WM_LBUTTONUP && !app::app.is_open) show();
	if (event != win32::WM_RBUTTONUP) return;
	switch (win::ask_tray(m.window))
	{
		case OPEN: show();
		case SETTINGS: show(SETTINGS);
		case START_WITH_WINDOWS: win::set_starts_with_windows(!win::starts_with_windows());
		case EXIT: win32::postQuitMessage(0);
		default: break;
	}
}

// ---- Measuring, for tools/bench.ps1

fn void settle(double seconds) // Handles what the threads send
{
	double end = win::seconds() + seconds;
	while (win::seconds() < end)
	{
		while (try win::next_message());
		if (main_window.is_visible && app::app.is_dirty) draw();
		win32::sleep(5);
	}
}

fn int bench()
{
	const int TIMES = 20;
	double[TIMES] opening;
	settle(3);
	foreach (i, &took : opening)
	{
		app::app.is_open = false;
		win::hide(main_window.window);
		settle(0.1);
		double begin = win::seconds();
		show();
		*took = win::seconds() - begin;
	}
	sort::quicksort(&opening);
	settle(1);
	double begin = win::seconds();
	const int FRAMES = 200;
	double drawing;
	for (int i = 0; i < FRAMES; i++)
	{
		if (i % 20 == 0) app::on_key(PAGE_DOWN, false, false);
		double from = win::seconds();
		draw();
		drawing += win::seconds() - from;
		win::wait_for_screen();
	}
	double from = win::seconds();
	app::on_text("s");
	double search = win::seconds() - from;
	io::printfn(`{"open_ms":%.1f,"frame_ms":%.2f,"search_ms":%.2f,"apps":%d}`, opening[TIMES / 2] * 1000, drawing * 1000 / FRAMES, search * 1000, app::app.apps.len());
	return 0;
}
