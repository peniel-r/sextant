// What the window shows and what the user does with it. frame() draws everything and lists its parts; the functions named
// on_... get what the user does. Nothing here waits.
module sextant::app;
import sextant::edit, sextant::files, sextant::look, sextant::match, sextant::picks, sextant::placeholders, sextant::render, sextant::settings;
import sextant::clips, sextant::index, sextant::keys, sextant::query, sextant::snippets, sextant::shell, sextant::shortcuts, sextant::ui, sextant::win, std::collections::list, std::math, std::sort;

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

enum FoundKind { APP, FILE, CLIP, SNIPPET, WEB, SUM }

struct Found
{
	FoundKind kind;
	sz at;     // Its place in the list of its kind
	int group; // Everything of a lower one comes first. Files arrive later, so they are not in the first
	int score;
	long picked;
}

struct State
{
	win::Window window;
	win::Window previous; // Was in front before. Gets what is pasted
	Settings settings;
	bool has_new_settings; // They have to be saved
	Setting setting;  // The row that has the keyboard
	Spring[2] knobs;  // Of the switches
	bool wants_choice; // A menu has to open
	bool wants_actions; // The same, with what can be done with the chosen one
	Point actions_at;  // Where it was clicked. Left of the window: with the keyboard or the button
	bool is_apart;    // For tests, next to an installed one
	bool pretends_to_start;
	bool takes_clips; // Tests leave the clipboard alone
	bool listens;     // To the clipboard
	Picks picks;
	bool has_put_snippet; // On the clipboard, as the last of what we have put there
	bool has_picked; // Something has to be saved when the window closes
	Shortcuts shortcuts;
	bool must_save;  // The shortcuts and the snippets, at once
	Clips clips;
	Filter filter;     // Which kind of them is shown
	bool wants_filter; // A menu has to open
	bool is_reading_clip;
	String clip_folder; // Where their files are. Owned
	Paste paste;
	long preview_id;    // The clip that the picture is of, or will be of
	void* preview;
	Point preview_size;
	bool waits_for_preview;
	String command; // That Windows has to do. Owned
	Sum sum; // If what was typed is a calculation
	Snippets snippets;
	Edit[placeholders::MOST_ASKED] fields; // Of the snippet that is written, or the values for one
	Asking asking;
	bool wants_placeholder; // A menu has to open
	Field field;        // The one that has the keyboard
	sz editing;         // Its place in the list. -1: a new one
	Box content_box;
	float content_scroll;
	sz shown_caret;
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
	List{File} files;
	String wanted;   // What to find files for, or empty. Owned
	String answered; // What the last answer was for. Owned
	bool is_finding;
	bool is_index_broken;
	List{Found} found;
	sz current;
	Spring scroll;
	bool can_drag;   // The mouse button went down on a file
	Point pressed_at;
	String dragged;  // The path of a file that has to follow the mouse from now on. Owned
	String trouble;  // Shown in the footer. Owned
	View view;
	View home;       // The window was opened with it, so Esc closes it there
	View wanted_view; // A shortcut wants it
	bool is_wanted;
	Spring slide;    // How far the list is from its place, after the view has changed
	Recording recording;

	Parts parts;
	ulong hovered;
	ulong pressed;
	bool is_moved;   // The current row was chosen with the keyboard, so screen readers are told about it
	float mouse_x;
	float mouse_y;
	Light[16] lights;
	Glyph[96] glyphs;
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
	app.parts.all.init(mem);
	app.found.init(mem);
	app.apps.init(mem);
	app.files.init(mem);
	app.query.init("");
}

fn void stop()
{
	drop_pictures();
	shell::free_apps(&app.apps);
	foreach (&one : app.files) files::set_text(&one.path, "");
	app.files.free();
	app.found.free();
	app.parts.all.free();
	app.picks.free();
	app.query.free();
	app.shortcuts.free();
	app.clips.free();
	app.snippets.free();
	foreach (&edit : app.fields) edit.free();
	foreach (text : (String*[]) { &app.trouble, &app.wanted, &app.answered, &app.dragged, &app.clip_folder, &app.paste.text, &app.paste.path, &app.asking.text, &app.asking.name, &app.sum.shown, &app.sum.plain, &app.command, &app.recording.app, &app.recording.name, &app.recording.problem }) files::set_text(text, "");
	app = {};
}

fn void report(String text)
{
	files::set_text(&app.trouble, text);
	app.is_dirty = true;
}

