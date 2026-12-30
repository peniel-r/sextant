// CapsLock as a key that is held down, like Ctrl. Decides what happens to each key before other programs get it. Knows
// nothing of windows.
module sextant::keys;

const uint CAPS = 0x14;

enum Verdict
{
	PASS,     // Other programs get it
	SWALLOW,
	START,    // One of the shortcuts. Swallowed, too
	RECORD,   // The user has pressed what is to become a shortcut. Swallowed, too
	LOCK,     // CapsLock was pressed alone, so it should do what it always does
}

struct Keyboard
{
	bool is_recording;
	bool is_caps_down;
	bool is_caps_used; // With another key
	ulong[4] swallowed; // A bit for each key that went down unseen: nobody should see it go up either
}

fn bool Keyboard.is_swallowed(&self, uint key) => (self.swallowed[(sz)(key >> 6 & 3)] >> (key & 63) & 1) != 0;

fn void Keyboard.swallow(&self, uint key, bool is_down)
{
	ulong bit = 1UL << (key & 63);
	ulong* bits = &self.swallowed[(sz)(key >> 6 & 3)];
	*bits = is_down ? *bits | bit : *bits & ~bit;
}

fn bool is_modifier(uint key) => (key >= 0x10 && key <= 0x12) || (key >= 0xA0 && key <= 0xA5) || key == 0x5B || key == 0x5C;

// `held` has the modifiers that are down. It gets the key and CapsLock, so for START and RECORD it is the whole shortcut
fn Verdict Keyboard.on_key(&self, uint key, bool is_down, Shortcut* held, Shortcut[] shortcuts)
{
	if (key > 0xFF) return PASS;
	if (key == CAPS)
	{
		if (is_down)
		{
			if (!self.is_caps_down) self.is_caps_used = false;
			self.is_caps_down = true;
			return SWALLOW;
		}
		if (!self.is_caps_down) return PASS; // It went down before we were listening
		self.is_caps_down = false;
		return self.is_caps_used || self.is_recording ? SWALLOW : LOCK;
	}
	if (is_modifier(key)) return PASS;
	if (!is_down)
	{
		if (!self.is_swallowed(key)) return PASS;
		self.swallow(key, false);
		return SWALLOW;
	}
	if (self.is_swallowed(key)) return SWALLOW; // Windows repeats it while it is held
	if (self.is_caps_down) self.is_caps_used = true;
	held.key = key;
	held.caps = self.is_caps_down;
	if (self.is_recording)
	{
		// Alone, these mean cancel and remove. The window gets them
		const uint BACKSPACE = 0x08;
		const uint ESCAPE = 0x1B;
		const uint DELETE = 0x2E;
		bool is_alone = !(held.alt || held.control || held.shift || held.windows || held.caps);
		if (key == ESCAPE || (is_alone && (key == BACKSPACE || key == DELETE))) return PASS;
		self.swallow(key, true);
		return RECORD;
	}
	if (!held.caps) return PASS; // Windows finds all the others
	foreach (&shortcut : shortcuts)
	{
		if (!shortcut.is_same(*held)) continue;
		self.swallow(key, true);
		return START;
	}
	return PASS;
}