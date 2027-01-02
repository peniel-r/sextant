// One frame: the search field and the list on pastel (against M3, M4), and a frost footer (M1). A theme or the user may want more glass.
module sextant::app;
import sextant::clips, sextant::snippets, sextant::edit, sextant::look, sextant::query, sextant::render, sextant::shell, sextant::shortcuts, sextant::system, sextant::ui, sextant::win, std::math;

const Style QUERY_STYLE = { .size = 16 };

fn void? frame()
{
	double now = win::seconds();
	app.dt = app.time == 0 ? 0 : (float)math::min(now - app.time, 0.05);
	app.time = now;
	app.is_dirty = false;
	app.is_moving = false;
	app.parts.clear();
	fade(&app.shown, app.is_open, app.is_open ? 0.120f : 0.080f);
	step_lights();
	tick(&app.scroll);
	tick(&app.slide);
	fade(&app.recording.shown, app.recording.is_on, app.recording.is_on ? 0.120f : 0.080f);

	Box all = { 0, 0, WIDTH, HEIGHT };
	render::begin(0);
	bool is_fading = app.shown < 1;
	if (is_fading) render::layer(all, app.shown);
	render::fill({ 0, 0, WIDTH, HEADER + LIST }, look::with_opacity(app.look.palette.pastel, app.look.glass.body)); // Not below the veil, or the windows behind would show
	render::fill({ 0, HEADER + LIST, WIDTH, FOOTER }, frost());
	float veil = app.look.palette.is_contrast ? 1 : 1 - 0.6f * app.recording.shown; // What cannot be used now is at 40% (M6), but not in a contrast theme (W1)
	if (veil < 1) render::layer(all, veil);
	app.caret = {};
	draw_header({ 0, 0, WIDTH, HEADER });
	draw_middle({ 0, HEADER, WIDTH, LIST });
	draw_footer({ 0, HEADER + LIST, WIDTH, FOOTER });
	if (veil < 1) render::unlayer();
	draw_recording(all);
	render::outline(all, app.look.palette.hairline, 8, hair());
	if (is_fading) render::unlayer();
	render::end()!;
	if (app.is_open)
	{
		ask_for_icons();
		ask_for_preview();
	}
	if (!app.is_moving) app.time = 0; // The next movement begins with a frame of its own
}

fn uint frost() => look::with_opacity(app.look.palette.frost, app.look.glass.bars); // Over the backdrop of Windows, or alone

fn void draw_header(Box box)
{
	Box well = { box.x + 10, box.y + 10, box.width - 20, 36 };
	switch (app.view)
	{
		case EDIT: draw_line_field((int)Field.NAME, well, "Name", "Name of the snippet");
		case ASK: draw_title(box, SNIPPET, app.asking.name);
		case SETTINGS: draw_title(box, SLIDERS, "Settings");
		default: draw_query(box);
	}
	render::fill({ box.x, box.bottom() - hair(), box.width, hair() }, app.look.palette.hairline);
}

fn void draw_title(Box box, IconKind icon, String text)
{
	Palette* p = &app.look.palette;
	Box line = { box.x + 48, box.y + 10, box.width - 62, 36 };
	add_part({ .role = TEXT, .box = line }, text);
	draw_icon(icon, { box.x + 18, box.y, 24, box.height }, p.icon);
	render::text(text, line, p.text, { .size = 16, .is_strong = true });
}

fn void draw_query(Box box) // On the surface of the list, without a well of its own (against M3)
{
	Palette* p = &app.look.palette;
	add_part({ .action = FIELD, .role = FIELD, .box = { box.x, box.y, box.width, box.height - hair() }, .takes_focus = true }, "Search");
	draw_icon(SEARCH, { box.x + 18, box.y, 24, box.height }, p.icon);

	float right = box.right() - 14;
	if (app.view == CLIPBOARD) right = footer_button(FILTER, right + 4, true, { box.x, box.y + 8, box.width, 40 }, clips::FILTER_NAMES[app.filter.ordinal], "Ctrl+F") - 8;
	draw_line(&app.query, { box.x + 48, box.y + 12, right - box.x - 48, box.height - 24 }, hint_of(app.view), p, true);
}

fn String hint_of(View view)
{
	switch (view)
	{
		case SHORTCUTS: return "Which app should get a shortcut?";
		case CLIPBOARD: return "Search what you have copied";
		case SNIPPETS: return "Search snippets";
		default: return "Search apps and files";
	}
}

