// The themes of Brim, from its folders themes and examples/themes, with the same names. Only their colors, backdrop and
// opacity: bars, widgets, icons and fonts are not taken over.
module sextant::look;

enum Backdrop { THEME, NONE, ACRYLIC, GLASS, MICA, MICA_ALT } // What Windows shows behind the window. THEME: the one of the theme

const String[*] BACKDROP_IDS = { "theme", "none", "acrylic", "glass", "mica", "mica_alt" };
const String[*] BACKDROP_NAMES = { "From the theme", "None", "Acrylic", "Glass", "Mica", "Mica, stronger" };

enum TextColor { THEME, DARK, LIGHT }

const String[*] TEXT_IDS = { "theme", "dark", "light" };
const String[*] TEXT_NAMES = { "From the theme", "Dark", "Light" };

const long THEME_DECIDES = -1; // Instead of a transparency

struct Taste // What the user has chosen
{
	int theme;           // Its place in THEMES
	Backdrop backdrop;
	long transparency;   // In percent, or THEME_DECIDES
	TextColor text;
}

struct Colors { uint base; uint surface; uint text; uint muted; uint accent; uint red; }

struct Theme
{
	String id;         // Is saved, so it never changes
	String name;
	Colors dark;       // One of them is empty if it looks the same in both modes of Windows
	Colors light;
	Backdrop backdrop;
	int opacity;       // In percent, of the whole window. 0: only the footer is translucent, and less (M4)
}

const Theme[*] THEMES = {
	{ .id = "system", .name = "As Windows", .backdrop = ACRYLIC }, // Its colors are calculated from the accent color
	{ .id = "default", .name = "Dark blue", .backdrop = NONE, .dark = { 0xFF141A24, 0xFF263041, 0xFFE6EDF3, 0xFF8B98A9, 0xFF7DD3FC, 0xFFF87171 } },
	{ .id = "light", .name = "Light gray", .backdrop = NONE, .light = { 0xFFF3F4F6, 0xFFDDE1E7, 0xFF1F2937, 0xFF6B7280, 0xFF0369A1, 0xFFB91C1C } },
	{ .id = "nord", .name = "Nord", .backdrop = NONE, .dark = { 0xFF2E3440, 0xFF434C5E, 0xFFECEFF4, 0xFFA5AEBF, 0xFF88C0D0, 0xFFBF616A } },
	{ .id = "catppuccin-latte", .name = "Catppuccin Latte", .backdrop = NONE, .light = { 0xFFEFF1F5, 0xFFCCD0DA, 0xFF4C4F69, 0xFF8C8FA1, 0xFF8839EF, 0xFFD20F39 } },
	{ .id = "catppuccin-frappe", .name = "Catppuccin Frappé", .backdrop = NONE, .dark = { 0xFF303446, 0xFF414559, 0xFFC6D0F5, 0xFF838BA7, 0xFFCA9EE6, 0xFFE78284 } },
	{ .id = "catppuccin-macchiato", .name = "Catppuccin Macchiato", .backdrop = NONE, .dark = { 0xFF24273A, 0xFF363A4F, 0xFFCAD3F5, 0xFF8087A2, 0xFFC6A0F6, 0xFFED8796 } },
	{ .id = "catppuccin-mocha", .name = "Catppuccin Mocha", .backdrop = NONE, .dark = { 0xFF1E1E2E, 0xFF313244, 0xFFCDD6F4, 0xFF7F849C, 0xFFCBA6F7, 0xFFF38BA8 } },
	{ .id = "aurora", .name = "Aurora", .backdrop = GLASS, .opacity = 88, .dark = { 0xFF0B1220, 0xFF1C2A40, 0xFFE3F1F4, 0xFF8FA6B8, 0xFF5EEAD4, 0xFFFB7185 } },
	{ .id = "capsules", .name = "Capsules", .backdrop = NONE, .dark = { 0xFF1C1F26, 0xFF343A46, 0xFFF2F4F8, 0xFFA2AAB8, 0xFF7AB8FF, 0xFFFF7B7B }, .light = { 0xFFFAFBFD, 0xFFDDE2EA, 0xFF1D2330, 0xFF5F6878, 0xFF1F63C4, 0xFFC0282D } },
	{ .id = "confetti", .name = "Confetti", .backdrop = NONE, .dark = { 0xFF1F1B2E, 0xFF352F4D, 0xFFF4F0FF, 0xFFA79FC2, 0xFFFF9ECF, 0xFFFF7A85 } },
	{ .id = "dock", .name = "Dock", .backdrop = GLASS, .opacity = 85, .dark = { 0xFF15171C, 0xFF30343D, 0xFFF5F6F8, 0xFFA6ACB8, 0xFF8AB4F8, 0xFFF28B82 } },
	{ .id = "ember", .name = "Ember", .backdrop = NONE, .dark = { 0xFF1A1210, 0xFF33231E, 0xFFF7E9DF, 0xFFB09A8C, 0xFFFF8A4C, 0xFFFF5D5D } },
	{ .id = "frost", .name = "Frost", .backdrop = ACRYLIC, .opacity = 88, .dark = { 0xFF101B26, 0xFF22364A, 0xFFEAF4FC, 0xFF93A9BD, 0xFF8CCBFF, 0xFFFF8A84 }, .light = { 0xFFEEF5FB, 0xFFD3E2EF, 0xFF17293B, 0xFF506579, 0xFF1769AA, 0xFFB3261E } },
	{ .id = "graphite", .name = "Graphite", .backdrop = NONE, .dark = { 0xFF1B1B1D, 0xFF343437, 0xFFE8E8EA, 0xFF98989E, 0xFFD0D0D6, 0xFFFF6961 } },
	{ .id = "grove", .name = "Grove", .backdrop = NONE, .dark = { 0xFF18211B, 0xFF2C3A30, 0xFFE6EEDF, 0xFF97A892, 0xFFA3C585, 0xFFE58A7B } },
	{ .id = "lagoon", .name = "Lagoon", .backdrop = ACRYLIC, .opacity = 85, .dark = { 0xFF06232B, 0xFF11414D, 0xFFE0F7F7, 0xFF8DB7BD, 0xFF3FD0D9, 0xFFFF8A80 } },
	{ .id = "neon", .name = "Neon", .backdrop = NONE, .dark = { 0xFF140B24, 0xFF2B1A47, 0xFFF3E8FF, 0xFFA58FC4, 0xFFFF4FD8, 0xFFFF5277 } },
	{ .id = "parchment", .name = "Parchment", .backdrop = NONE, .light = { 0xFFF4ECD8, 0xFFE4D7B8, 0xFF3B2F22, 0xFF75644F, 0xFF8C4A1F, 0xFFA32A1E } },
	{ .id = "phosphor", .name = "Phosphor", .backdrop = NONE, .dark = { 0xFF050A06, 0xFF12261A, 0xFF7CF29A, 0xFF4C9C63, 0xFF39FF6E, 0xFFFF6B5E } },
	{ .id = "sakura", .name = "Sakura", .backdrop = NONE, .light = { 0xFFFFF3F6, 0xFFF9DCE4, 0xFF4A2C37, 0xFF87606F, 0xFFC2386B, 0xFFC4283C } },
};