fn bool on_look_changed() // Whether it has really changed. Some programs announce other settings all the time
{
	win::Look look = win::look_now(&app.settings.taste);
	if (look.is_same(&app.look)) return false;
	app.look = look;
	app.is_dirty = true;
	return true;
}

// ---- Opening and closing. The window fades where it is: a shortcut is no origin (V6)

fn void open(View view = SEARCH)
{
	app.is_open = true;
	app.is_dirty = true;
	app.shown = app.look.is_animated ? 0.25f : 1; // The first picture already shows something
	app.time = 0;
	app.query.init("");
	app.is_moved = false;
	app.view = app.home = view;
	app.filter = ALL;
	app.slide.set(0);
	app.recording.shown = 0;
	app.pressed = app.hovered = 0;
	app.lights = {};
	report("");
	if (view == SETTINGS)
	{
		enter_settings();
		app.is_moved = false;
	}
	read_apps();
	remember_files();
	search();
}

fn void close()
{
	end_recording();
	end_editing();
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

fn void on_apps(Apps* fresh) => @pool() // Takes them over
{
	String place = place_at(app.current);
	app.is_reading = false;
	app.read_at = win::seconds();
	defer mem::free(fresh);
	if (fresh.len() == 0 && app.has_apps) // Nothing was read. What we have is better
	{
		shell::free_apps(fresh);
		return;
	}
	app.has_apps = true;
	add_own(fresh);
	add_system(fresh);
	foreach (&one : *fresh)
	{
		App* old = find_app(one.id);
		if (!old) continue;
		one.picture = old.picture;
		one.tone = old.tone;
		one.is_asked = old.is_asked;
		old.picture = null;
	}
	drop_pictures();
	shell::free_apps(&app.apps);
	app.apps = *fresh;
	sort::quicksort(app.apps.array_view(), fn int(App a, App b) => compare_names(&a.key, &b.key));
	search_again(place);
}

const String OWN = "sextant:"; // Ids of what is no app, but found like one and can have a shortcut
const String OWN_CLIPBOARD = "sextant:clipboard";
const String OWN_SNIPPETS = "sextant:snippets";
const String OWN_SETTINGS = "sextant:settings";

fn void add_own(Apps* apps)
{
	foreach (pair : (String[2][]) { { "Clipboard history", OWN_CLIPBOARD }, { "Snippets", OWN_SNIPPETS }, { "Sextant settings", OWN_SETTINGS } })
	{
		App one = { .key = match::prepare(pair[0]) };
		files::set_text(&one.name, pair[0]);
		files::set_text(&one.id, pair[1]);
		apps.push(one);
	}
}

fn View view_of(String id) => id == OWN_CLIPBOARD ? View.CLIPBOARD : id == OWN_SNIPPETS ? View.SNIPPETS : View.SETTINGS;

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
		if (icon.pixels.len == 0) continue;
		Tone* tone;
		void** picture = picture_of(icon.place, &tone);
		if (!picture || *picture) continue;
		*picture = render::picture(icon.pixels, icon.size, icon.size);
		*tone = look::tone_of(icon.pixels);
	}
	shell::free_icons(icons);
	mem::free(icons);
	app.is_dirty = true;
}

fn void** picture_of(String place, Tone** tone)
{
	if (place.starts_with(shell::APPS))
	{
		App* one = find_app(place[shell::APPS.len..]);
		if (!one) return null;
		*tone = &one.tone;
		return &one.picture;
	}
	foreach (&one : app.files)
	{
		if (one.path != place) continue;
		*tone = &one.tone;
		return &one.picture;
	}
	return null;
}

fn void drop_pictures() // Before the device goes, or when the scale changes
{
	drop_preview();
	drop_glyphs();
	foreach (&one : app.apps)
	{
		if (one.picture) render::free_picture(&one.picture);
		one.is_asked = false;
	}
	foreach (&one : app.files)
	{
		if (one.picture) render::free_picture(&one.picture);
		one.is_asked = false;
	}
}