fn void draw_line(Edit* edit, Box inner, String hint, Palette* p, bool has_focus) // The text of a field with one line
{
	String text = edit.str();
	if (text.len == 0) render::text(hint, inner, p.muted, QUERY_STYLE);
	if (!has_focus)
	{
		render::text(text, inner, p.text, QUERY_STYLE);
		return;
	}
	app.query_box = inner;
	const float ANY = 100000;
	Caret caret = render::caret_at(text, QUERY_STYLE, ANY, edit::units_before(text, edit.caret));
	float* scroll = &app.query_scroll;
	*scroll = math::min(*scroll, caret.x);
	if (caret.x + 3 - *scroll > inner.width) *scroll = caret.x + 3 - inner.width;
	render::clip(inner);
	Box place = { inner.x - *scroll, inner.y + math::round((inner.height - caret.height) / 2), ANY, caret.height };
	draw_marked(edit, place, p, QUERY_STYLE);
	app.caret = { render::snap(place.x + caret.x), place.y, math::max(1.0f, hair()), caret.height };
	render::fill(app.caret, p.text); // It does not blink: that would need a timer (W5)
	render::unclip();
}

fn void draw_marked(Edit* edit, Box place, Palette* p, Style style) // A text and what is selected in it
{
	String text = edit.str();
	sz from = edit::units_before(text, edit.from());
	sz to = edit::units_before(text, edit.to());
	if (!p.is_contrast) render::selection(text, style, place, from, to, look::with_opacity(p.accent, 0.35f));
	render::text(text, place, p.text, style);
	if (p.is_contrast) render::selection(text, style, place, from, to, p.accent, p.on_accent); // Windows has a color for the letters on it (W1)
}

fn void draw_middle(Box box)
{
	bool is_split = app.view == CLIPBOARD || app.view == SNIPPETS;
	if (app.view == EDIT)
	{
		draw_editor(box);
		return;
	}
	if (app.view == ASK)
	{
		draw_asking(box);
		return;
	}
	if (app.view == SETTINGS)
	{
		draw_settings(box);
		return;
	}
	if (!is_split || app.found.len() == 0)
	{
		draw_list(box);
		return;
	}
	draw_list({ box.x, box.y, SPLIT, box.height });
	draw_preview({ box.x + SPLIT, box.y, box.width - SPLIT, box.height });
}

fn void draw_list(Box box)
{
	Palette* p = &app.look.palette;
	if (app.found.len() == 0) @pool()
	{
		String text = nothing_text();
		add_part({ .role = TEXT, .box = box }, text);
		render::text(text, box, p.muted, { .is_centered = true });
		return;
	};
	Box inside = { box.x, box.y + 6, box.width, box.height - 10 };
	bool is_sliding = app.slide.value != 0;
	if (is_sliding) render::layer(inside, 1 - math::abs(app.slide.value) / VIEW_WAY);
	render::clip(inside);
	app.clip = inside;
	sz first = math::max((sz)0, (sz)(app.scroll.value / (ROW + GAP)));
	for (sz i = first; i < app.found.len(); i++)
	{
		Box row = { 6 + app.slide.value, inside.y + (float)i * (ROW + GAP) - app.scroll.value, box.width - 12, ROW };
		if (row.y > inside.bottom()) break;
		draw_row(row, i);
	}
	app.clip = {};
	render::unclip();
	if (is_sliding) render::unlayer();
}

fn String nothing_text() // Why there is no result
{
	bool is_typed = app.query.str().trim().len > 0;
	if (app.view == CLIPBOARD && app.filter != ALL && app.clips.all.len() > 0) return "Nothing of this kind. Ctrl+F shows the others";
	if (app.view == CLIPBOARD) return is_typed ? "Nothing found" : keeps_clips() ? "What you copy from now on appears here" : "The clipboard history is turned off in the settings";
	if (app.view == SNIPPETS) return is_typed ? "Nothing found" : "No snippets yet. Ctrl+N writes one";
	Query q = query_now();
	if (q.scope == WEB)
	{
		return app.settings.web == OFF ? "Web search is turned off in the settings"
			: string::tformat("Type what to search for on %s", query::ENGINE_NAMES[app.settings.web.ordinal]);
	}
	if (q.scope == ALL && !app.has_apps) return "Reading the apps…";
	if (app.wanted.len > 0 && app.is_finding) return "Searching…";
	if (app.wanted.len > 0 && app.is_index_broken) return "Windows Search does not answer, so files cannot be found";
	if (q.scope == FILES && app.wanted.len == 0) return "Type at least two letters of the name of a file";
	return q.text.len > 0 ? "Nothing found" : "No apps found";
}

