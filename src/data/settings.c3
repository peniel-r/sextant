// %APPDATA%\Sextant\settings.json. "Start with Windows" is not in it: Windows itself remembers that.
module sextant::settings;
import sextant::files, sextant::json, sextant::keys, sextant::look, sextant::query, std::io;

struct Settings
{
	Shortcut open; // The shortcut that opens the window
	char[16] files_letters; // "f" and a space search only files. Empty: nothing does
	sz files_length;
	SearchEngine web;
	bool is_ready;
	long clipboard_days; // How long clips are kept. 0: none are
	long clipboard_mb;   // And how much of them
	bool expands_snippets; // Typing a keyword anywhere becomes its text. Has to see every key, so it is off at first
	Taste taste;
}

fn String Settings.files_alias(&self) => (String)self.files_letters[:self.files_length];

fn void Settings.set_files_alias(&self, String word) // One that cannot be typed as a word is not taken
{
	word = word.trim();
	if (word.len > self.files_letters.len || word.contains(" ")) return;
	foreach (i, c : word) self.files_letters[i] = c;
	self.files_length = word.len;
}

fn void Settings.read(&self, String text) // Whatever is missing or damaged keeps its value
{
	if (self.open.key == 0) self.open = keys::DEFAULT;
	if (!self.is_ready)
	{
		self.set_files_alias("f");
		self.clipboard_days = 90;
		self.clipboard_mb = 1024;
		self.taste.transparency = look::THEME_DECIDES;
	}
	self.is_ready = true;
	@pool()
	{
		self.read_members(text);
	};
}

fn void Settings.read_members(&self, String text)
{
	json::Reader reader = { .text = text };
	if (catch reader.expect('{')) return;
	bool first = true;
	while (true)
	{
		json::Member? member = reader.next(first);
		if (catch member) return;
		first = false;
		String? value = json::read_string(tmem, member.value);
		switch (member.key)
		{
			case "open":
				if (try value)
				{
					Shortcut? open = keys::parse(value);
					if (try open) self.open = open;
				}
			case "files": if (try value) self.set_files_alias(value);
			case "web":
				if (try value)
				{
					int engine = query::engine_named(value);
					if (engine >= 0) self.web = (SearchEngine)engine;
				}
			case "clipboard_days": read_number(member.value, 3650, &self.clipboard_days);
			case "clipboard_mb": read_number(member.value, 100000, &self.clipboard_mb);
			case "expand_snippets": if (member.value == "true" || member.value == "false") self.expands_snippets = member.value == "true";
			case "theme":
				if (try value)
				{
					int theme = look::theme_named(value);
					if (theme >= 0) self.taste.theme = theme;
				}
			case "backdrop": if (try value) foreach (i, id : look::BACKDROP_IDS) if (id == value) self.taste.backdrop = (Backdrop)i;
			case "text": if (try value) foreach (i, id : look::TEXT_IDS) if (id == value) self.taste.text = (TextColor)i;
			case "transparency":
				if (try value && value == "theme") { self.taste.transparency = look::THEME_DECIDES; } else { read_number(member.value, 100, &self.taste.transparency); }
		}
	}
}

fn String days_text(long days) => days == 0 ? "Off" : days == 365 ? "1 year" : days == 1 ? "1 day" : string::tformat("%d days", days); // Temporary

fn String space_text(long mb) => mb >= 1024 && mb % 1024 == 0 ? string::tformat("%d GB", mb / 1024) : string::tformat("%d MB", mb); // Temporary

fn String transparency_text(long percent) => percent == look::THEME_DECIDES ? "From the theme" : percent == 0 ? "None" : string::tformat("%d%%", percent); // Temporary

fn void read_number(String raw, long most, long* number) @private
{
	long? value = raw.to_long();
	if (try value && value >= 0 && value <= most) *number = value;
}

fn String Settings.write(&self) // Temporary
{
	DString out;
	out.tinit();
	out.appendf("{\n  \"open\": \"%s\",\n  \"files\": ", self.open.text());
	json::write_string(&out, self.files_alias());
	out.appendf(",\n  \"web\": \"%s\"", query::ENGINE_IDS[self.web.ordinal]);
	out.appendf(",\n  \"clipboard_days\": %d,\n  \"clipboard_mb\": %d,\n  \"expand_snippets\": %s", self.clipboard_days, self.clipboard_mb, self.expands_snippets ? "true" : "false");
	Taste* taste = &self.taste;
	out.appendf(",\n  \"theme\": \"%s\",\n  \"backdrop\": \"%s\",\n  \"text\": \"%s\",\n  \"transparency\": ",
		look::THEMES[taste.theme].id, look::BACKDROP_IDS[taste.backdrop.ordinal], look::TEXT_IDS[taste.text.ordinal]);
	if (taste.transparency == look::THEME_DECIDES) { out.append_string(`"theme"`); } else { out.appendf("%d", taste.transparency); }
	out.append_string("\n}\n");
	return out.str_view();
}
