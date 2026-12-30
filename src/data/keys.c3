// Shortcuts as people write them, such as Alt+Space. Knows nothing of windows, only the numbers that Windows gives keys.
module sextant::keys;

excuse { NO_SHORTCUT }

struct Shortcut
{
	bool alt;
	bool control;
	bool shift;
	bool windows;
	uint key; // Its number in Windows. 0: none
}

const Shortcut DEFAULT = { .alt = true, .key = 0x20 };

struct Named @private { String name; uint key; }

const Named[*] NAMED @private = {
	{ "Space", 0x20 }, { "Tab", 0x09 }, { "Enter", 0x0D }, { "Backspace", 0x08 }, { "Delete", 0x2E }, { "Insert", 0x2D },
	{ "Home", 0x24 }, { "End", 0x23 }, { "PageUp", 0x21 }, { "PageDown", 0x22 },
	{ "Left", 0x25 }, { "Up", 0x26 }, { "Right", 0x27 }, { "Down", 0x28 },
};

fn uint? key_named(String name) @private
{
	if (name.len == 1)
	{
		char c = name[0];
		if (c >= 'a' && c <= 'z') c -= 32;
		if ((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) return c;
	}
	foreach (named : NAMED) if (is_same(named.name, name)) return named.key;
	if (name.len >= 2 && (name[0] == 'F' || name[0] == 'f'))
	{
		int number = name[1..].to_int()!;
		if (number >= 1 && number <= 24) return 0x6F + (uint)number;
	}
	return NO_SHORTCUT~;
}

fn bool is_same(String a, String b) @private => @pool()
{
	return a.to_lower_tcopy() == b.to_lower_tcopy();
}

fn Shortcut? parse(String text) => @pool() // With at least one of Alt, Ctrl and Win, or it would take a key from every app
{
	Shortcut shortcut;
	foreach (part : text.tsplit("+"))
	{
		part = part.trim();
		switch
		{
			case is_same(part, "alt"): shortcut.alt = true;
			case is_same(part, "ctrl"): shortcut.control = true;
			case is_same(part, "shift"): shortcut.shift = true;
			case is_same(part, "win"): shortcut.windows = true;
			default:
				if (shortcut.key != 0) return NO_SHORTCUT~;
				uint? key = key_named(part);
				if (catch key) return NO_SHORTCUT~;
				shortcut.key = key;
		}
	}
	if (shortcut.key == 0 || !(shortcut.alt || shortcut.control || shortcut.windows)) return NO_SHORTCUT~;
	return shortcut;
}

fn String Shortcut.text(&self) // Temporary
{
	DString out;
	out.tinit();
	if (self.windows) out.append_string("Win+");
	if (self.control) out.append_string("Ctrl+");
	if (self.alt) out.append_string("Alt+");
	if (self.shift) out.append_string("Shift+");
	foreach (named : NAMED)
	{
		if (named.key != self.key) continue;
		out.append_string(named.name);
		return out.str_view();
	}
	if (self.key >= 0x70 && self.key <= 0x87)
	{
		out.appendf("F%d", self.key - 0x6F);
	}
	else
	{
		out.append_char((char)self.key);
	}
	return out.str_view();
}