fn void draw_our_row(Box box, sz i) => @pool() // A clip, a snippet, a search on the web or a calculation
{
	Palette* p = &app.look.palette;
	Clip* clip = clip_at(i);
	Snippet* snippet = snippet_at(i);
	bool is_web = is_web_at(i);
	bool is_sum = is_sum_at(i);
	bool is_current = i == app.current;
	String name = is_web
		? string::tformat("Search %s for “%s”", query::ENGINE_NAMES[app.settings.web.ordinal], query_now().text)
		: is_sum ? string::tformat("= %s", app.sum.shown) : clip ? clip.title() : snippet.name;
	ulong id = add_part({ .action = RESULT, .value = i, .role = ITEM, .box = box, .is_on = is_current, .takes_focus = true }, clip && clip.pinned ? string::tformat("%s, pinned", name) : name);
	plate(id, box, 6, ROW, is_current);
	uint muted = is_current ? p.on_accent : p.muted;
	IconKind icon = is_web ? IconKind.GLOBE : is_sum ? IconKind.FORMULA : clip ? icon_of_clip(clip) : IconKind.SNIPPET;
	draw_icon(icon, { box.x + 8, box.y + 8, ICON, ICON }, is_current ? p.on_accent : p.icon, IN_ROW);
	float right = box.right() - 12;
	if (app.view == SEARCH) right = detail(is_web ? "Web" : is_sum ? "Calculator" : "Snippet", right, box, muted) - 16;
	if (clip && clip.pinned)
	{
		draw_icon(PIN, { right - 16, box.y, 16, box.height }, is_current ? p.on_accent : p.icon);
		right -= 24;
	}
	if (snippet && snippet.keyword.len > 0) right = detail(snippet.keyword, right, box, muted) - 16;
	float x = box.x + 52;
	render::text(name, { x, box.y, right - x, box.height }, is_current ? p.on_accent : p.text, { .size = is_sum ? 16 : 14, .is_strong = is_sum });
}

fn void draw_row(Box box, sz i) => @pool()
{
	if (clip_at(i) || snippet_at(i) || is_web_at(i) || is_sum_at(i))
	{
		draw_our_row(box, i);
		return;
	}
	Palette* p = &app.look.palette;
	App* one = app_at(i);
	File* file = file_at(i);
	bool is_current = i == app.current;
	String name = one ? one.name : file.name();
	String folder = file ? query::folder_of(file.path, 44) : "";
	Command* command = command_at(i);
	String kind = command ? (command.act == PAGE ? "Settings" : "Windows") : one && one.id.starts_with(OWN) ? "Sextant" : one ? "App" : file.is_folder ? "Folder" : "File";
	ulong id = add_part({ .action = RESULT, .value = i, .role = ITEM, .box = box, .is_on = is_current, .takes_focus = true }, file ? string::tformat("%s, %s", name, folder) : command ? string::tformat("%s, %s", name, kind) : name);
	plate(id, box, 6, ROW, is_current);
	void* picture = one ? one.picture : file.picture;
	uint muted = is_current ? p.on_accent : p.muted;
	if (picture) draw_picture(picture, one ? &one.tone : &file.tone, { box.x + 8, box.y + 8, ICON, ICON }, is_current ? p.accent : p.pastel, muted);
	if (one && is_ours(one.id)) draw_icon(command ? icon_of_command(command) : icon_of(view_of(one.id)), { box.x + 8, box.y + 8, ICON, ICON }, is_current ? p.on_accent : p.icon, IN_ROW);
	float right = box.right() - 12;
	if (app.view == SEARCH) right = detail(kind, right, box, muted) - 16;
	Binding* binding = one ? app.shortcuts.of_app(one.id) : null;
	if (binding) right = detail(binding.keys.text(), right, box, is_current ? p.on_accent : p.text) - 16;
	float x = box.x + 52;
	if (folder.len > 0) // Gets what the name leaves, but the name gets no more than about half
	{
		float room = right - x;
		float left = room - 24 - render::text_size(name, { .size = 14 }).x;
		float wide = math::min(math::ceil(render::text_size(folder).x), math::max(room * 0.45f, left));
		render::text(folder, { right - wide, box.y, wide + 1, box.height }, muted);
		right -= wide + 16;
	}
	render::text(name, { x, box.y, right - x, box.height }, is_current ? p.on_accent : p.text, { .size = 14 });
}

