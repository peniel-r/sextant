// The controls: glaze for what can be clicked (M5), and icons of 1 px lines (I2).
module sextant::app;
import sextant::files, sextant::look, sextant::render, sextant::svg, sextant::ui, sextant::win, std::math;

fn float hair() => math::max(1.0f, math::round(render::scale())) / render::scale(); // At least one physical pixel (W6)

fn void tick(Spring* spring) // One frame
{
	if (spring.value == spring.target && spring.velocity == 0) return;
	spring.step(app.dt);
	if (spring.is_done())
	{
		spring.set(spring.target);
	}
	else
	{
		app.is_moving = true;
	}
}

fn void fade(float* value, bool is_on, float seconds) // Linear (V1)
{
	float to = is_on ? 1 : 0;
	if (*value == to) return;
	float step = app.look.is_animated ? app.dt / seconds : 1;
	*value = is_on ? math::min(1.0f, *value + step) : math::max(0.0f, *value - step);
	if (*value != to) app.is_moving = true;
}

// Every part that is on the screen comes through here, so mouse, keyboard and screen readers get it at the same time
fn ulong add_part(Part part, String name)
{
	part.id = ui::id_of(part.action, part.value);
	while (app.parts.find(part.id)) part.id++; // Texts have no value. With the same id, a screen reader would go around in circles
	part.visible = app.clip.width > 0 ? ui::intersect(part.box, app.clip) : part.box;
	app.parts.add(part, name);
	return part.id;
}

enum Plate { ROW, TOOL, BUTTON }

fn Light light_of(ulong id)
{
	if (id != 0) foreach (light : app.lights) if (light.id == id) return light;
	return {};
}

fn void step_lights()
{
	foreach (id : (ulong[]) { app.hovered, app.pressed })
	{
		if (id == 0 || light_of(id).id == id) continue;
		foreach (&light : app.lights)
		{
			if (light.id != 0) continue;
			light.id = id;
			break;
		}
	}
	foreach (&light : app.lights)
	{
		if (light.id == 0) continue;
		bool is_pressed = light.id == app.pressed;
		fade(&light.hover, light.id == app.hovered, 0.120f);
		fade(&light.press, is_pressed, is_pressed ? 0.060f : 0.200f);
		if (light.hover == 0 && light.press == 0 && light.id != app.hovered && !is_pressed) light.id = 0;
	}
}

fn void plate(ulong id, Box box, float radius, Plate kind, bool is_on)
{
	Palette* p = kind == BUTTON ? &app.look.solid : &app.look.palette; // Buttons are only in questions
	Light light = light_of(id);
	if (p.is_contrast) // Frames and the colors of Windows instead of shades (W1)
	{
		if (is_on) render::fill(box, p.accent, radius);
		bool is_lit = light.hover > 0 || light.press > 0;
		if (is_lit) render::outline(box, is_on ? p.text : p.accent, radius, 2);
		if (!is_lit && kind == BUTTON) render::outline(box, p.text, radius, hair());
		return;
	}
	if (is_on)
	{
		render::fill(box, p.accent, radius);
		// Away from the color of its text, so that stays readable
		uint shade = look::luminance(p.on_accent) > 0.5f ? 0xFF000000 : 0xFFFFFFFF;
		render::fill(box, look::with_opacity(shade, 0.10f * light.hover + 0.08f * light.press), radius);
		render::outline(box, 0x1FFFFFFF, radius, hair());
		return;
	}
	float dark = p.is_dark ? 1 : 0;
	if (kind == BUTTON)
	{
		render::fill(box, look::with_opacity(p.ink, 0.035f + 0.035f * dark), radius);
		render::outline(box, look::with_opacity(p.ink, 0.085f + 0.035f * dark), radius, hair());
	}
	render::fill(box, look::with_opacity(p.ink, (0.075f + 0.025f * dark) * light.hover), radius);
	render::outline(box, look::with_opacity(p.ink, (0.28f + 0.06f * dark) * light.hover), radius, hair());
	render::fill(box, look::with_opacity(p.ink, (0.055f + 0.005f * dark) * light.press), radius);
}

