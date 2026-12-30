// %APPDATA%\Sextant\settings.json. "Start with Windows" is not in it: Windows itself remembers that.
module sextant::settings;
import sextant::files, sextant::json, sextant::keys, std::io;

struct Settings
{
	Shortcut open; // The shortcut that opens the window
}

fn void Settings.read(&self, String text) // Whatever is missing or damaged keeps its value
{
	if (self.open.key == 0) self.open = keys::DEFAULT;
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
		}
	}
}

fn String Settings.write(&self) => string::tformat("{\n  \"open\": \"%s\"\n}\n", self.open.text()); // Temporary
