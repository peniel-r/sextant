// Files among the results. Those opened before are known at once, the others come from the index a moment later. So what
// arrives later never pushes away what the Enter key would have opened.
module sextant::app;
import sextant::clips, sextant::files, sextant::index, sextant::look, sextant::match, sextant::picks, sextant::query, sextant::render, sextant::shell;
import std::collections::list;

const String FILE_PICK = "file:";     // Before the path, when it was picked. Apps can have a path as their id, too
const String FOLDER_PICK = "folder:";

struct File
{
	String path; // Owned
	Name key;
	bool is_folder;
	bool is_buried;     // In a folder that programs fill
	bool is_remembered; // It was opened before
	bool is_hit;        // Of the last answer
	void* picture;
	Tone tone;
	bool is_asked;
}

fn String File.name(&self) => query::name_of(self.path);
fn String File.pick(&self) => string::tformat("%s%s", self.is_folder ? FOLDER_PICK : FILE_PICK, self.path); // Temporary

fn void add_file(String path, bool is_folder, bool is_remembered, bool is_hit)
{
	foreach (&one : app.files)
	{
		if (one.path != path) continue;
		one.is_remembered |= is_remembered;
		one.is_hit |= is_hit;
		return;
	}
	File file = { .key = match::prepare(query::name_of(path)), .is_folder = is_folder, .is_buried = query::is_buried(path), .is_remembered = is_remembered, .is_hit = is_hit };
	files::set_text(&file.path, path);
	app.files.push(file);
}

fn void drop_files(bool with_remembered)
{
	for (sz i = app.files.len(); i > 0; i--)
	{
		File* one = app.files.get_ref(i - 1);
		if (one.is_hit || (one.is_remembered && !with_remembered)) continue;
		if (one.picture) render::free_picture(&one.picture);
		files::set_text(&one.path, "");
		app.files.remove_at(i - 1);
	}
}

fn void remember_files() // When the window opens
{
	foreach (&one : app.files) one.is_hit = false;
	drop_files(true);
	files::set_text(&app.answered, "");
	foreach (&pick : app.picks.all)
	{
		if (pick.id.starts_with(FILE_PICK)) add_file(pick.id[FILE_PICK.len..], false, true, false);
		if (pick.id.starts_with(FOLDER_PICK)) add_file(pick.id[FOLDER_PICK.len..], true, true, false);
	}
}

fn void find_files(String text) // One search at a time. If more was typed meanwhile, the next one begins after the answer
{
	@pool() { files::set_text(&app.wanted, query::sql(text).len > 0 ? text : ""); };
	if (app.wanted.len == 0 || app.is_finding || app.wanted == app.answered) return;
	app.is_finding = index::start(app.window, app.wanted);
	if (app.is_finding) return;
	app.is_index_broken = true;
	files::set_text(&app.answered, app.wanted); // Not again for the same
}

fn void on_files(Answer* answer) => @pool() // Takes it over
{
	defer index::free_answer(answer);
	app.is_finding = false;
	if (app.wanted.len == 0 || !app.is_open) return;
	app.is_index_broken = answer.has_failed;
	files::set_text(&app.answered, answer.text);
	String place = place_at(app.current);
	foreach (&one : app.files) one.is_hit = false;
	foreach (&hit : answer.hits) add_file(hit.path, hit.is_folder, false, true);
	drop_files(false);
	search_again(place);
}

fn void add_found_files(Query* q, String small) // To what was found
{
	foreach (i, &one : app.files)
	{
		Found found = { .kind = FILE, .at = i };
		if (!one.is_remembered) found.group = (q.scope == ALL ? 1 : 0) + (one.is_buried ? 1 : 0);
		if (q.text.len > 0)
		{
			Name typed = match::prepare(q.text);
			found.score = match::score(&one.key, &typed);
			// Windows takes the words in any order
			if (found.score == 0 && one.is_hit && app.answered == q.text) found.score = 1;
			if (found.score == 0) continue;
			@pool() { found.score += app.picks.bonus(small, one.pick()); };
		}
		else
		{
			if (!one.is_remembered) continue;
			@pool() { found.picked = app.picks.last_of(one.pick()); };
		}
		app.found.push(found);
	}
}

fn File* file_at(sz row) // null if it is an app, or nothing
{
	return row >= 0 && row < app.found.len() && app.found[row].kind == FILE ? app.files.get_ref(app.found[row].at) : null;
}

fn App* app_at(sz row)
{
	return row >= 0 && row < app.found.len() && app.found[row].kind == APP ? app.apps.get_ref(app.found[row].at) : null;
}

// Only the search itself knows the word for files and the question mark. Elsewhere they are text like any other
fn Query query_now() => app.view == SEARCH ? query::read(app.query.str(), app.settings.files_alias()) : { ALL, app.query.str().trim() };

fn bool is_waiting() => (!app.has_apps && app.is_reading) || (app.wanted.len > 0 && app.is_finding); // For apps or files

fn bool is_web_at(sz row) => row >= 0 && row < app.found.len() && app.found[row].kind == WEB;

fn bool is_sum_at(sz row) => row >= 0 && row < app.found.len() && app.found[row].kind == SUM;

fn String place_at(sz row) // Temporary. The same for the same thing, whatever its row
{
	if (File* file = file_at(row)) return file.path.tcopy();
	if (App* one = app_at(row)) return shell::place_of_app(one.id);
	if (Clip* clip = clip_at(row)) return string::tformat("clip:%d", clip.id);
	if (snippet_at(row)) return string::tformat("snippet:%d", app.found[row].at);
	if (is_web_at(row)) return "web";
	if (is_sum_at(row)) return "sum";
	return "";
}

fn void open_file(File* file) => @pool()
{
	String name = file.name();
	if (shell::open_file(file.path))
	{
		learn(file);
		report("");
		close();
		return;
	}
	bool is_gone = !shell::exists(file.path);
	report(string::tformat(is_gone ? "%s is not there any more" : "%s could not be opened", name));
	if (!is_gone) return;
	app.picks.remove(file.pick());
	app.has_picked = true;
}

fn void learn(File* file) => @pool()
{
	app.picks.add(query::read(app.query.str(), app.settings.files_alias()).text, file.pick());
	app.has_picked = true;
}

fn void open_web() => @pool()
{
	String url = query::web_url(app.settings.web, query_now().text);
	if (url.len == 0) return;
	if (shell::open_url(url))
	{
		report("");
		close();
		return;
	}
	report("Windows could not open your browser");
}