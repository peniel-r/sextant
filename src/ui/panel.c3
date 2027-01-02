// The panel with the shortcuts of apps, recording one, and what happens when it is pressed.
module sextant::app;
import sextant::files, sextant::keys, sextant::look, sextant::placeholders, sextant::render, sextant::shell, sextant::system, sextant::shortcuts, sextant::ui, sextant::win;
import sextant::clipboard, sextant::clips, sextant::snippets, std::collections::list, std::math;

enum View { SEARCH, SHORTCUTS, CLIPBOARD, SNIPPETS, EDIT, SETTINGS, ASK }

const int OPEN_ID = 1;        // Of the shortcut that opens the window
const int FIRST_ID = 100;     // Of the shortcuts that Windows finds
const int ID_TO_TRY = 99;
const float VIEW_WAY = 72;    // Of one view that replaces another (V7)

struct Recording
{
	bool is_on;
	bool is_opener;  // It will open Sextant and not an app
	float shown;     // 0 to 1, while it fades
	String app;      // Its id. Owned, as is the rest
	String name;
	String problem;  // Why the last one cannot be taken
}

fn void show_view(View view) => @pool() // What was typed and chosen stays
{
	if (view == app.view) return;
	String place = place_at(app.current);
	bool is_back = view == app.home || is_writing();
	app.view = view;
	app.filter = ALL;
	app.slide.set(is_back ? -VIEW_WAY : VIEW_WAY); // Deeper comes from the right
	app.slide.aim(0, look::seconds_for(VIEW_WAY, app.look.is_animated));
	app.is_dirty = true;
	if (is_writing()) return; // The list stays as it is below it
	if (view == SETTINGS) enter_settings();
	search();
	choose_place(place);
}

fn void show_shortcuts()
{
	if (!app_at(app.current)) app.query.init(""); // What was typed was for a file or the web, so it would find no app
	show_view(SHORTCUTS);
}

// ---- Recording

fn void record(sz row)
{
	App* one = app_at(row);
	if (!one) return;
	app.current = row;
	app.recording.is_opener = false;
	begin_recording(one.id, one.name);
}

fn void record_opener()
{
	app.recording.is_opener = true;
	begin_recording("", "opening Sextant");
}

fn void begin_recording(String id, String name)
{
	files::set_text(&app.recording.app, id);
	files::set_text(&app.recording.name, name);
	files::set_text(&app.recording.problem, "");
	app.recording.is_on = true;
	app.is_dirty = true;
	if (!listen()) files::set_text(&app.recording.problem, "Windows does not let Sextant see the keys");
}

fn void end_recording()
{
	if (!app.recording.is_on) return;
	app.recording.is_on = false;
	app.is_dirty = true;
	listen();
}

fn void on_recorded(Shortcut keys) => @pool()
{
	if (!app.recording.is_on) return;
	String problem = problem_with(keys);
	files::set_text(&app.recording.problem, problem);
	app.is_dirty = true;
	if (problem.len > 0) return;
	app.recording.is_on = false;
	if (app.recording.is_opener)
	{
		app.settings.open = keys;
		settings_changed();
		if (!bind_opener()) report("Windows did not take this shortcut");
		return;
	}
	app.shortcuts.set(app.recording.app, app.recording.name, keys);
	app.must_save = true;
	bind_shortcuts();
}

fn String problem_with(Shortcut keys) // Temporary. Empty if it can be taken
{
	if (!keys.is_usable()) return "Hold Ctrl, Alt, Win or CapsLock with a letter, digit or F key";
	String text = keys.text();
	if (keys.is_same(app.settings.open)) return app.recording.is_opener ? "" : string::tformat("%s opens Sextant", text);
	Binding* other = app.shortcuts.of_keys(keys);
	if (other) return other.app == app.recording.app ? "" : string::tformat("%s already starts %s", text, other.name);
	if (keys.caps) return ""; // Windows does not know these, so nobody can have one
	bool is_free = win::take_shortcut(app.window, ID_TO_TRY, keys);
	win::leave_shortcut(app.window, ID_TO_TRY);
	return is_free ? "" : string::tformat("%s belongs to another app or to Windows", text);
}

fn void remove_shortcut()
{
	app.shortcuts.remove(app.recording.app);
	app.must_save = true;
	app.recording.is_on = false;
	app.is_dirty = true;
	bind_shortcuts();
}

// ---- Telling Windows

fn bool listen() // For CapsLock, and for everything while recording
{
	if (!app.takes_keys) return true;
	Shortcut[shortcuts::MOST + 1] ours;
	sz count;
	if (app.settings.open.caps) ours[count++] = app.settings.open;
	foreach (&one : app.shortcuts.all) if (one.keys.caps) ours[count++] = one.keys;
	List{String} keywords;
	keywords.init(mem);
	defer keywords.free();
	if (app.settings.expands_snippets) foreach (&one : app.snippets.all) keywords.push(one.keyword);
	return win::watch_keys(app.window, ours[:count], app.recording.is_on, keywords.array_view());
}

fn void expand_changed() // Snippets have other keywords now
{
	if (app.settings.expands_snippets) listen();
}

