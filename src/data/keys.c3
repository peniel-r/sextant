// Shortcuts as people write them, such as Alt+Space. Knows nothing of windows, only the numbers that Windows gives keys.
module sextant::keys;

excuse { NO_SHORTCUT }

struct Shortcut
{
	bool alt;
	bool control;
	bool shift;
	bool windows;
	bool caps; // CapsLock held down. Windows has no such shortcuts, so a hook has to find them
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

fn Shortcut? parse(String text) => @pool() // With at least one of Alt, Ctrl, Win and Caps, or it would take a key from every app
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
			case is_same(part, "caps"): shortcut.caps = true;
			default:
				if (shortcut.key != 0) return NO_SHORTCUT~;
				uint? key = key_named(part);
				if (catch key) return NO_SHORTCUT~;
				shortcut.key = key;
		}
	}
	if (!shortcut.is_usable()) return NO_SHORTCUT~;
	return shortcut;
}

fn bool Shortcut.is_usable(&self) => has_name(self.key) && (self.alt || self.control || self.windows || self.caps);

fn bool has_name(uint key) @private // Other keys are at other places on other keyboards
{
	if ((key >= 'A' && key <= 'Z') || (key >= '0' && key <= '9') || (key >= 0x70 && key <= 0x87)) return true;
	foreach (named : NAMED) if (named.key == key) return true;
	return false;
}

fn bool Shortcut.is_same(&self, Shortcut other) => self.pack() == other.pack();

fn uint Shortcut.pack(&self) // For a message of Windows
{
	return (self.key & 0xFF) | (self.alt ? 0x100 : 0) | (self.control ? 0x200 : 0) | (self.shift ? 0x400 : 0)
		| (self.windows ? 0x800 : 0) | (self.caps ? 0x1000 : 0);
}

fn Shortcut unpack(uint packed)
{
	return { .alt = packed & 0x100 != 0, .control = packed & 0x200 != 0, .shift = packed & 0x400 != 0, .windows = packed & 0x800 != 0,
	         .caps = packed & 0x1000 != 0, .key = packed & 0xFF };
}

fn String Shortcut.text(&self) // Temporary
{
	DString out;
	out.tinit();
	if (self.caps) out.append_string("Caps+");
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
