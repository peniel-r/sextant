// What can be done with the chosen result: its menu, which is one of Windows (W8), and the doing.
module sextant::app;
import sextant::actions, sextant::clipboard, sextant::clips, sextant::files, sextant::picks, sextant::query, sextant::render, sextant::shell, sextant::shortcuts, sextant::system, sextant::ui, sextant::win;

const Point FROM_THE_FOOTER = { -1, -1 };

fn String path_of(sz row) // Temporary. The file that it is, or empty
{
	if (File* file = file_at(row)) return file.path.tcopy();
	if (App* one = app_at(row)) return is_ours(one.id) ? "" : shell::program_of_app(one.id);
	Clip* clip = clip_at(row);
	return clip && clip.kind == FILES && !clip.has_file() && !clip.text.contains("\n") ? clip.text.tcopy() : "";
}

fn Subject subject_of(sz row) => @pool()
{
	Subject s = { .is_in_search = app.view == SEARCH, .is_in_panel = app.view == SHORTCUTS };
	if (App* one = app_at(row))
	{
		s.kind = APP;
		Command* command = command_at(row);
		s.runs = command && command.act != PAGE;
		s.has_shortcut = app.shortcuts.of_app(one.id) != null;
		s.can_elevate = !s.is_in_panel && !is_ours(one.id) && actions::may_elevate(path_of(row), shell::host_of_app(one.id));
	}
	if (File* file = file_at(row))
	{
		s.kind = FILE;
		s.is_drive = query::folder_of(file.path, file.path.len).len == 0;
	}
	if (Clip* clip = clip_at(row))
	{
		s.kind = CLIP;
		s.opens = clip.is_video();
		s.is_pinned = clip.pinned != 0;
	}
	if (snippet_at(row)) s.kind = SNIPPET;
	if (is_web_at(row)) s.kind = WEB;
	if (is_sum_at(row)) s.kind = SUM;
	s.has_place = !s.is_in_panel && path_of(row).len > 0;
	return s;
}

fn bool offers_actions() => app.view == SEARCH || (app.found.len() > 0 && !is_writing() && app.view != SETTINGS);
fn bool has_actions() => !app.recording.is_on && offers_actions();

fn void want_actions(Point at = FROM_THE_FOOTER) // The menu waits for the user, and a message of Windows must not
{
	if (!has_actions()) return;
	app.wants_actions = true;
	app.actions_at = at;
}

fn void on_right_click(float x, float y)
{
	Part* part = app.parts.at(x, y);
	if (app.recording.is_on || !part || part.action != RESULT) return;
	app.current = (sz)part.value;
	app.is_moved = true;
	app.is_dirty = true;
	want_actions({ x, y });
}

fn void ask_what_to_do() => @pool()
{
	app.wants_actions = false;
	if (!app.is_open || !has_actions()) return;
	View view = app.view;
	String place = place_at(app.current);
	Subject subject = subject_of(app.current);
	Entry[] all = actions::list_for(&subject);
	if (all.len == 0) return;
	String[] texts = mem::talloc_array(String, all.len);
	foreach (i, one : all) texts[i] = one.key.len > 0 ? string::tformat("%s\t%s", one.text, one.key) : one.text;
	Point at = app.actions_at;
	bool is_clicked = at.x >= 0;
	if (!is_clicked)
	{
		Part* button = app.parts.find(ui::id_of(ACTIONS));
		at = { button ? button.box.right() : WIDTH - 6, HEIGHT - FOOTER };
	}
	float scale = render::scale();
	sz chosen = win::choose(app.window, texts, -1, (int)(at.x * scale), (int)(at.y * scale), is_clicked ? win::Corner.TOP_LEFT : win::Corner.BOTTOM_RIGHT);
	app.is_dirty = true;
	if (chosen < 0 || !app.is_open || app.view != view) return;
	sz row = row_of(place); // Files may have arrived meanwhile
	if (row < 0 && subject.kind != NOTHING) return;
	do_it(all[chosen].deed, row);
}

fn void do_it(Deed deed, sz row) => @pool()
{
	switch (deed)
	{
		case OPEN: run(row);
		case ELEVATE: run_elevated(row);
		case PASTE: paste(row);
		case SHOW: show_place(row);
		case COPY: copy_it(row);
		case COPY_PATH: copy_path(row);
		case PIN: pin(row);
		case RECYCLE:
			File* file = file_at(row);
			if (file && !shell::start_recycling(app.window, file.path)) report("Windows could not begin to move it");
		case EDIT:
			app.current = row;
			edit_current();
		case NEW: begin_editing(-1);
		case DELETE: delete_one(row);
		case RECORD: record(row);
		case REMOVE_KEYS:
			App* one = app_at(row);
			if (!one) return;
			files::set_text(&app.recording.app, one.id);
			remove_shortcut();
		case SHORTCUTS: show_shortcuts();
		case LINE: break;
	}
}

// The window stays until Windows has asked: only the program in front may bring the question to the front
fn void run_elevated(sz row)
{
	App* one = app_at(row);
	if (!one) return;
	app.picks.add(app.query.str(), one.id);
	app.has_picked = true;
	report("");
	if (!shell::start_elevated(app.window, one.id)) on_elevated(NOT_STARTED);
}

fn void on_elevated(Elevation result)
{
	const String PROBLEM = "Windows could not start it as administrator";
	if (result == STARTED && app.is_open) close();
	if (result != NOT_STARTED) return; // Who says no to the question knows it
	if (app.is_open) { report(PROBLEM); } else { win::notify(app.window, PROBLEM); }
}

fn bool is_there(String path) // And says so if it is not
{
	if (shell::exists(path)) return true;
	report(string::tformat("%s is not there any more", query::name_of(path)));
	return false;
}

fn void show_place(sz row) => @pool()
{
	String path = path_of(row);
	if (path.len == 0 || !is_there(path)) return;
	if (!shell::show_in_explorer(path))
	{
		report("Windows could not open the Explorer");
		return;
	}
	if (File* file = file_at(row)) learn(file);
	report("");
	close();
}

fn void copy_it(sz row)
{
	if (file_at(row)) { copy_to_clipboard(row, FILES); } else { paste(row, true); }
}

fn void copy_path(sz row) => copy_to_clipboard(row, TEXT);

fn void copy_to_clipboard(sz row, ClipKind kind) => @pool() // The file itself, or its path as text. The window closes, as it is wanted elsewhere
{
	String path = path_of(row);
	if (path.len == 0 || (kind == FILES && !is_there(path))) return;
	if (!clipboard::start_pasting(app.window, null, kind, path, "")) // Into no window, so it is only put there
	{
		report("It could not be put on the clipboard");
		return;
	}
	app.has_put_snippet = false;
	if (File* file = file_at(row)) learn(file);
	report("");
	close();
}

fn void on_recycled(Recycled* answer) => @pool() // Takes it over
{
	defer shell::free_recycled(answer);
	if (answer.result == STOPPED) return; // By the user
	if (answer.result == FAILED)
	{
		report(string::tformat("%s could not be moved to the Recycle Bin", query::name_of(answer.path)));
		return;
	}
	sz row = app.current;
	String place = place_at(row);
	foreach (&one : app.files)
	{
		if (one.path != answer.path) continue;
		app.picks.remove(one.pick());
		app.has_picked = true;
		one.is_hit = one.is_remembered = false;
	}
	drop_files(false);
	search_again(place);
	if (app.is_moved && place == answer.path) choose(row); // The next one is at its place now
}