fn void message(Box box, String text, uint color) // Never by color alone: it has an icon and words
{
	Palette* p = &app.look.solid;
	add_part({ .role = TEXT, .box = box }, text);
	if (!p.is_contrast) render::fill(box, look::mix(p.pastel, color, 0.12f), 6);
	render::outline(box, p.is_contrast ? p.text : look::with_opacity(color, 0.30f), 6, hair());
	draw_icon(WARNING, { box.x + 4, box.y, 24, box.height }, color);
	render::text(text, { box.x + 30, box.y, box.width - 34, box.height }, p.text);
}

// ---- Icons, in the middle of a box. Those of Oxygen are files beside the program, as their license wants them to be
// replaceable. Without the files there are lines of our own for the most important ones (W7)

enum IconKind { SEARCH, WARNING, LINES, IMAGE, FILES, VIDEO, CLIPBOARD, SNIPPET, SLIDERS, GLOBE, KEYBOARD, RUN, PAINT, LAYERS, DROP, LETTER, CLOCK, DISK, RENAME, FOLDER, PIN, FORMULA, LOCK, SLEEP, HIBERNATE, SIGN_OUT, RESTART, POWER, BIN, MUTED, VOLUME, PLAY, FORWARD, BACKWARD }

const String[(int)IconKind::len] ICON_FILES = {
	"zoom", "dialog-warning", "format-justify-left", "viewimage", "document-multiple", "videoclip-amarok", "edit-paste", "text-field", "configure",
	"internet-amarok", "configure-shortcuts", "system-run", "format-fill-color", "dialog-layers", "edit-opacity", "format-text-color", "clock",
	"drive-harddisk", "edit-rename", "folder", "window-pin", "formula",
	"system-lock-screen", "system-suspend", "system-hibernate", "system-log-out", "system-reboot", "system-shutdown", "trash-empty", "player-volume-muted", "player-volume", "media-playback-start", "media-skip-forward", "media-skip-backward"
};
const int IN_ROW = 22; // Next to an icon of an app, which has 32

struct Glyph // An icon as it was drawn last, in one size and color
{
	bool is_tried; // Without a picture, its file is missing or damaged
	IconKind kind;
	int size;
	uint color;
	int pixels;
	void* picture;
}

fn Glyph* glyph_of(IconKind kind, int size, uint color)
{
	foreach (&one : app.glyphs)
	{
		if (!one.is_tried)
		{
			*one = { .is_tried = true, .kind = kind, .size = size, .color = color };
			read_glyph(one);
			return one;
		}
		if (one.kind == kind && one.size == size && one.color == color) return one;
	}
	drop_glyphs(); // After many changes of the theme
	return glyph_of(kind, size, color);
}

fn void read_glyph(Glyph* one) => @pool()
{
	foreach (size : svg::sizes_for(one.size, render::scale()))
	{
		String text = files::read(string::tformat(`%s\icons\oxygen\%d\%s.svg`, win::program_folder(), size.drawing, ICON_FILES[one.kind.ordinal]));
		one.picture = render::svg(svg::colored(text, one.color), size.drawing, size.times);
		one.pixels = size.drawing * size.times;
		if (one.picture) return;
	}
}

fn void drop_glyphs()
{
	foreach (&one : app.glyphs) if (one.picture) render::free_picture(&one.picture);
	app.glyphs = {};
}

fn void draw_icon(IconKind icon, Box box, uint color, int size = 16)
{
	Glyph* glyph = glyph_of(icon, size, color);
	if (!glyph.picture)
	{
		draw_lines(icon, box, color);
		return;
	}
	float side = (float)glyph.pixels / render::scale();
	render::draw_picture(glyph.picture, { box.x + (box.width - side) / 2, box.y + (box.height - side) / 2, side, side });
}
fn float crisp(float value) => (math::floor(value * render::scale()) + 0.5f) / render::scale(); // The middle of a physical pixel

