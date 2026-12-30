// What the window shows and what the user does with it. frame() draws everything and lists its parts; the functions named
// on_... get what the user does. Nothing here waits.
module sextant::app;
import sextant::edit, sextant::files, sextant::look, sextant::match, sextant::picks, sextant::render, sextant::settings;
import sextant::keys, sextant::shell, sextant::shortcuts, sextant::ui, sextant::win, std::collections::list, std::math, std::sort;

const float WIDTH = 680;
const float HEADER = 56;
const float FOOTER = 40;
const float ROW = 48;
const float GAP = 2;
const int ROWS = 8; // That can be seen
const float LIST = ROWS * (ROW + GAP) + 10;
const float HEIGHT = HEADER + LIST + FOOTER;
const int ICON = 32;
const sz MOST = 60; // Results

struct Found
{
	sz app; // Its place in the list of apps
	int score;
	long picked;
}

struct State
{
	win::Window window;
	Settings settings;
	Picks picks;
	bool has_picked; // Something has to be saved when the window closes
	Shortcuts shortcuts;
	bool must_save;  // The shortcuts, at once
	bool takes_keys; // Tests leave the keyboard alone
	int bound;       // Shortcuts that Windows was told about
	sz started;      // The last one that started an app
	double started_at;
	win::Look look;

	bool is_open;    // Or it is on its way out, or hidden
	float shown;     // 0 to 1, while it fades
	Edit query;
	float query_scroll;
	Box query_box;   // Of the text in the field, for the mouse
	bool is_selecting;

	Apps apps;
	bool has_apps;   // They were read at least once
	bool is_reading;
	double read_at;
	bool waits_for_icons;
	List{Found} found;
	sz current;
	Spring scroll;
	String trouble;  // Shown in the footer. Owned
	View view;
	Spring slide;    // How far the list is from its place, after the view has changed
	Recording recording;

	Parts parts;
	ulong hovered;
	ulong pressed;
	bool is_moved;   // The current row was chosen with the keyboard, so screen readers are told about it
	float mouse_x;
	float mouse_y;
	Light[16] lights;
	Box clip;

	double time;
	float dt;
	Box caret;
	bool is_moving;  // Another frame is needed
	bool is_dirty;   // Something has changed
}

struct Light // Fades of hover and press
{
	ulong id;
	float hover;
	float press;
}

State app;

fn void start()
{
	app.look = win::look_now();
	app.parts.all.init(mem);
	app.found.init(mem);
	app.apps.init(mem);
	app.query.init("");
}

fn void stop()
{
	drop_pictures();
	shell::free_apps(&app.apps);
	app.found.free();
	app.parts.all.free();
	app.picks.free();
	app.query.free();
	app.shortcuts.free();
	foreach (text : (String*[]) { &app.trouble, &app.recording.app, &app.recording.name, &app.recording.problem }) files::set_text(text, "");
	app = {};
}

fn void report(String text)
{
	files::set_text(&app.trouble, text);
	app.is_dirty = true;
}

fn bool on_look_changed() // Whether it has really changed. Some programs announce other settings all the time
{
	win::Look look = win::look_now();
	if (look.is_same(&app.look)) return false;
	app.look = look;
	app.is_dirty = true;
	return true;
}

// ---- Opening and closing. The window fades where it is: a shortcut is no origin (V6)

fn void open()
{
	app.is_open = true;
	app.is_dirty = true;
	app.shown = app.look.is_animated ? 0.25f : 1; // The first picture already shows something
	app.time = 0;
	app.query.init("");
	app.is_moved = false;
	app.view = SEARCH;
	app.slide.set(0);
	app.recording.shown = 0;
	app.pressed = app.hovered = 0;
	app.lights = {};
	read_apps();
	search();
}

fn void close()
{
	end_recording();
	app.is_open = false;
	app.is_dirty = true;
	if (!app.look.is_animated) app.shown = 0;
}

fn void read_apps() // Again after a minute: something may have been installed
{
	const double OLD = 60;
	if (app.is_reading || (app.has_apps && win::seconds() - app.read_at < OLD)) return;
	app.is_reading = shell::start_reading(app.window);
}

// ---- What the threads send

fn void on_apps(Apps* fresh) // Takes them over
{
	app.is_reading = false;
	app.read_at = win::seconds();
	defer mem::free(fresh);
	if (fresh.len() == 0 && app.has_apps) // Nothing was read. What we have is better
	{
		shell::free_apps(fresh);
		return;
	}
	app.has_apps = true;
	foreach (&one : *fresh)
	{
		App* old = find_app(one.id);
		if (!old) continue;
		one.picture = old.picture;
		one.is_asked = old.is_asked;
		old.picture = null;
	}
	drop_pictures();
	shell::free_apps(&app.apps);
	app.apps = *fresh;
	sort::quicksort(app.apps.array_view(), fn int(App a, App b) => compare_names(&a.key, &b.key));
	search_again();
}