fn void ask_for_icons() => @pool() // Of the rows that can be seen
{
	if (app.waits_for_icons || !app.window) return;
	String[ROWS + 2] places;
	sz count;
	sz first = math::max((sz)0, (sz)(app.scroll.value / (ROW + GAP)));
	for (sz i = first; i < app.found.len() && i < first + places.len; i++)
	{
		App* one = app_at(i);
		File* file = file_at(i);
		if (!one && !file) continue;
		if (one ? one.picture || one.is_asked || is_ours(one.id) : file.picture || file.is_asked) continue;
		if (one) one.is_asked = true;
		if (file) file.is_asked = true;
		places[count++] = place_at(i);
	}
	if (count > 0) app.waits_for_icons = shell::start_icons(app.window, places[:count], (int)math::round(ICON * render::scale()));
}

// ---- Searching

fn void search()
{
	app.found.clear();
	app.current = 0;
	if (app.view != SETTINGS) app.scroll.set(0); // Apps may arrive while the settings are shown
	app.is_dirty = true;
	bool is_search = app.view == SEARCH;
	Query q = query_now();
	String typed = q.text;
	Name wanted = match::prepare(typed);
	find_files(is_search && q.scope != WEB ? typed : "");
	@pool()
	{
		String small = typed.to_lower_tcopy();
		if (is_search && q.scope != WEB) add_found_files(&q, small);
		if (app.view == CLIPBOARD) add_found_clips(&wanted);
		if (app.view == SNIPPETS || (is_search && q.scope == ALL && typed.len > 0)) add_found_snippets(&wanted);
		bool has_apps = app.view == SHORTCUTS || (is_search && q.scope == ALL);
		foreach (i, &one : app.apps)
		{
			if (!has_apps) break;
			Found found = { .at = i };
			if (typed.len > 0)
			{
				found.score = score_of(one, &wanted);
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
			if (one.is_system && typed.len == 0 && found.picked == 0) continue; // There are too many of them
			app.found.push(found);
		}
	};
	sz others = app.found.len();
	if (is_search && q.scope == ALL && solve(typed)) app.found.push({ .kind = SUM, .group = -1 }); // Known at once, so it stays the first
	sort::quicksort(app.found.array_view(), &compare_found);
	bool is_early = q.scope == ALL && others == 0 && is_waiting(); // It would be the first, until something arrives and takes its place
	bool has_web = is_search && app.settings.web != OFF && typed.len > 0 && q.scope != FILES && !is_early;
	sz limit = has_web ? MOST - 1 : MOST;
	while (is_search && app.found.len() > limit) (void)app.found.pop();
	if (has_web) app.found.push({ .kind = WEB, .group = 3 });
}

fn int compare_found(Found a, Found b) // The lists are in a good order already, so the place in them decides at last
{
	if (a.group != b.group) return a.group < b.group ? -1 : 1;
	if (a.score != b.score) return a.score > b.score ? -1 : 1;
	if (a.picked != b.picked) return a.picked > b.picked ? -1 : 1;
	if (a.kind != b.kind) return a.kind.ordinal < b.kind.ordinal ? -1 : 1;
	return a.at < b.at ? -1 : a.at > b.at ? 1 : 0;
}

// After apps were read or files were found. The same one stays chosen: its place has to be taken before the lists change,
// as the rows still point into the old ones
fn void search_again(String place)
{
	bool was_moved = app.is_moved;
	search();
	if (was_moved) choose_place(place);
}

fn void choose_place(String place)
{
	sz row = row_of(place);
	if (row >= 0) choose(row);
}

fn sz row_of(String place) // -1: it is not among the results
{
	for (sz i = 0; i < app.found.len(); i++)
	{
		bool is_it;
		@pool() { is_it = place_at(i) == place; };
		if (is_it) return i;
	}
	return -1;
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
	float content = app.view == SETTINGS ? (float)SETTING_COUNT * (SETTING_ROW + GAP) - GAP : (float)app.found.len() * (ROW + GAP);
	float most = math::max(0.0f, content - (LIST - 10));
	target = math::clamp(target, 0.0f, most);
	app.scroll.aim(target, look::seconds_for(target - app.scroll.value, app.look.is_animated));
	app.is_dirty = true;
}

fn void run(sz row)
{
	if (is_web_at(row))
	{
		open_web();
		return;
	}
	if (is_sum_at(row))
	{
		paste(row, true);
		return;
	}
	if (Clip* clip = clip_at(row))
	{
		if (clip.is_video()) { open_clip(clip); } else { paste(row); }
		return;
	}
	if (snippet_at(row))
	{
		paste(row);
		return;
	}
	if (app.view == SHORTCUTS)
	{
		record(row);
		return;
	}
	if (File* file = file_at(row))
	{
		open_file(file);
		return;
	}
	App* one = app_at(row);
	if (!one) return;
	app.picks.add(app.query.str(), one.id);
	app.has_picked = true;
	if (one.id.starts_with(OWN))
	{
		View view = view_of(one.id);
		app.query.init("");
		show_view(view);
		return;
	}
	if (one.is_system)
	{
		want_command(one.id);
		return;
	}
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
		case OPEN: if (app.view == SETTINGS) { change(app.setting); } else { run(app.current); }
		case SETTINGS: show_view(SETTINGS);
		case SETTING: change((Setting)(int)part.value);
		case SHORTCUTS: show_shortcuts();
		case BACK: go_back();
		case DELETE_ONE: delete_one(app.current);
		case NEW: begin_editing(-1);
		case EDIT: edit_current();
		case PASTE: paste(app.current);
		case FILL_IN: finish_asking();
		case PLACEHOLDER: app.wants_placeholder = true;
		case FIELD: if (is_writing()) app.field = (Field)(int)part.value;
		case REMOVE: remove_shortcut();
		case CANCEL: end_recording();
		case ACTIONS: want_actions();
		case FILTER: app.wants_filter = true;
		default: break;
	}
	if (by_mouse && app.view == SETTINGS) app.is_moved = false; // No ring after a click (W3)
}

