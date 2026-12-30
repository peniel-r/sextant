// One frame: frost header with the field, a list on pastel, and a frost footer (M1).
module sextant::app;
import sextant::edit, sextant::look, sextant::query, sextant::render, sextant::shell, sextant::shortcuts, sextant::ui, sextant::win, std::math;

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
	render::fill({ 0, 0, WIDTH, HEADER }, frost()); // Not below the veil, or the windows behind would show
	render::fill({ 0, HEADER, WIDTH, LIST }, app.look.palette.pastel);
	render::fill({ 0, HEADER + LIST, WIDTH, FOOTER }, frost());
	float veil = 1 - 0.6f * app.recording.shown; // What cannot be used now is at 40% (M6)
	if (veil < 1) render::layer(all, veil);
	draw_header({ 0, 0, WIDTH, HEADER });
	draw_list({ 0, HEADER, WIDTH, LIST });
	draw_footer({ 0, HEADER + LIST, WIDTH, FOOTER });
	if (veil < 1) render::unlayer();
	draw_recording(all);
	render::outline(all, app.look.palette.hairline, 8, hair());
	if (is_fading) render::unlayer();
	render::end()!;
	if (app.is_open) ask_for_icons();
	if (!app.is_moving) app.time = 0; // The next movement begins with a frame of its own
}

fn uint frost() // Over the acrylic of Windows, or alone
{
	return app.look.is_translucent ? look::with_opacity(app.look.palette.frost, 0.90f) : app.look.palette.frost;
}

fn void draw_header(Box box)
{
	draw_query({ box.x + 10, box.y + 10, box.width - 20, 36 });
	render::fill({ box.x, box.bottom() - hair(), box.width, hair() }, app.look.palette.hairline);
}

fn void draw_query(Box box) // A well (M3)
{
	Palette* p = &app.look.palette;
	add_part({ .action = FIELD, .role = FIELD, .box = box, .takes_focus = true }, "Search");
	render::fill(box, p.field, 6);
	render::outline(box, p.is_contrast ? p.text : p.muted, 6, hair()); // Its edge has 3:1 (W4)
	draw_icon(SEARCH, { box.x + 6, box.y, 24, box.height }, p.muted);

	Box inner = { box.x + 36, box.y + 2, box.width - 46, box.height - 4 };
	app.query_box = inner;
	String text = app.query.str();
	if (text.len == 0) render::text(app.view == SHORTCUTS ? "Which app should get a shortcut?" : "Search apps and files", inner, p.muted, QUERY_STYLE);
	const float ANY = 100000;
	Caret caret = render::caret_at(text, QUERY_STYLE, ANY, edit::units_before(text, app.query.caret));
	float* scroll = &app.query_scroll;
	*scroll = math::min(*scroll, caret.x);
	if (caret.x + 3 - *scroll > inner.width) *scroll = caret.x + 3 - inner.width;
	render::clip(inner);
	Box place = { inner.x - *scroll, inner.y + math::round((inner.height - caret.height) / 2), ANY, caret.height };
	render::selection(text, QUERY_STYLE, place, edit::units_before(text, app.query.from()), edit::units_before(text, app.query.to()),
		p.is_contrast ? p.accent : look::with_opacity(p.accent, 0.35f));
	render::text(text, place, p.text, QUERY_STYLE);
	app.caret = { render::snap(place.x + caret.x), place.y, math::max(1.0f, hair()), caret.height };
	render::fill(app.caret, p.text); // It does not blink: that would need a timer (W5)
	render::unclip();
}

fn void draw_list(Box box)
{
	Palette* p = &app.look.palette;
	if (app.found.len() == 0)
	{
		String text = nothing_text();
		add_part({ .role = TEXT, .box = box }, text);
		render::text(text, box, p.muted, { .is_centered = true });
		return;
	}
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
	Query q = query::read(app.query.str(), app.view == SEARCH ? app.settings.files_alias() : "");
	if (q.scope == ALL && !app.has_apps) return "Reading the apps…";
	if (app.wanted.len > 0 && app.is_finding) return "Searching…";
	if (app.wanted.len > 0 && app.is_index_broken) return "Windows Search does not answer, so files cannot be found";
	if (q.scope == FILES && app.wanted.len == 0) return "Type at least two letters of the name of a file";
	return q.text.len > 0 ? "Nothing found" : "No apps found";
}

fn void draw_row(Box box, sz i) => @pool()
{
	Palette* p = &app.look.palette;
	App* one = app_at(i);
	File* file = file_at(i);
	bool is_current = i == app.current;
	String name = one ? one.name : file.name();
	String folder = file ? query::folder_of(file.path, 44) : "";
	ulong id = add_part({ .action = RESULT, .value = i, .role = ITEM, .box = box, .is_on = is_current, .takes_focus = true }, file ? string::tformat("%s, %s", name, folder) : name);
	plate(id, box, 6, ROW, is_current);
	void* picture = one ? one.picture : file.picture;
	if (picture) render::draw_picture(picture, { box.x + 8, box.y + 8, ICON, ICON });
	uint muted = is_current ? p.on_accent : p.muted;
	float right = box.right() - 12;
	if (app.view == SEARCH) right = detail(one ? "App" : file.is_folder ? "Folder" : "File", right, box, muted) - 16;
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
	bool is_search = app.view == SEARCH;
	float x = footer_button(is_search ? Action.SHORTCUTS : Action.BACK, box.x + 6, false, box, is_search ? "Shortcuts" : "Back", is_search ? "Ctrl+K" : "Esc");
	float right = box.right() - 6;
	if (app.found.len() > 0) right = footer_button(OPEN, right, true, box, is_search ? "Open" : "Record", "Enter");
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
