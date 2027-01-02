// What a frame has put on the screen: each part has a place, a role and a name. Mouse, keyboard and screen readers all use
// this one list, so nothing can work for one of them alone.
module sextant::ui;
import sextant::look, std::collections::list;

enum Role { TEXT, BUTTON, TAB, CHECK, RADIO, FIELD, ITEM }

enum Action
{
	NOTHING, // Only takes the click away from what is below
	FIELD, RESULT, OPEN,
	SHORTCUTS, BACK, RECORDING, REMOVE, CANCEL,
	DELETE_ONE, NEW, EDIT, PASTE,
	SETTINGS, SETTING, ACTIONS, FILTER, FILL_IN, PLACEHOLDER,
}

struct Part
{
	ulong id;
	Action action;
	Role role;
	long value;
	String key;      // What it is about, or empty. Valid until the results change
	Box box;
	Box visible;     // Of the box, what is not cut off
	Spring* scroll;  // What moves it into view
	bool is_on;
	bool takes_focus;
	bool has_tip;    // Its name appears next to it, as it has only an icon
	char[120] letters;
	int length;
}

fn String Part.name(&self) => (String)self.letters[:self.length];

fn ulong id_of(Action action, long value = 0, String key = "")
{
	ulong hash = 14695981039346656037;
	hash = (hash ^ (ulong)action.ordinal) * 1099511628211;
	hash = (hash ^ (ulong)value) * 1099511628211;
	foreach (c : key) hash = (hash ^ c) * 1099511628211;
	return hash == 0 ? 1 : hash;
}

struct Parts
{
	List{Part} all;
	sz top; // Where the parts of the uppermost surface begin. The Tab key stays within them
}

fn void Parts.clear(&self)
{
	self.all.clear();
	self.top = 0;
}

fn Box intersect(Box a, Box b)
{
	float x = a.x > b.x ? a.x : b.x;
	float y = a.y > b.y ? a.y : b.y;
	float right = a.right() < b.right() ? a.right() : b.right();
	float bottom = a.bottom() < b.bottom() ? a.bottom() : b.bottom();
	return right > x && bottom > y ? { x, y, right - x, bottom - y } : { x, y, 0, 0 };
}

fn void Parts.add(&self, Part part, String name)
{
	sz length = name.len < part.letters.len ? name.len : part.letters.len;
	while (length > 0 && length < name.len && (name[length] & 0xC0) == 0x80) length--;
	foreach (i, c : name[:length]) part.letters[i] = c == '\n' ? ' ' : c;
	part.length = (int)length;
	self.all.push(part);
}

fn Part* Parts.at(&self, float x, float y) // The uppermost one
{
	for (sz i = self.all.len(); i > 0; i--)
	{
		Part* part = self.all.get_ref(i - 1);
		if (part.role != TEXT && part.visible.has(x, y)) return part;
	}
	return null;
}

fn Part* Parts.find(&self, ulong id)
{
	if (id == 0) return null;
	foreach (&part : self.all) if (part.id == id) return part;
	return null;
}

fn Part* Parts.next(&self, ulong id, bool forward) // The one to get the focus. Goes around at the end
{
	sz count = self.all.len() - self.top;
	if (count <= 0) return null;
	sz at = forward ? -1 : 0;
	for (sz i = 0; i < count; i++) if (self.all.get_ref(self.top + i).id == id) at = i;
	for (sz i = 0; i < count; i++)
	{
		at = forward ? (at + 1) % count : (at + count - 1) % count;
		Part* part = self.all.get_ref(self.top + at);
		if (part.takes_focus) return part;
	}
	return null;
}
