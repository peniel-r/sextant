// The settings: a row for each. What is changed counts at once and is saved, so there is nothing to confirm.
module sextant::app;
import sextant::clipboard, sextant::files, sextant::look, sextant::query, sextant::render, sextant::settings, sextant::ui, sextant::win, std::math;

enum Setting { OPENER, START, THEME, BACKDROP, TRANSPARENCY, TEXT_COLOR, DAYS, SPACE, EXPAND, WEB, ALIAS }

const int SETTING_COUNT = (int)Setting::len;
const float SETTING_ROW = 38; // A little less than in a list, so that nearly all of them can be seen
const float KNOB_WAY = 20; // Of a switch
const long[*] DAYS_TO_CHOOSE = { 7, 30, 90, 365, 0 };
const long[*] SPACE_TO_CHOOSE = { 100, 500, 1024, 5120 }; // MB
const long[*] TRANSPARENCY_TO_CHOOSE = { look::THEME_DECIDES, 0, 5, 10, 15, 20, 30, 40, 50, 60, 70, 80, 90, 100 };

const String[2][SETTING_COUNT] SETTING_TEXTS = {
	{ "Shortcut that opens Sextant", "The same one closes it again" },
	{ "Start with Windows", "Sextant is ready as soon as you have signed in" },
	{ "Theme", "The colors. Left and Right try one after the other" },
	{ "Backdrop", "What Windows shows behind the window" },
	{ "Transparency", "How much of it shines through. The more, the harder it is to read" },
	{ "Text", "Where the window is transparent. Dark or light, to suit what is behind it" },
	{ "Keep what you copy", "What is older is deleted. What is marked as private is never kept" },
	{ "Space for what you copy", "When it is full, the oldest is deleted" },
	{ "Expand snippets while typing", "A keyword typed in any app becomes its text. For that, Sextant has to see every key" },
	{ "Search the web with", "Opens in your browser. ? in front searches only the web" },
	{ "Word for files only", "With it and a space in front, only files and folders are found. Empty: none" },
};

const IconKind[SETTING_COUNT] SETTING_ICONS = { KEYBOARD, RUN, PAINT, LAYERS, DROP, LETTER, CLOCK, DISK, RENAME, GLOBE, FOLDER };

fn void enter_settings()
{
	app.setting = OPENER;
	app.scroll.set(0);
	app.is_moved = true;
	app.fields[0].init(app.settings.files_alias());
	foreach (i, &knob : app.knobs) knob.set(is_on(i == 0 ? Setting.START : Setting.EXPAND) ? KNOB_WAY : 0);
}

fn bool is_switch(Setting setting) => setting == START || setting == EXPAND;

fn bool is_of_look(Setting setting) => setting == THEME || setting == BACKDROP || setting == TRANSPARENCY || setting == TEXT_COLOR;

fn bool is_stepped(Setting setting) => is_of_look(setting) || setting == WEB;

fn bool is_on(Setting setting)
{
	if (setting == EXPAND) return app.settings.expands_snippets;
	return app.is_apart ? app.pretends_to_start : win::starts_with_windows(); // Tests leave the settings of Windows alone
}

fn String value_of(Setting setting) // Temporary
{
	switch (setting)
	{
		case OPENER: return app.settings.open.text();
		case DAYS: return settings::days_text(keeps_clips() ? app.settings.clipboard_days : 0);
		case SPACE: return settings::space_text(app.settings.clipboard_mb);
		case ALIAS: return app.settings.files_alias();
		case WEB: return query::ENGINE_NAMES[app.settings.web.ordinal];
		case THEME: return look::THEMES[app.settings.taste.theme].name;
		case BACKDROP: return look::BACKDROP_NAMES[app.settings.taste.backdrop.ordinal];
		case TRANSPARENCY: return settings::transparency_text(app.settings.taste.transparency);
		case TEXT_COLOR: return look::TEXT_NAMES[app.settings.taste.text.ordinal];
		default: return is_on(setting) ? "On" : "Off";
	}
}

