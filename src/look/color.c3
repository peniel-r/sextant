// Colors as in AppDesign (materials.md), from its reference/appdesign.h. They are 0xAARRGGBB.
module sextant::look;
import std::math;

fn float linear(uint channel) @local
{
	float c = (float)(channel & 0xFF) / 255;
	return c <= 0.04045f ? c / 12.92f : math::pow((c + 0.055f) / 1.055f, 2.4f);
}

fn float luminance(uint color) => 0.2126f * linear(color >> 16) + 0.7152f * linear(color >> 8) + 0.0722f * linear(color);

fn float contrast(uint a, uint b) // Of WCAG: text needs 4.5, icons and edges 3
{
	float x = luminance(a) + 0.05f;
	float y = luminance(b) + 0.05f;
	return x > y ? x / y : y / x;
}

fn float hue_of(uint color) // 0 to 360
{
	float r = (float)(color >> 16 & 0xFF);
	float g = (float)(color >> 8 & 0xFF);
	float b = (float)(color & 0xFF);
	float most = math::max(r, g, b);
	float range = most - math::min(r, g, b);
	float hue = range == 0 ? 0 : most == r ? (g - b) / range : most == g ? 2 + (b - r) / range : 4 + (r - g) / range;
	return hue < 0 ? hue * 60 + 360 : hue * 60;
}

fn float saturation_of(uint color) // 0 to 1, as in HSL
{
	float r = (float)(color >> 16 & 0xFF) / 255;
	float g = (float)(color >> 8 & 0xFF) / 255;
	float b = (float)(color & 0xFF) / 255;
	float most = math::max(r, g, b);
	float least = math::min(r, g, b);
	float both = most + least;
	return most == least ? 0 : (most - least) / (both > 1 ? 2 - both : both);
}

fn uint from_hsl(float hue, float saturation, float lightness)
{
	float reach = saturation * math::min(lightness, 1 - lightness);
	uint result = 0xFF;
	for (int i = 0; i < 3; i++)
	{
		float k = ((i == 0 ? 0.0f : i == 1 ? 8.0f : 4.0f) + hue / 30) % 12.0f;
		float c = lightness - reach * math::max(-1.0f, math::min(k - 3, 9 - k, 1.0f));
		result = result << 8 | (uint)math::round(c * 255);
	}
	return result;
}

struct Tone // Of an icon that somebody else has drawn
{
	bool is_pale; // It cannot be seen on something light
	bool is_dark; // Or on something dark
}

fn Tone tone_of(uint[] pixels) // Multiplied by their opacity. What cannot be seen has less than a tenth with 3:1 (W4)
{
	sz seen;
	sz on_light;
	sz on_dark;
	for (sz i = 0; i < pixels.len; i += 3) // Some of them are enough
	{
		uint pixel = pixels[i];
		uint opacity = pixel >> 24;
		if (opacity < 128) continue;
		uint color = 0xFF000000;
		for (uint shift = 0; shift < 24; shift += 8)
		{
			uint channel = (pixel >> shift & 0xFF) * 255 / opacity;
			color |= (channel < 255 ? channel : 255) << shift;
		}
		seen++;
		if (contrast(color, 0xFFF7F7F7) >= 3) on_light++;
		if (contrast(color, 0xFF1C1F22) >= 3) on_dark++;
	}
	return { .is_pale = on_light * 10 < seen, .is_dark = on_dark * 10 < seen };
}

fn bool Tone.is_lost_on(&self, uint surface)
{
	return (self.is_pale && contrast(0xFFFFFFFF, surface) < 3) || (self.is_dark && contrast(0xFF000000, surface) < 3);
}

fn uint with_opacity(uint color, float opacity) => (color & 0xFFFFFF) | (uint)((float)(color >> 24) * opacity + 0.5f) << 24;

fn uint mix(uint below, uint above, float amount) // Opaque
{
	uint result = 0xFF;
	for (int shift = 16; shift >= 0; shift -= 8)
	{
		float a = (float)(below >> shift & 0xFF);
		float b = (float)(above >> shift & 0xFF);
		result = result << 8 | (uint)(a + (b - a) * amount + 0.5f);
	}
	return result;
}

struct Palette
{
	bool is_dark;
	bool is_contrast; // A contrast theme of Windows: only its colors, and no effects (W1)
	uint pastel;
	uint well;
	uint field;
	uint frost;       // Opaque; the footer makes it translucent over the backdrop
	uint text;
	uint muted;
	uint hairline;
	uint accent;
	uint on_accent;
	uint icon;        // Symbolic icons: the accent, but in a contrast theme the text color
	uint negative;
	uint ink;         // Black or white, for the plates of glaze
}

fn bool Palette.is_same(&self, Palette* other)
{
	if (self.is_dark != other.is_dark || self.is_contrast != other.is_contrast) return false;
	uint[*] mine = { self.pastel, self.well, self.field, self.frost, self.text, self.muted, self.hairline, self.accent, self.on_accent, self.icon, self.negative, self.ink };
	uint[*] its = { other.pastel, other.well, other.field, other.frost, other.text, other.muted, other.hairline, other.accent, other.on_accent, other.icon, other.negative, other.ink };
	return mine == its;
}

const uint DARK_INK @local = 0xFF14171C;

fn uint readable_on(uint color)
{
	if (contrast(color, 0xFFFFFFFF) >= 4.5f) return 0xFFFFFFFF;
	return contrast(color, DARK_INK) >= 4.5f ? DARK_INK : 0xFF000000;
}

fn Palette palette_create(uint accent, bool is_dark)
{
	float hue = hue_of(accent);
	float tint = math::min(1.0f, saturation_of(accent) / 0.5f); // A gray accent gives gray surfaces
	float s = (is_dark ? 0.17f : 0.42f) * tint;
	Palette p = {
		.is_dark = is_dark,
		.pastel = from_hsl(hue, s, is_dark ? 0.12f : 0.97f),
		.well = from_hsl(hue, s, is_dark ? 0.09f : 0.94f),
		.field = from_hsl(hue, s, is_dark ? 0.07f : 0.91f),
		.frost = from_hsl(hue, is_dark ? 0.24f * tint : s, is_dark ? 0.143f : 0.965f),
		.text = is_dark ? 0xFFF2F4F8 : DARK_INK,
		.muted = from_hsl(hue, 0.10f * tint, is_dark ? 0.68f : 0.38f),
		.hairline = is_dark ? 0x26FFFFFF : 0x26000000,
		.accent = accent | 0xFF000000,
		.negative = is_dark ? 0xFFF1666A : 0xFFBD252F,
		.ink = is_dark ? 0xFFFFFFFF : 0xFF000000,
	};
	// An accent that could not be seen on the window becomes darker or lighter until it can (W4)
	for (int i = 0; i < 40 && contrast(p.accent, p.pastel) < 3; i++) p.accent = mix(p.accent, p.ink, 0.05f);
	p.on_accent = readable_on(p.accent);
	p.icon = seen_on(p.accent, p.ink, (uint[]) { p.pastel }, 4.5f); // As well as text: their lines are thin
	return p;
}