fn int theme_named(String id) // -1: there is none
{
	foreach (i, &theme : THEMES) if (theme.id == id) return (int)i;
	return -1;
}

fn uint seen_on(uint color, uint ink, uint[] surfaces, float least) @private // Darker or lighter until it can be read on all of them (W4)
{
	for (int i = 0; i < 40; i++)
	{
		bool is_seen = true;
		foreach (surface : surfaces) if (contrast(color, surface) < least) is_seen = false;
		if (is_seen) break;
		color = mix(color, ink, 0.05f);
	}
	return color;
}

fn Palette palette_of(Colors* c)
{
	bool is_dark = luminance(c.base) < 0.2f;
	Palette p = {
		.is_dark = is_dark,
		.pastel = c.base,
		.well = is_dark ? mix(c.base, 0xFF000000, 0.15f) : mix(c.base, c.surface, 0.35f), // Deeper, not raised (M3)
		.field = is_dark ? mix(c.base, 0xFF000000, 0.30f) : mix(c.base, c.surface, 0.60f),
		.frost = mix(c.base, c.surface, is_dark ? 0.25f : 0.20f),
		.hairline = with_opacity(c.text, 0.15f),
		.ink = is_dark ? 0xFFFFFFFF : 0xFF000000,
	};
	uint[4] surfaces = { p.pastel, p.well, p.field, p.frost };
	p.text = seen_on(c.text, p.ink, &surfaces, 4.5f);
	p.muted = seen_on(c.muted, p.ink, &surfaces, 4.5f);
	p.negative = seen_on(c.red, p.ink, &surfaces, 4.5f);
	p.accent = seen_on(c.accent, p.ink, surfaces[:1], 3);
	p.on_accent = readable_on(p.accent);
	p.icon = seen_on(p.accent, p.ink, surfaces[:1], 4.5f);
	return p;
}

fn Palette palette_for(int theme, uint accent, bool is_dark) // Those of Windows, for themes that follow them
{
	Theme* t = &THEMES[theme];
	if (theme == 0) return palette_create(accent, is_dark);
	bool takes_dark = t.light.base == 0 || (is_dark && t.dark.base != 0);
	return palette_of(takes_dark ? &t.dark : &t.light);
}

struct Glass // How much of what is behind the window can be seen
{
	Backdrop backdrop; // Never THEME
	float bars;        // How opaque the footer is, 0 to 1
	float body;        // And what is above it
}

const Glass NO_GLASS = { NONE, 1, 1 };

fn Glass glass_for(Taste* taste) // If Windows allows it
{
	Theme* theme = &THEMES[taste.theme];
	Backdrop backdrop = taste.backdrop == THEME ? theme.backdrop : taste.backdrop;
	if (taste.transparency == 0) return NO_GLASS; // Nobody could see the backdrop
	if (taste.transparency > 0)
	{
		float opacity = 1 - (float)taste.transparency / 100;
		return { backdrop, opacity, opacity };
	}
	if (backdrop == NONE) return NO_GLASS;
	if (theme.opacity > 0) return { backdrop, (float)theme.opacity / 100, (float)theme.opacity / 100 };
	return { backdrop, 0.90f, 1 };
}

// For what lies on glass, where the wallpaper decides what can be read. Not if the list is opaque: there the theme knows better
fn Palette Palette.with_text(self, TextColor text, Glass* glass)
{
	if (text == THEME || self.is_contrast || glass.body == 1) return self;
	bool is_light = text == LIGHT;
	self.is_dark = is_light; // Then Windows also tints acrylic and mica to suit it
	self.text = is_light ? 0xFFFFFFFF : 0xFF1A1A1A; // Those of Brim
	self.muted = is_light ? 0xFFD6D6D6 : 0xFF383838;
	self.ink = is_light ? 0xFFFFFFFF : 0xFF000000;
	self.hairline = with_opacity(self.text, 0.20f);
	uint[1] behind = { is_light ? 0xFF1A1A1A : 0xFFFFFFFF }; // Light text was chosen for something dark, and the other way around
	self.icon = seen_on(self.accent, self.ink, &behind, 4.5f);
	return self;
}