fn void draw_picture(void* picture, Tone* tone, Box box, uint below, uint plate) // A white icon on white would not be there
{
	if (tone.is_lost_on(below))
	{
		render::fill(box, plate, 6);
		box = { box.x + 4, box.y + 4, box.width - 8, box.height - 8 };
	}
	render::draw_picture(picture, box);
}

fn IconKind icon_of(View view) => view == CLIPBOARD ? IconKind.CLIPBOARD : view == SETTINGS ? IconKind.SLIDERS : IconKind.SNIPPET;

fn IconKind icon_of_clip(Clip* clip) => clip.kind == IMAGE ? IconKind.IMAGE : clip.is_video() ? IconKind.VIDEO : clip.kind == FILES ? IconKind.FILES : IconKind.LINES;

fn float detail(String text, float right, Box row, uint color) // At the end of a row. Returns where it begins
{
	float width = math::ceil(render::text_size(text).x);
	render::text(text, { right - width, row.y, width + 2, row.height }, color);
	return right - width;
}

fn void draw_footer(Box box)
{
	Palette* p = &app.look.palette;
	render::fill({ box.x, box.y, box.width, hair() }, p.hairline);
	float x = box.x + 6;
	float right = box.right() - 6;
	bool has_one = app.found.len() > 0;
	if (app.view == SEARCH)
	{
		x = footer_button(SETTINGS, x, false, box, "Settings", "Ctrl+,");
	}
	else
	{
		x = footer_button(BACK, x, false, box, app.view == EDIT ? "Save" : app.view == app.home ? "Close" : "Back", "Esc");
	}
	if (app.view == SNIPPETS) x = footer_button(NEW, x, false, box, "New", "Ctrl+N");
	if (app.view == SNIPPETS && has_one) x = footer_button(EDIT, x, false, box, "Edit", "Ctrl+E");
	if ((app.view == SNIPPETS || app.view == CLIPBOARD) && has_one) x = footer_button(DELETE_ONE, x, false, box, "Delete", "Shift+Del");
	if (app.view == SETTINGS && app.is_moved && app.setting != ALIAS)
	{
		right = footer_button(OPEN, right, true, box, is_switch(app.setting) ? (is_on(app.setting) ? "Turn off" : "Turn on") : "Change", "Enter");
	}
	if (app.view == EDIT) right = footer_button(PLACEHOLDER, right, true, box, "Insert a placeholder", "Ctrl+K");
	if (app.view == ASK) right = footer_button(FILL_IN, right, true, box, app.asking.is_only_copied ? "Copy" : "Paste", is_last_value() ? "Enter" : "Ctrl+Enter");
	if (!is_writing() && has_one)
	{
		Clip* clip = clip_at(app.current);
		bool is_video = clip && clip.is_video();
		bool pastes = (clip && !is_video) || snippet_at(app.current);
		Command* command = command_at(app.current);
		bool runs = command && command.act != PAGE;
		right = footer_button(OPEN, right, true, box, pastes ? "Paste" : is_sum_at(app.current) ? "Copy" : app.view == SHORTCUTS ? "Record" : runs ? "Run" : "Open", "Enter");
		if (is_video || is_sum_at(app.current)) right = footer_button(PASTE, right, true, box, "Paste", "Ctrl+Enter");
	}
	if (offers_actions()) right = footer_button(ACTIONS, right, true, box, "Actions", "Ctrl+K");
	if (app.trouble.len > 0) message({ x + 8, box.y + 6, right - x - 16, box.height - 12 }, app.trouble, p.negative);
}

// With its key next to it. Returns where the free room begins
fn float footer_button(Action action, float x, bool is_right, Box footer, String text, String key)
{
	Palette* p = &app.look.palette;
	const Style SMALL = { .size = 12 };
	float wide = math::ceil(render::text_size(text).x);
	float key_wide = math::ceil(render::text_size(key, SMALL).x);
	float width = wide + key_wide + 28;
	Box box = { is_right ? x - width : x, footer.y + 6, width, 28 };
	ulong id = add_part({ .action = action, .role = BUTTON, .box = box, .takes_focus = true }, text);
	plate(id, box, 6, TOOL, false);
	render::text(text, { box.x + 8, box.y, wide + 2, box.height }, p.text);
	render::text(key, { box.right() - 8 - key_wide, box.y, key_wide + 2, box.height }, p.muted, SMALL);
	return is_right ? box.x : box.right();
}
