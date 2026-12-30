// %APPDATA%\Sextant\settings.json. "Start with Windows" is not in it: Windows itself remembers that.
module sextant::settings;
import sextant::files, sextant::json, sextant::keys, std::io;

struct Settings
{
	Shortcut open; // The shortcut that opens the window
	char[16] files_letters; // "f" and a space search only files. Empty: nothing does
	sz files_length;
	bool is_ready;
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
	if (!self.is_ready) self.set_files_alias("f");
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
		}
	}
}

fn String Settings.write(&self) // Temporary
{
	DString out;
	out.tinit();
	out.appendf("{\n  \"open\": \"%s\",\n  \"files\": ", self.open.text());
	json::write_string(&out, self.files_alias());
	out.append_string("\n}\n");
	return out.str_view();
}