fn void on_expand(sz at) => @pool() // Its last letter did not arrive, the others are there
{
	if (at < 0 || at >= app.snippets.all.len()) return;
	Snippet* one = app.snippets.all.get_ref(at);
	const ushort BACKSPACE_KEY = 8;
	sz letters;
	foreach (c : one.keyword) if ((c & 0xC0) != 0x80) letters++;
	for (sz i = 1; i < letters; i++) win::tap(BACKSPACE_KEY);
	if (placeholders::asked(one.text).len > 0)
	{
		begin_asking(one, false);
		app.wanted_view = ASK;
		app.is_wanted = true;
		return;
	}
	Filled filled = fill_in(one.text, {});
	app.has_put_snippet = true;
	clipboard::start_pasting(app.window, win::front(), TEXT, filled.text, "", filled.after);
}

fn bool bind_opener() // The shortcut that opens the window. False if it could not be had
{
	if (!app.takes_keys) return true;
	win::leave_shortcut(app.window, OPEN_ID);
	return listen() && (app.settings.open.caps || win::take_shortcut(app.window, OPEN_ID, app.settings.open));
}

fn sz bind_shortcuts() // Returns how many could not be had
{
	if (!app.takes_keys) return 0;
	sz missing;
	for (int i = 0; i < app.bound; i++) win::leave_shortcut(app.window, FIRST_ID + i);
	app.bound = (int)app.shortcuts.all.len();
	foreach (int i, &one : app.shortcuts.all)
	{
		if (!one.keys.caps && !win::take_shortcut(app.window, FIRST_ID + i, one.keys)) missing++;
	}
	if (!listen()) missing++;
	return missing;
}

fn void on_shortcut(sz i) // Its place in the list
{
	const double PATIENCE = 3; // While an app is starting, pressing again does not start a second one
	if (i < 0 || i >= app.shortcuts.all.len()) return;
	Binding* one = app.shortcuts.all.get_ref(i);
	if (one.app.starts_with(OWN))
	{
		app.wanted_view = view_of(one.app);
		app.is_wanted = true;
		return;
	}
	if (one.app.starts_with(system::PREFIX))
	{
		want_command(one.app);
		return;
	}
	if (app.is_open) close();
	if (shell::focus_app(one.app)) return;
	double now = win::seconds();
	if (app.started == i && now - app.started_at < PATIENCE) return;
	app.started = i;
	app.started_at = now;
	if (!shell::start_app(one.app))
	{
		@pool() { win::notify(app.window, string::tformat("%s could not be started", one.name)); };
	}
}

fn void on_caps_shortcut(Shortcut keys)
{
	foreach (i, &one : app.shortcuts.all)
	{
		if (!one.keys.is_same(keys)) continue;
		on_shortcut(i);
		return;
	}
}

// ---- Drawing

fn void draw_recording(Box area) // A question in the middle, over the veil (M6)
{
	Recording* r = &app.recording;
	if (r.shown == 0) return;
	Palette* p = &app.look.solid;
	Box box = { area.x + (area.width - 420) / 2, area.y + (area.height - 150) / 2, 420, 150 };
	bool is_fading = r.shown < 1;
	if (is_fading) render::layer(area, r.shown);
	if (r.is_on)
	{
		app.parts.top = app.parts.all.len(); // Nothing below can be used
		add_part({ .action = NOTHING, .role = BUTTON, .box = { 0, 0, WIDTH, HEIGHT } }, "");
	}
	render::fill(box, p.pastel, 8);
	render::outline(box, p.is_contrast ? p.text : p.hairline, 8, p.is_contrast ? 2 : hair());
	@pool()
	{
		Binding* now = app.shortcuts.of_app(r.app);
		String title = string::tformat("Press a shortcut for %s", r.name);
		String detail = r.is_opener ? string::tformat("It has %s now.", app.settings.open.text()) : now ? string::tformat("It has %s now.", now.keys.text()) : "For example, hold CapsLock and press a letter.";
		if (r.is_on) add_part({ .action = RECORDING, .role = TEXT, .box = { box.x + 14, box.y + 12, box.width - 28, 24 } }, r.problem.len > 0 ? r.problem : title);
		render::text(title, { box.x + 14, box.y + 12, box.width - 28, 24 }, p.text, { .size = 14, .is_strong = true });
		if (r.problem.len > 0)
		{
			draw_icon(WARNING, { box.x + 12, box.y + 42, 20, 20 }, p.negative);
			render::text(r.problem, { box.x + 38, box.y + 43, box.width - 52, 40 }, p.negative, { .wraps = true });
		}
		else
		{
			render::text(detail, { box.x + 14, box.y + 42, box.width - 28, 20 }, p.muted);
		}
		float x = box.right() - 14 - 116;
		button(CANCEL, { x, box.bottom() - 46, 116, 32 }, "Cancel", "Esc", r.is_on);
		if (now) button(REMOVE, { x - 124, box.bottom() - 46, 116, 32 }, "Remove", "Del", r.is_on);
	};
	if (is_fading) render::unlayer();
}

fn void button(Action action, Box box, String text, String key, bool is_usable)
{
	Palette* p = &app.look.solid;
	ulong id = is_usable ? add_part({ .action = action, .role = BUTTON, .box = box, .takes_focus = true }, text) : 0;
	plate(id, box, 6, BUTTON, false);
	render::text(text, { box.x + 12, box.y, box.width - 24, box.height }, p.text);
	float width = render::text_size(key, { .size = 12 }).x;
	render::text(key, { box.right() - 12 - width, box.y, width + 2, box.height }, p.muted, { .size = 12 });
}