fn void change(Setting setting)
{
	app.setting = setting;
	scroll_to_setting(setting);
	app.is_dirty = true;
	report("");
	switch (setting)
	{
		case OPENER: record_opener();
		case START:
			bool does = !is_on(START);
			if (app.is_apart) { app.pretends_to_start = does; } else { win::set_starts_with_windows(does); }
			if (is_on(START) != does) report("Windows did not take this setting");
		case EXPAND:
			app.settings.expands_snippets = !app.settings.expands_snippets;
			if (!listen())
			{
				app.settings.expands_snippets = false;
				report("Windows does not let Sextant see the keys");
			}
			settings_changed();
		case THEME:
		case BACKDROP:
		case TRANSPARENCY:
		case TEXT_COLOR:
		case DAYS:
		case SPACE:
		case WEB: app.wants_choice = true; // A menu waits for the user, and a message of Windows must not
		case ALIAS: app.fields[0].select_all();
	}
}

fn void settings_changed()
{
	app.has_new_settings = true;
	app.must_save = true;
}

fn String[] choices(Setting setting, sz* now) // Temporary. And which of them it is now, or -1
{
	Taste* taste = &app.settings.taste;
	String[] texts;
	*now = -1;
	switch (setting)
	{
		case THEME:
			texts = mem::talloc_array(String, look::THEMES.len);
			foreach (i, &theme : look::THEMES) texts[i] = theme.name;
			*now = taste.theme;
		case BACKDROP:
			texts = mem::talloc_array(String, look::BACKDROP_NAMES.len);
			foreach (i, name : look::BACKDROP_NAMES) texts[i] = name;
			*now = taste.backdrop.ordinal;
		case TEXT_COLOR:
			texts = mem::talloc_array(String, look::TEXT_NAMES.len);
			foreach (i, name : look::TEXT_NAMES) texts[i] = name;
			*now = taste.text.ordinal;
		case WEB:
			texts = mem::talloc_array(String, query::ENGINE_NAMES.len);
			foreach (i, name : query::ENGINE_NAMES) texts[i] = name;
			*now = app.settings.web.ordinal;
		case TRANSPARENCY:
			texts = mem::talloc_array(String, TRANSPARENCY_TO_CHOOSE.len);
			foreach (i, value : TRANSPARENCY_TO_CHOOSE)
			{
				texts[i] = settings::transparency_text(value);
				if (value == taste.transparency) *now = i;
			}
		case DAYS:
			texts = mem::talloc_array(String, DAYS_TO_CHOOSE.len);
			foreach (i, value : DAYS_TO_CHOOSE)
			{
				texts[i] = value > 0 ? settings::days_text(value) : "Nothing, and delete the history";
				if (value == (keeps_clips() ? app.settings.clipboard_days : 0)) *now = i;
			}
		default:
			texts = mem::talloc_array(String, SPACE_TO_CHOOSE.len);
			foreach (i, value : SPACE_TO_CHOOSE)
			{
				texts[i] = settings::space_text(value);
				if (value == app.settings.clipboard_mb) *now = i;
			}
	}
	return texts;
}

fn void take_choice(Setting setting, sz chosen)
{
	Taste* taste = &app.settings.taste;
	switch (setting)
	{
		case THEME: taste.theme = (int)chosen;
		case BACKDROP: taste.backdrop = (Backdrop)(int)chosen;
		case TEXT_COLOR: taste.text = (TextColor)(int)chosen;
		case TRANSPARENCY: taste.transparency = TRANSPARENCY_TO_CHOOSE[chosen];
		case WEB: app.settings.web = (SearchEngine)(int)chosen;
		case DAYS: app.settings.clipboard_days = DAYS_TO_CHOOSE[chosen];
		default: app.settings.clipboard_mb = SPACE_TO_CHOOSE[chosen];
	}
	app.is_dirty = true;
	settings_changed();
	if (setting == WEB) return;
	if (is_of_look(setting))
	{
		if (on_look_changed()) win::set_backdrop(app.window, &app.look);
		return;
	}
	if (app.settings.clipboard_mb == 0) app.settings.clipboard_mb = 1024;
	drop_old_clips();
	if (!listen_to_clips()) report("Windows does not tell Sextant what is copied");
}

