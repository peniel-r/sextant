// The placeholders of a snippet: filling them in, asking for values in a form, and the menu that writes them in the editor.
module sextant::app;
import sextant::clipboard, sextant::clips, sextant::edit, sextant::files, sextant::look, sextant::placeholders, sextant::render, sextant::snippets, sextant::ui, sextant::win;

struct Asking
{
	String text; // Of the snippet. Owned, as is the name
	String name;
	bool is_only_copied;
	View from;
}

fn String tell(Hole hole, int days, String format) // Temporary
{
	switch (hole)
	{
		case DATE: return win::date_in(days, format);
		case DAY: return win::date_in(days, "dddd");
		default: return win::time_now(format);
	}
}

// Temporary. What another program has copied last: the snippet that was pasted before is on the clipboard, too, but nobody means that one
fn String copied_text()
{
	bool is_snippet = clipboard::is_ours(app.window) && app.has_put_snippet;
	if (!is_snippet || app.clips.all.len() == 0) return win::paste(app.window);
	Clip* last = app.clips.all.get_ref(app.clips.all.len() - 1);
	if (last.kind == IMAGE) return "";
	return last.has_file() ? files::read(clip_path(last)) : last.text;
}

fn Filled fill_in(String text, String[] answers) // Temporary
{
	return placeholders::fill(text, placeholders::asked(text), answers, placeholders::has(text, CLIPBOARD) ? copied_text() : "", &tell);
}

fn void paste_text(Filled filled, bool is_only_copied)
{
	if (filled.text.len == 0)
	{
		report("Nothing would be pasted, as there is no text on the clipboard");
		return;
	}
	Paste* p = &app.paste;
	p.kind = TEXT;
	files::set_text(&p.text, filled.text);
	files::set_text(&p.path, "");
	p.left = filled.after;
	p.is_wanted = true;
	p.is_only_copied = is_only_copied;
	app.has_put_snippet = true;
}

// ---- The form

fn void begin_asking(Snippet* one, bool is_only_copied) => @pool()
{
	files::set_text(&app.asking.text, one.text);
	files::set_text(&app.asking.name, one.name);
	app.asking.is_only_copied = is_only_copied;
	app.asking.from = app.view;
	foreach (i, ask : placeholders::asked(one.text)) app.fields[i].init(ask.preset);
	go_to_value(0);
}

fn int value_count() => @pool() { return (int)placeholders::asked(app.asking.text).len; }

fn bool is_last_value() => (int)app.field == value_count() - 1;

fn void go_to_value(int at)
{
	app.field = (Field)at;
	app.fields[at].select_all();
	app.is_dirty = true;
}

fn void finish_asking() => @pool()
{
	String[placeholders::MOST_ASKED] answers;
	foreach (i, &answer : answers) *answer = app.fields[i].str();
	paste_text(fill_in(app.asking.text, &answers), app.asking.is_only_copied);
}

fn bool on_asking_key(win::Key key, bool control, bool shift)
{
	int count = value_count();
	int at = (int)app.field;
	switch (key)
	{
		case ESCAPE: go_back();
		case ENTER: if (control || at == count - 1) { finish_asking(); } else { go_to_value(at + 1); }
		case TAB: go_to_value((at + (shift ? count - 1 : 1)) % count);
		case UP: if (at > 0) go_to_value(at - 1);
		case DOWN: if (at < count - 1) go_to_value(at + 1);
		default: return edit_key(&app.fields[at], key, control, shift);
	}
	return true;
}

fn void draw_asking(Box box) => @pool()
{
	const float LINE = 46;
	foreach (int i, ask : placeholders::asked(app.asking.text))
	{
		float y = box.y + 12 + (float)i * LINE;
		render::text(ask.name, { box.x + 14, y, 170, 36 }, app.look.palette.muted);
		draw_line_field(i, { box.x + 194, y, box.width - 208, 36 }, ask.name, "");
	}
}

// ---- In the editor

struct Written { String text; String token; } // & is in front of the letter that chooses it

const Written[*] PLACEHOLDERS = {
	{ "&Date", "{date}" }, { "Date in a &week", "{date+7}" }, { "Date as &2027-01-31", "{date:yyyy-MM-dd}" }, { "&Time", "{time}" }, { "D&ay of the week", "{day}" }, { "", "" },
	{ "What was &copied last", "{clipboard}" }, { "A &value to ask for", "{ask:Name}" }, { "Where the ca&ret goes", "{cursor}" },
};

fn void choose_placeholder() => @pool() // With a menu of Windows (W8)
{
	app.wants_placeholder = false;
	Part* button = app.parts.find(ui::id_of(PLACEHOLDER));
	if (!app.is_open || app.view != EDIT || !button) return;
	String[PLACEHOLDERS.len] texts;
	foreach (i, one : PLACEHOLDERS) texts[i] = one.text.len > 0 ? string::tformat("%s\t%s", one.text, one.token) : "";
	float scale = render::scale();
	sz chosen = win::choose(app.window, &texts, -1, (int)(button.box.right() * scale), (int)((HEIGHT - FOOTER) * scale), BOTTOM_RIGHT);
	app.is_dirty = true;
	if (chosen < 0 || !app.is_open || app.view != EDIT) return;
	app.field = CONTENT;
	app.fields[(int)Field.CONTENT].insert(PLACEHOLDERS[chosen].token);
}