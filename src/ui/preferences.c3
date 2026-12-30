// The settings: a row for each. What is changed counts at once and is saved, so there is nothing to confirm.
module sextant::app;
import sextant::clipboard, sextant::files, sextant::look, sextant::render, sextant::settings, sextant::ui, sextant::win, std::math;

enum Setting { OPENER, START, DAYS, SPACE, EXPAND, ALIAS }

const int SETTING_COUNT = (int)Setting::len;
const float KNOB_WAY = 20; // Of a switch
const long[*] DAYS_TO_CHOOSE = { 7, 30, 90, 365, 0 };
const long[*] SPACE_TO_CHOOSE = { 100, 500, 1024, 5120 }; // MB

const String[2][SETTING_COUNT] SETTING_TEXTS = {
	{ "Shortcut that opens Sextant", "The same one closes it again" },
	{ "Start with Windows", "Sextant is ready as soon as you have signed in" },
	{ "Keep what you copy", "What is older is deleted. What is marked as private is never kept" },
	{ "Space for what you copy", "When it is full, the oldest is deleted" },
	{ "Expand snippets while typing", "A keyword typed in any app becomes its text. For that, Sextant has to see every key" },
	{ "Word for files only", "With it and a space in front, only files and folders are found. Empty: none" },
};

fn void enter_settings()
{
	app.setting = OPENER;
	app.is_moved = true;
	app.fields[0].init(app.settings.files_alias());
	foreach (i, &knob : app.knobs) knob.set(is_on(i == 0 ? Setting.START : Setting.EXPAND) ? KNOB_WAY : 0);
}

fn bool is_switch(Setting setting) => setting == START || setting == EXPAND;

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
		default: return is_on(setting) ? "On" : "Off";
	}
}

fn void change(Setting setting)
{
	app.setting = setting;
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
		case DAYS:
		case SPACE: app.wants_choice = true; // A menu waits for the user, and a message of Windows must not
		case ALIAS: app.fields[0].select_all();
	}
}

fn void settings_changed()
{
	app.has_new_settings = true;
	app.must_save = true;
}

fn void choose_value() => @pool() // With a menu of Windows (W8). Stepping through the values would delete clips on the way
{
	app.wants_choice = false;
	bool is_days = app.setting == DAYS;
	long[] values = is_days ? DAYS_TO_CHOOSE[..] : SPACE_TO_CHOOSE[..];
	String[8] texts;
	sz now = -1;
	foreach (i, value : values)
	{
		texts[i] = !is_days ? settings::space_text(value) : value > 0 ? settings::days_text(value) : "Nothing, and delete the history";
		if (value == (is_days ? (keeps_clips() ? app.settings.clipboard_days : 0) : app.settings.clipboard_mb)) now = i;
	}
	float scale = render::scale();
	Box row = setting_box(app.setting);
	sz chosen = win::choose(app.window, texts[:values.len], now, (int)((row.right() - 12) * scale), (int)((row.bottom() - 8) * scale));
	app.is_dirty = true;
	if (chosen < 0 || chosen == now) return;
	if (is_days) { app.settings.clipboard_days = values[chosen]; } else { app.settings.clipboard_mb = values[chosen]; }
	if (app.settings.clipboard_mb == 0) app.settings.clipboard_mb = 1024;
	settings_changed();
	drop_old_clips();
	if (!listen_to_clips()) report("Windows does not tell Sextant what is copied");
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
		default: return app.setting == ALIAS && edit_key(&app.fields[0], key, control, shift);
	}
	if (app.is_moved) app.setting = (Setting)((at + SETTING_COUNT) % SETTING_COUNT);
	app.is_moved = true;
	if (app.setting == ALIAS) app.fields[0].select_all();
	return true;
}

// ---- Drawing

fn Box setting_box(Setting setting) => { 6, HEADER + 6 + (float)setting.ordinal * (ROW + GAP), WIDTH - 12, ROW };

fn void draw_settings(Box box)
{
	bool is_sliding = app.slide.value != 0;
	if (is_sliding) render::layer(box, 1 - math::abs(app.slide.value) / VIEW_WAY);
	for (int i = 0; i < SETTING_COUNT; i++) draw_setting((Setting)i);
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
	add_part({ .role = TEXT, .box = { box.x, box.y + 26, box.width, 16 } }, about);
	if (has_focus && !p.is_contrast) render::fill(box, look::with_opacity(p.accent, p.is_dark ? 0.24f : 0.16f), 6);
	plate(id, box, 6, ROW, false);
	if (has_focus) render::outline(box, p.accent, 6, 2);
	render::text(name, { box.x + 12, box.y + 5, box.width - 160, 20 }, p.text, { .size = 14 });
	render::text(about, { box.x + 12, box.y + 25, box.width - 160, 18 }, p.muted, { .size = 12 });
	float right = box.right() - 12;
	switch (setting)
	{
		case START:
		case EXPAND: draw_switch(&app.knobs[setting == START ? 0 : 1], { right - 40, box.y + 14, 40, 20 }, part.is_on);
		case ALIAS:
			Box well = { right - 120, box.y + 8, 120, 32 };
			bool is_typed_into = app.setting == ALIAS;
			draw_well(well, is_typed_into);
			draw_line(&app.fields[0], { well.x + 10, well.y + 1, well.width - 20, well.height - 2 }, "None", is_typed_into);
		case DAYS:
		case SPACE:
			float x = crisp(right - 5);
			float y = crisp(box.y + box.height / 2);
			render::line(x - 4, y - 2, x, y + 2, p.muted, hair());
			render::line(x, y + 2, x + 4, y - 2, p.muted, hair());
			detail(value_of(setting), right - 18, box, p.text);
		case OPENER: detail(value_of(setting), right, box, p.text);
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