fn void choose_value() => @pool() // With a menu of Windows (W8). Stepping through the values would delete clips on the way
{
	app.wants_choice = false;
	sz now;
	String[] texts = choices(app.setting, &now);
	float scale = render::scale();
	Box row = setting_box(app.setting);
	row.y += app.scroll.value - app.scroll.target; // Where it will be, if it is still on its way
	sz chosen = win::choose(app.window, texts, now, (int)((row.right() - 12) * scale), (int)((row.bottom() - 8) * scale));
	app.is_dirty = true;
	if (chosen >= 0 && chosen != now) take_choice(app.setting, chosen);
}

fn void step_value(sz by) => @pool() // Only what does no harm on the way
{
	sz now;
	String[] texts = choices(app.setting, &now);
	sz next = math::clamp(now + by, (sz)0, texts.len - 1); // A value from the file that is not in the list begins at the first one
	if (next != now) take_choice(app.setting, next);
}

fn void take_alias() // After each letter. It is saved with the next change, or when the window closes
{
	String word = app.fields[0].str().trim();
	app.settings.set_files_alias(word);
	report(app.settings.files_alias() == word ? "" : "One word with at most 16 letters");
	app.has_new_settings = true;
}

fn void on_setting_text(String text)
{
	if (app.setting == ALIAS)
	{
		if (text == " ") return;
		app.is_moved = true;
		app.fields[0].insert(text, true);
		take_alias();
	}
	else if (text == " ")
	{
		press_setting();
	}
}

fn void press_setting() // The first key only shows where the keyboard is (W3)
{
	if (app.is_moved) change(app.setting);
	app.is_moved = true;
}

fn bool on_setting_key(win::Key key, bool control, bool shift)
{
	int at = app.setting.ordinal;
	switch (key)
	{
		case ENTER:
			press_setting();
			return true;
		case UP: at--;
		case DOWN: at++;
		case TAB: at += shift ? -1 : 1;
		case PAGE_UP: at = 0;
		case PAGE_DOWN: at = SETTING_COUNT - 1;
		case LEFT:
		case RIGHT:
			if (is_stepped(app.setting))
			{
				if (app.is_moved) step_value(key == LEFT ? -1 : 1);
				app.is_moved = true;
				return true;
			}
			return app.setting == ALIAS && edit_key(&app.fields[0], key, control, shift);
		default: return app.setting == ALIAS && edit_key(&app.fields[0], key, control, shift);
	}
	if (app.is_moved) app.setting = (Setting)((at + SETTING_COUNT) % SETTING_COUNT);
	app.is_moved = true;
	scroll_to_setting(app.setting);
	if (app.setting == ALIAS) app.fields[0].select_all();
	return true;
}

// ---- Drawing

fn void scroll_to_setting(Setting setting)
{
	float top = (float)setting.ordinal * (SETTING_ROW + GAP);
	float to = app.scroll.target;
	float room = LIST - 10;
	if (top < to) to = top;
	if (top + SETTING_ROW > to + room) to = top + SETTING_ROW - room;
	scroll_to(to);
}

fn Box setting_box(Setting setting) => { 6, HEADER + 6 + (float)setting.ordinal * (SETTING_ROW + GAP) - app.scroll.value, WIDTH - 12, SETTING_ROW };