fn int compare_names(Name* a, Name* b)
{
	for (int i = 0; i < a.length && i < b.length; i++) if (a.letters[i] != b.letters[i]) return (int)a.letters[i] - (int)b.letters[i];
	return (int)a.length - (int)b.length;
}

fn App* find_app(String id)
{
	foreach (&one : app.apps) if (one.id == id) return one;
	return null;
}

fn void on_icons(Icons* icons) // Takes them over
{
	app.waits_for_icons = false;
	foreach (&icon : *icons)
	{
		App* one = find_app(icon.id);
		if (!one || one.picture || icon.pixels.len == 0) continue;
		one.picture = render::picture(icon.pixels, icon.size, icon.size);
	}
	shell::free_icons(icons);
	mem::free(icons);
	app.is_dirty = true;
}

fn void drop_pictures() // Before the device goes, or when the scale changes
{
	foreach (&one : app.apps)
	{
		if (one.picture) render::free_picture(&one.picture);
		one.is_asked = false;
	}
}

fn void ask_for_icons() // Of the rows that can be seen
{
	if (app.waits_for_icons || !app.window) return;
	String[ROWS + 2] ids;
	sz count;
	sz first = math::max((sz)0, (sz)(app.scroll.value / (ROW + GAP)));
	for (sz i = first; i < app.found.len() && i < first + ids.len; i++)
	{
		App* one = app.apps.get_ref(app.found[i].app);
		if (one.picture || one.is_asked) continue;
		one.is_asked = true;
		ids[count++] = one.id;
	}
	if (count > 0) app.waits_for_icons = shell::start_icons(app.window, ids[:count], (int)math::round(ICON * render::scale()));
}

// ---- Searching

fn void search()
{
	app.found.clear();
	app.current = 0;
	app.scroll.set(0);
	app.is_dirty = true;
	String typed = app.query.str().trim();
	Name wanted = match::prepare(typed);
	@pool()
	{
		String small = typed.to_lower_tcopy();
		foreach (i, &one : app.apps)
		{
			Found found = { .app = i };
			if (typed.len > 0)
			{
				found.score = match::score(&one.key, &wanted);
				if (found.score == 0) continue;
				found.score += app.picks.bonus(small, one.id);
			}
			else if (app.view == SHORTCUTS)
			{
				found.picked = app.shortcuts.of_app(one.id) ? 1 : 0; // Those that have one come first
			}
			else
			{
				found.picked = app.picks.last_of(one.id); // What was used last comes first
			}
			app.found.push(found);
		}
	};
	sort::quicksort(app.found.array_view(), &compare_found);
	while (app.view == SEARCH && app.found.len() > MOST) (void)app.found.pop();
}

fn int compare_found(Found a, Found b) // The list of apps is in the order of the names, so its place decides at last
{
	if (a.score != b.score) return a.score > b.score ? -1 : 1;
	if (a.picked != b.picked) return a.picked > b.picked ? -1 : 1;
	return a.app < b.app ? -1 : a.app > b.app ? 1 : 0;
}

fn void search_again() => @pool() // After the apps were read. The same one stays chosen
{
	String id = app.current < app.found.len() ? app.apps[app.found[app.current].app].id.tcopy() : "";
	bool was_moved = app.is_moved;
	search();
	if (!was_moved) return;
	foreach (i, found : app.found) if (app.apps[found.app].id == id) choose(i);
}

fn void choose(sz row)
{
	sz count = app.found.len();
	if (count == 0) return;
	app.current = math::clamp(row, 0, count - 1);
	float top = (float)app.current * (ROW + GAP);
	float to = app.scroll.target;
	float room = LIST - 10;
	if (top < to) to = top;
	if (top + ROW + GAP > to + room) to = top + ROW + GAP - room;
	scroll_to(to);
}

fn void scroll_to(float target)
{
	float most = math::max(0.0f, (float)app.found.len() * (ROW + GAP) - (LIST - 10));
	target = math::clamp(target, 0.0f, most);
	app.scroll.aim(target, look::seconds_for(target - app.scroll.value, app.look.is_animated));
	app.is_dirty = true;
}

fn void run(sz row)
{
	if (app.view == SHORTCUTS)
	{
		record(row);
		return;
	}
	if (row >= app.found.len()) return;
	App* one = app.apps.get_ref(app.found[row].app);
	app.picks.add(app.query.str(), one.id);
	app.has_picked = true;
	if (!shell::start_app(one.id))
	{
		@pool() { report(string::tformat("%s could not be started", one.name)); };
		return;
	}
	report("");
	close();
}

