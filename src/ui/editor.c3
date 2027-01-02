// Writing a snippet: a name, a keyword and the text. It is saved when the editor closes, whatever closes it, so nothing
// that was written is lost by a click elsewhere.
module sextant::app;
import sextant::edit, sextant::look, sextant::render, sextant::snippets, sextant::ui, sextant::win, std::math;

const Style WRITING = { .size = 14, .wraps = true };
constset Field : int { NAME = 0, KEYWORD = 1, CONTENT = 2 } // Of a snippet. When values are asked for, just a number

fn void begin_editing(sz at) // -1: a new one
{
	Snippet* one = at >= 0 ? app.snippets.all.get_ref(at) : null;
	app.editing = at;
	app.fields[0].init(one ? one.name : "");
	app.fields[1].init(one ? one.keyword : "");
	app.fields[2].init(one ? one.text : "", true);
	app.fields[2].place(0, false);
	app.field = NAME;
	app.content_scroll = 0;
	show_view(EDIT);
}

fn void end_editing() // Saves it. One without a text is not kept
{
	if (app.view != EDIT) return;
	String text = app.fields[2].str();
	if (text.trim().len == 0)
	{
		if (app.editing >= 0) report("A snippet needs a text, so the old one stays");
		return;
	}
	if (app.editing < 0) app.editing = app.snippets.add();
	app.snippets.all.get_ref(app.editing).set(app.fields[0].str(), app.fields[1].str(), text);
	app.must_save = true;
	expand_changed();
}

fn void leave_editor()
{
	report("");
	end_editing();
	sz edited = app.editing;
	app.query.init("");
	show_view(SNIPPETS);
	foreach (i, found : app.found) if (found.at == edited) choose(i);
	app.is_moved = true;
}

fn Edit* edit_of(long field) => is_writing() ? &app.fields[math::clamp(field, 0L, app.fields.len - 1)] : app.view == SETTINGS ? &app.fields[0] : &app.query; // Of a part, for screen readers

fn String problem_of_keyword() // Empty if there is none
{
	String keyword = app.fields[1].str().trim();
	if (!snippets::is_keyword(keyword)) return "A keyword has no spaces and at most 32 letters";
	sz other = app.snippets.with_keyword(keyword);
	return other >= 0 && other != app.editing ? "Another snippet has this keyword" : "";
}

fn bool is_writing() => app.view == EDIT || app.view == ASK; // In one of several fields

fn bool on_editor_key(win::Key key, bool control, bool shift)
{
	Edit* edit = &app.fields[(int)app.field];
	switch (key)
	{
		case ESCAPE:
			leave_editor();
			return true;
		case TAB:
			app.field = (Field)(((int)app.field + (shift ? 2 : 1)) % 3);
			return true;
		case ENTER:
			if (control)
			{
				leave_editor();
			}
			else if (app.field == CONTENT)
			{
				edit.insert("\n", true);
			}
			else
			{
				app.field = (Field)((int)app.field + 1);
			}
			return true;
		case UP:
		case DOWN:
			if (app.field == CONTENT)
			{
				move_line(edit, key == DOWN ? 1 : -1, shift);
			}
			else
			{
				app.field = (Field)math::clamp((int)app.field + (key == DOWN ? 1 : -1), 0, 2);
			}
			return true;
		case LETTER_K:
			if (control && !shift) app.wants_placeholder = true;
			return control;
		case LETTER_N:
		case LETTER_E: return false;
		default: return edit_key(edit, key, control, shift);
	}
}

fn void move_line(Edit* edit, int lines, bool selects)
{
	String text = edit.str();
	Caret caret = render::caret_at(text, WRITING, app.content_box.width, edit::units_before(text, edit.caret));
	float y = caret.y + caret.height * (lines > 0 ? 1.5f : -0.5f);
	if (y < 0)
	{
		edit.place(0, selects);
		return;
	}
	edit.place(edit::byte_of(text, render::position_at(text, WRITING, app.content_box.width, caret.x, y)), selects);
}