fn void draw_settings(Box box)
{
	Box inside = { box.x, box.y + 6, box.width, box.height - 10 };
	bool is_sliding = app.slide.value != 0;
	if (is_sliding) render::layer(inside, 1 - math::abs(app.slide.value) / VIEW_WAY);
	render::clip(inside);
	app.clip = inside;
	for (int i = 0; i < SETTING_COUNT; i++)
	{
		Box row = setting_box((Setting)i);
		if (row.bottom() >= inside.y && row.y <= inside.bottom()) draw_setting((Setting)i);
	}
	app.clip = {};
	render::unclip();
	if (is_sliding) render::unlayer();
}

fn void draw_setting(Setting setting) => @pool()
{
	Palette* p = &app.look.palette;
	Box box = setting_box(setting);
	box.x += app.slide.value;
	String name = SETTING_TEXTS[setting.ordinal][0];
	String about = SETTING_TEXTS[setting.ordinal][1];
	bool has_focus = app.setting == setting && app.is_moved;
	Role role = is_switch(setting) ? Role.CHECK : setting == ALIAS ? Role.FIELD : Role.BUTTON;
	Part part = { .action = SETTING, .value = setting.ordinal, .role = role, .box = box, .is_on = is_switch(setting) && is_on(setting), .takes_focus = true };
	ulong id = add_part(part, role == BUTTON ? string::tformat("%s, %s", name, value_of(setting)) : name);
	add_part({ .role = TEXT, .box = { box.x, box.y + 20, box.width, 16 } }, about);
	if (has_focus && !p.is_contrast) render::fill(box, look::with_opacity(p.accent, p.is_dark ? 0.24f : 0.16f), 6);
	plate(id, box, 6, ROW, false);
	if (has_focus) render::outline(box, p.accent, 6, 2);
	IconKind icon = SETTING_ICONS[setting.ordinal];
	// Without the files, all of them go without: one that we can draw ourselves would look lost
	uint color = has_focus ? p.text : p.icon; // On a row with a tint of the accent, the accent could not be seen well enough (W4)
	if (glyph_of(icon, IN_ROW, color).picture) draw_icon(icon, { box.x + 8, box.y, ICON, box.height }, color, IN_ROW);
	render::text(name, { box.x + 52, box.y, box.width - 212, 20 }, p.text, { .size = 14 });
	render::text(about, { box.x + 52, box.y + 18, box.width - 212, 18 }, p.muted, { .size = 12 });
	float right = box.right() - 12;
	switch (setting)
	{
		case START:
		case EXPAND: draw_switch(&app.knobs[setting == START ? 0 : 1], { right - 40, box.y + 9, 40, 20 }, part.is_on);
		case ALIAS:
			Box well = { right - 120, box.y + 4, 120, 30 };
			bool is_typed_into = app.setting == ALIAS;
			draw_well(well, is_typed_into);
			draw_line(&app.fields[0], { well.x + 10, well.y + 1, well.width - 20, well.height - 2 }, "None", &app.look.solid, is_typed_into);
		case OPENER: detail(value_of(setting), right, box, p.text);
		default:
			float x = crisp(right - 5);
			float y = crisp(box.y + box.height / 2);
			render::line(x - 4, y - 2, x, y + 2, p.muted, hair());
			render::line(x, y + 2, x + 4, y - 2, p.muted, hair());
			detail(value_of(setting), right - 18, box, p.text);
	}
}

fn void draw_switch(Spring* knob, Box box, bool is_on)
{
	Palette* p = &app.look.palette;
	float to = is_on ? KNOB_WAY : 0;
	if (knob.target != to) knob.aim(to, look::seconds_for(KNOB_WAY, app.look.is_animated));
	tick(knob);
	float amount = math::clamp(knob.value / KNOB_WAY, 0.0f, 1.0f);
	render::outline(box, p.is_contrast ? p.text : p.muted, 10, hair());
	render::fill(box, look::with_opacity(p.accent, amount), 10);
	render::fill({ box.x + 4 + knob.value, box.y + 4, 12, 12 }, look::mix(p.muted, p.on_accent, amount), 6);
}