fn void edit_current()
{
	if (snippet_at(app.current)) begin_editing(app.found[app.current].at);
}

fn void go_back() // Closes the window where it began
{
	if (app.view == EDIT)
	{
		leave_editor();
	}
	else if (app.view == app.home)
	{
		close();
	}
	else if (app.view == ASK)
	{
		show_view(app.asking.from);
	}
	else
	{
		if (app.view != SHORTCUTS) app.query.init("");
		show_view(app.home);
	}
}

fn ulong focus() // What the keyboard is at. The field keeps the keys, but the chosen row is what matters
{
	if (app.recording.is_on) return ui::id_of(RECORDING);
	if (is_writing()) return ui::id_of(FIELD, (int)app.field);
	if (app.view == SETTINGS) return ui::id_of(SETTING, app.setting.ordinal);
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
		if (is_writing())
		{
			app.fields[(int)app.field].place(field_position(x, y), true);
			return true;
		}
		app.query.place(query_position(x), true);
		return true;
	}
	const float DELIBERATE = 5; // A click that slips is still a click
	if (app.can_drag && math::abs(x - app.pressed_at.x) + math::abs(y - app.pressed_at.y) > DELIBERATE) begin_drag();
	Part* part = app.parts.at(x, y);
	ulong id = part ? part.id : 0;
	if (id == app.hovered) return app.is_dirty;
	app.hovered = id;
	return true;
}

fn void begin_drag()
{
	app.can_drag = false;
	File* file = file_at(app.current);
	if (!file) return;
	app.pressed = 0;
	files::set_text(&app.dragged, file.path);
}

fn void on_dragged(bool is_taken)
{
	foreach (&one : app.files) if (is_taken && one.path == app.dragged) learn(one);
	files::set_text(&app.dragged, "");
}

fn void on_mouse_down(float x, float y, bool is_double)
{
	on_mouse_move(x, y);
	app.is_dirty = true;
	Part* part = app.parts.at(x, y);
	app.pressed = part ? part.id : 0;
	if (part && part.action == RESULT && file_at((sz)part.value))
	{
		app.current = (sz)part.value;
		app.is_moved = true; // It stays the current one when files arrive
		app.can_drag = true;
		app.pressed_at = { x, y };
	}
	if (!part || part.action != FIELD) return;
	if (is_writing())
	{
		if (app.field != (Field)(int)part.value) // Its text is only in place after the next frame
		{
			app.field = (Field)(int)part.value;
			return;
		}
		Edit* edit = &app.fields[(int)app.field];
		if (is_double) { edit.select_word(field_position(x, y)); return; }
		edit.place(field_position(x, y), win::is_down(SHIFT));
		app.is_selecting = true;
		return;
	}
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
	app.can_drag = false;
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
	if (app.view == EDIT)
	{
		app.content_scroll -= lines * 60;
		app.is_dirty = true;
		return;
	}
	if (!app.recording.is_on && app.view != ASK) scroll_to(app.scroll.target - lines * 3 * ((app.view == SETTINGS ? SETTING_ROW : ROW) + GAP));
}