fn void draw_lines(IconKind icon, Box box, uint color) // 12 px of drawing for 16
{
	float x = crisp(box.x + box.width / 2);
	float y = crisp(box.y + box.height / 2);
	float w = hair();
	switch (icon)
	{
		case SEARCH:
			render::outline({ x - 6, y - 6, 9, 9 }, color, 4.5f, w);
			render::line(x + 1.7f, y + 1.7f, x + 6, y + 6, color, w);
		case WARNING:
			render::line(x, y - 6, x + 6, y + 5, color, w);
			render::line(x + 6, y + 5, x - 6, y + 5, color, w);
			render::line(x - 6, y + 5, x, y - 6, color, w);
			render::line(x, y - 2, x, y + 1, color, w);
			render::line(x, y + 3, x, y + 3.2f, color, w);
		case SNIPPET:
		case LINES:
			render::line(x - 6, y - 4, x + 6, y - 4, color, w);
			render::line(x - 6, y, x + 6, y, color, w);
			render::line(x - 6, y + 4, x + 1, y + 4, color, w);
		case IMAGE:
			render::outline({ x - 6.5f, y - 5.5f, 13, 11 }, color, 2, w);
			render::line(x - 5, y + 4, x - 1, y - 1, color, w);
			render::line(x - 1, y - 1, x + 2, y + 2, color, w);
			render::line(x + 2, y + 2, x + 3.5f, y + 0.5f, color, w);
			render::line(x + 3.5f, y + 0.5f, x + 6, y + 3, color, w);
		case VIDEO:
		case FILES:
			render::outline({ x - 4.5f, y - 6.5f, 9, 13 }, color, 1.5f, w);
			render::line(x - 2, y - 2, x + 2, y - 2, color, w);
			render::line(x - 2, y + 1, x + 2, y + 1, color, w);
		case CLIPBOARD:
			render::outline({ x - 5.5f, y - 5.5f, 11, 12 }, color, 2, w);
			render::line(x - 2, y - 6, x + 2, y - 6, color, w);
			render::line(x - 2, y - 3, x + 2, y - 3, color, w);
		case SLIDERS:
			render::line(x - 6, y - 3, x - 1, y - 3, color, w);
			render::outline({ x - 1, y - 5, 4, 4 }, color, 2, w);
			render::line(x + 3, y - 3, x + 6, y - 3, color, w);
			render::line(x - 6, y + 3, x - 4, y + 3, color, w);
			render::outline({ x - 4, y + 1, 4, 4 }, color, 2, w);
			render::line(x, y + 3, x + 6, y + 3, color, w);
		case GLOBE:
			render::outline({ x - 6, y - 6, 12, 12 }, color, 6, w);
			render::line(x - 5.3f, y, x + 5.3f, y, color, w);
			render::line(x - 0.5f, y - 5.3f, x - 2.6f, y - 1.8f, color, w);
			render::line(x - 2.6f, y - 1.8f, x - 2.6f, y + 1.8f, color, w);
			render::line(x - 2.6f, y + 1.8f, x - 0.5f, y + 5.3f, color, w);
			render::line(x + 0.5f, y - 5.3f, x + 2.6f, y - 1.8f, color, w);
			render::line(x + 2.6f, y - 1.8f, x + 2.6f, y + 1.8f, color, w);
			render::line(x + 2.6f, y + 1.8f, x + 0.5f, y + 5.3f, color, w);
		case PIN:
			render::outline({ x - 3.5f, y - 6.5f, 7, 7 }, color, 2, w);
			render::line(x - 5.5f, y + 0.5f, x + 5.5f, y + 0.5f, color, w);
			render::line(x, y + 0.5f, x, y + 6, color, w);
		default: break; // The words next to it say enough
	}
}
