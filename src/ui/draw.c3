// One frame: frost header with the field, a list on pastel, and a frost footer (M1).
module sextant::app;
import sextant::edit, sextant::look, sextant::render, sextant::shell, sextant::ui, sextant::win, std::math;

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

	Box all = { 0, 0, WIDTH, HEIGHT };
	render::begin(0);
	bool is_fading = app.shown < 1;
	if (is_fading) render::layer(all, app.shown);
	draw_header({ 0, 0, WIDTH, HEADER });
	draw_list({ 0, HEADER, WIDTH, LIST });
	draw_footer({ 0, HEADER + LIST, WIDTH, FOOTER });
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
	render::fill(box, frost());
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
	if (text.len == 0) render::text("Search apps", inner, p.muted, QUERY_STYLE);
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
	render::fill(box, p.pastel);
	if (app.found.len() == 0)
	{
		String text = !app.has_apps ? "Reading the apps…" : app.query.str().trim().len > 0 ? "Nothing found" : "No apps found";
		add_part({ .role = TEXT, .box = box }, text);
		render::text(text, box, p.muted, { .is_centered = true });
		return;
	}
	Box inside = { box.x, box.y + 6, box.width, box.height - 10 };
	render::clip(inside);
	app.clip = inside;
	sz first = math::max((sz)0, (sz)(app.scroll.value / (ROW + GAP)));
	for (sz i = first; i < app.found.len(); i++)
	{
		Box row = { 6, inside.y + (float)i * (ROW + GAP) - app.scroll.value, box.width - 12, ROW };
		if (row.y > inside.bottom()) break;
		draw_row(row, i);
	}
	app.clip = {};
	render::unclip();
}

fn void draw_row(Box box, sz i)
{
	Palette* p = &app.look.palette;
	App* one = app.apps.get_ref(app.found[i].app);
	bool is_current = i == app.current;
	ulong id = add_part({ .action = RESULT, .value = i, .key = one.id, .role = ITEM, .box = box, .is_on = is_current, .takes_focus = true }, one.name);
	plate(id, box, 6, ROW, is_current);
	if (one.picture) render::draw_picture(one.picture, { box.x + 8, box.y + 8, ICON, ICON });
	uint muted = is_current ? p.on_accent : p.muted;
	render::text(one.name, { box.x + 52, box.y, box.width - 130, box.height }, is_current ? p.on_accent : p.text, { .size = 14 });
	float width = render::text_size("App").x;
	render::text("App", { box.right() - 12 - width, box.y, width + 2, box.height }, muted);
}

fn void draw_footer(Box box)
{
	Palette* p = &app.look.palette;
	render::fill(box, frost());
	render::fill({ box.x, box.y, box.width, hair() }, p.hairline);
	if (app.trouble.len > 0)
	{
		message({ box.x + 6, box.y + 6, box.width - 120, box.height - 12 }, app.trouble, p.negative);
	}
	if (app.found.len() == 0) return;
	Box button = { box.right() - 104, box.y + 6, 98, 28 };
	ulong id = add_part({ .action = OPEN, .role = BUTTON, .box = button }, "Open");
	plate(id, button, 6, TOOL, false);
	render::text("Open", { button.x + 10, button.y, 40, button.height }, p.text);
	render::text("Enter", { button.right() - 44, button.y, 40, button.height }, p.muted, { .size = 12 });
}