fn sz field_position(float x, float y) // In the field that the mouse is over
{
	Edit* edit = &app.fields[(int)app.field];
	String text = edit.str();
	if (app.view != EDIT || app.field != CONTENT) return edit::byte_of(text, render::position_at(text, QUERY_STYLE, 100000, x - app.query_box.x + app.query_scroll, 5));
	return edit::byte_of(text, render::position_at(text, WRITING, app.content_box.width, x - app.content_box.x, y - app.content_box.y + app.content_scroll));
}

// ---- Drawing

fn void draw_editor(Box box)
{
	Palette* p = &app.look.palette;
	float x = box.x + 14;
	float width = box.width - 28;
	String problem = problem_of_keyword();
	render::text("Keyword", { x, box.y + 12, 80, 36 }, p.muted);
	draw_line_field((int)Field.KEYWORD, { x + 80, box.y + 12, 200, 36 }, "Keyword", "For example ;mail");
	if (problem.len > 0) message({ x + 292, box.y + 14, width - 292, 32 }, problem, p.negative);
	render::text("Text", { x, box.y + 60, 80, 36 }, p.muted);
	draw_content({ x + 80, box.y + 60, width - 80, box.height - 72 });
}

fn void draw_line_field(int field, Box box, String name, String hint)
{
	add_part({ .action = FIELD, .value = field, .role = FIELD, .box = box, .takes_focus = true }, name);
	draw_well(box, (int)app.field == field);
	Edit* edit = &app.fields[field];
	draw_line(edit, { box.x + 10, box.y + 2, box.width - 20, box.height - 4 }, hint, &app.look.solid, (int)app.field == field);
}

fn void draw_well(Box box, bool has_focus)
{
	Palette* p = &app.look.solid;
	render::fill(box, p.field, 6);
	render::outline(box, has_focus ? p.accent : p.is_contrast ? p.text : p.muted, 6, has_focus ? 2 : hair());
}

fn void draw_content(Box box)
{
	Palette* p = &app.look.solid;
	bool has_focus = app.field == CONTENT;
	add_part({ .action = FIELD, .value = (int)Field.CONTENT, .role = FIELD, .box = box, .takes_focus = true }, "Text");
	draw_well(box, has_focus);
	Box inner = { box.x + 10, box.y + 8, box.width - 20, box.height - 16 };
	app.content_box = inner;
	Edit* edit = &app.fields[2];
	String text = edit.str();
	if (text.len == 0) render::text("What is pasted", { inner.x, inner.y, inner.width, 20 }, p.muted, { .size = 14 });
	Caret caret = render::caret_at(text, WRITING, inner.width, edit::units_before(text, edit.caret));
	float* scroll = &app.content_scroll;
	if (edit.caret != app.shown_caret) // The caret stays in view, unless the wheel has moved the text
	{
		*scroll = math::min(*scroll, caret.y);
		*scroll = math::max(*scroll, caret.y + caret.height - inner.height);
		app.shown_caret = edit.caret;
	}
	float most = math::max(0.0f, math::max(render::text_size(text, WRITING, inner.width).y, caret.y + caret.height) - inner.height);
	*scroll = math::clamp(*scroll, 0.0f, most);
	Box place = { inner.x, inner.y - *scroll, inner.width, inner.height + *scroll };
	render::clip(inner);
	render::selection(text, WRITING, place, edit::units_before(text, edit.from()), edit::units_before(text, edit.to()),
		p.is_contrast ? p.accent : look::with_opacity(p.accent, 0.35f));
	render::text(text, place, p.text, WRITING);
	if (has_focus)
	{
		app.caret = { render::snap(place.x + caret.x), place.y + caret.y, math::max(1.0f, hair()), caret.height };
		render::fill(app.caret, p.text);
	}
	render::unclip();
}