fn void act(Part* part, bool by_mouse) // For the mouse and for screen readers
{
	switch (part.action)
	{
		case RESULT: run((sz)part.value);
		case OPEN: run(app.current);
		case SHORTCUTS: show_view(SHORTCUTS);
		case BACK: show_view(SEARCH);
		case REMOVE: remove_shortcut();
		case CANCEL: end_recording();
		default: break;
	}
}

fn ulong focus() // What the keyboard is at. The field keeps the keys, but the chosen row is what matters
{
	if (app.recording.is_on) return ui::id_of(RECORDING);
	if (app.is_moved && app.found.len() > 0) return ui::id_of(RESULT, app.current);
	return ui::id_of(FIELD);
}

// ---- Mouse and keyboard

fn bool on_mouse_move(float x, float y) // Whether something has to be drawn
{
	app.mouse_x = x;
	app.mouse_y = y;
	if (app.is_selecting)
	{
		app.query.place(query_position(x), true);
		return true;
	}
	Part* part = app.parts.at(x, y);
	ulong id = part ? part.id : 0;
	if (id == app.hovered) return app.is_dirty;
	app.hovered = id;
	return true;
}

fn void on_mouse_down(float x, float y, bool is_double)
{
	on_mouse_move(x, y);
	app.is_dirty = true;
	Part* part = app.parts.at(x, y);
	app.pressed = part ? part.id : 0;
	if (!part || part.action != FIELD) return;
	if (is_double)
	{
		app.query.select_word(query_position(x));
		return;
	}
	app.query.place(query_position(x), win::is_down(SHIFT));
	app.is_selecting = true;
}

fn void on_mouse_up(float x, float y)
{
	on_mouse_move(x, y);
	app.is_dirty = true;
	ulong pressed = app.pressed;
	app.pressed = 0;
	app.is_selecting = false;
	Part* part = app.parts.at(x, y);
	if (part && part.id == pressed) act(part, true);
}

fn void on_mouse_leave()
{
	app.hovered = 0;
	app.is_dirty = true;
}

fn void on_wheel(float lines)
{
	if (!app.recording.is_on) scroll_to(app.scroll.target - lines * 3 * (ROW + GAP));
}

fn void on_text(String text)
{
	if (app.recording.is_on) return;
	app.query.insert(text, true);
	on_typed();
}

fn void on_typed()
{
	app.is_moved = false;
	search();
}

fn bool on_key(win::Key key, bool control, bool shift)
{
	app.is_dirty = true;
	if (app.recording.is_on)
	{
		if (key == ESCAPE) end_recording();
		if ((key == DELETE || key == BACKSPACE) && app.shortcuts.of_app(app.recording.app)) remove_shortcut();
		return true;
	}
	sz row = app.current;
	switch (key)
	{
		case ESCAPE:
			if (app.view == SHORTCUTS) { show_view(SEARCH); } else { close(); }
			return true;
		case LETTER_K:
			if (!control) return false;
			show_view(app.view == SEARCH ? View.SHORTCUTS : View.SEARCH);
			return true;
		case ENTER:
			run(row);
			return true;
		case UP: row = row > 0 ? row - 1 : app.found.len() - 1; // Around at both ends
		case DOWN: row = row + 1 < app.found.len() ? row + 1 : 0;
		case TAB: row = shift ? (row > 0 ? row - 1 : app.found.len() - 1) : (row + 1 < app.found.len() ? row + 1 : 0);
		case PAGE_UP: row -= ROWS;
		case PAGE_DOWN: row += ROWS;
		default: return edit_key(key, control, shift);
	}
	app.is_moved = true;
	choose(row);
	return true;
}

fn bool edit_key(win::Key key, bool control, bool shift)
{
	Edit* edit = &app.query;
	Unit unit = control ? Unit.WORD : Unit.CHARACTER;
	switch (key)
	{
		case LEFT: edit.move(unit, false, shift);
		case RIGHT: edit.move(unit, true, shift);
		case HOME: edit.move(LINE, false, shift);
		case END: edit.move(LINE, true, shift);
		case BACKSPACE:
			edit.delete(unit, false);
			on_typed();
		case DELETE:
			edit.delete(unit, true);
			on_typed();
		case LETTER_A:
			if (!control) return false;
			edit.select_all();
		case LETTER_C:
			if (!control) return false;
			win::copy(app.window, edit.selected());
		case LETTER_X:
			if (!control) return false;
			win::copy(app.window, edit.selected());
			if (edit.selected().len > 0) edit.insert("");
			on_typed();
		case LETTER_V:
			if (!control) return false;
			@pool() { edit.insert(win::paste(app.window)); };
			on_typed();
		case LETTER_Z:
			if (!control) return false;
			edit.undo();
			on_typed();
		default: return false;
	}
	return true;
}

fn sz query_position(float x)
{
	String text = app.query.str();
	return edit::byte_of(text, render::position_at(text, QUERY_STYLE, 100000, x - app.query_box.x + app.query_scroll, 5));
}