fn void on_text(String text)
{
	if (app.recording.is_on) return;
	if (is_writing())
	{
		app.fields[(int)app.field].insert(text, true);
		app.is_dirty = true;
		return;
	}
	if (app.view == SETTINGS)
	{
		on_setting_text(text);
		app.is_dirty = true;
		return;
	}
	app.query.insert(text, true);
	on_typed();
}

fn void on_edited(Edit* edit)
{
	if (edit == &app.query) on_typed();
	if (app.view == SETTINGS) take_alias();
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
	if (app.view == ASK) return on_asking_key(key, control, shift);
	if (app.view == EDIT) return on_editor_key(key, control, shift);
	bool is_list_of_ours = app.view == CLIPBOARD || app.view == SNIPPETS;
	sz row = app.current;
	switch (key)
	{
		case ESCAPE:
			go_back();
			return true;
		case LETTER_K:
			if (!control) return false;
			if (!shift) { want_actions(); } else if (app.view == SHORTCUTS) { go_back(); } else { show_shortcuts(); }
			return true;
		default: break;
	}
	if (app.view == SETTINGS && key != COMMA) return on_setting_key(key, control, shift);
	switch (key)
	{
		case COMMA:
			if (!control) return false;
			if (app.view == SETTINGS) { go_back(); } else { show_view(SETTINGS); }
			return true;
		case LETTER_N:
			if (!control || app.view != SNIPPETS) return false;
			begin_editing(-1);
			return true;
		case LETTER_F:
			if (!control || app.view != CLIPBOARD) return false;
			app.wants_filter = true;
			return true;
		case LETTER_P:
			if (!control || !clip_at(row)) return false;
			pin(row);
			return true;
		case LETTER_E:
			if (!control || app.view != SNIPPETS) return false;
			edit_current();
			return true;
		case DELETE:
			if (!shift || !is_list_of_ours) return edit_key(&app.query, key, control, shift);
			delete_one(row);
			return true;
		case ENTER:
			if (!control || app.view == SHORTCUTS) { run(row); return true; }
			if (clip_at(row) || is_sum_at(row)) { paste(row); return true; }
			bool has_place;
			@pool() { has_place = path_of(row).len > 0; };
			if (has_place) { show_place(row); } else { run(row); }
			return true;
		case LETTER_C: // What is marked in the search field comes first
			bool is_path = control && shift && app.view != SHORTCUTS && subject_of(row).has_place;
			bool is_it = control && !shift && (file_at(row) || clip_at(row) || snippet_at(row) || is_sum_at(row)) && app.query.selected().len == 0;
			if (!is_path && !is_it) return edit_key(&app.query, key, control, shift);
			if (is_path) { copy_path(row); } else { copy_it(row); }
			return true;
		case UP: row = row > 0 ? row - 1 : app.found.len() - 1; // Around at both ends
		case DOWN: row = row + 1 < app.found.len() ? row + 1 : 0;
		case TAB: row = shift ? (row > 0 ? row - 1 : app.found.len() - 1) : (row + 1 < app.found.len() ? row + 1 : 0);
		case PAGE_UP: row -= ROWS;
		case PAGE_DOWN: row += ROWS;
		default: return edit_key(&app.query, key, control, shift);
	}
	app.is_moved = true;
	choose(row);
	return true;
}

fn bool edit_key(Edit* edit, win::Key key, bool control, bool shift)
{
	Unit unit = control ? Unit.WORD : Unit.CHARACTER;
	switch (key)
	{
		case LEFT: edit.move(unit, false, shift);
		case RIGHT: edit.move(unit, true, shift);
		case HOME: edit.move(LINE, false, shift);
		case END: edit.move(LINE, true, shift);
		case BACKSPACE:
			edit.delete(unit, false);
			on_edited(edit);
		case DELETE:
			edit.delete(unit, true);
			on_edited(edit);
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
			on_edited(edit);
		case LETTER_V:
			if (!control) return false;
			@pool() { edit.insert(win::paste(app.window)); };
			on_edited(edit);
		case LETTER_Z:
			if (!control) return false;
			edit.undo();
			on_edited(edit);
		default: return false;
	}
	return true;
}

fn sz query_position(float x)
{
	String text = app.query.str();
	return edit::byte_of(text, render::position_at(text, QUERY_STYLE, 100000, x - app.query_box.x + app.query_scroll, 5));
}
