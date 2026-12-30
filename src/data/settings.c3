// %APPDATA%\Sextant\settings.json. "Start with Windows" is not in it: Windows itself remembers that.
module sextant::settings;
import sextant::files, sextant::json, sextant::keys, std::io;

struct Settings
{
	Shortcut open; // The shortcut that opens the window
	char[16] files_letters; // "f" and a space search only files. Empty: nothing does
	sz files_length;
	bool is_ready;
	long clipboard_days; // How long clips are kept. 0: none are
	long clipboard_mb;   // And how much of them
	bool expands_snippets; // Typing a keyword anywhere becomes its text. Has to see every key, so it is off at first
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
			case "clipboard_days": read_number(member.value, 3650, &self.clipboard_days);
			case "clipboard_mb": read_number(member.value, 100000, &self.clipboard_mb);
			case "expand_snippets": if (member.value == "true" || member.value == "false") self.expands_snippets = member.value == "true";
		}
	}
}

fn String days_text(long days) => days == 0 ? "Off" : days == 365 ? "1 year" : days == 1 ? "1 day" : string::tformat("%d days", days); // Temporary

fn String space_text(long mb) => mb >= 1024 && mb % 1024 == 0 ? string::tformat("%d GB", mb / 1024) : string::tformat("%d MB", mb); // Temporary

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
	out.appendf(",\n  \"clipboard_days\": %d,\n  \"clipboard_mb\": %d,\n  \"expand_snippets\": %s\n}\n", self.clipboard_days, self.clipboard_mb, self.expands_snippets ? "true" : "false");
	return out.str_view();
}
