// What can be done with a result, in the order of the menu. The first one is what Enter does. Knows nothing of windows.
module sextant::actions;

enum Deed { OPEN, ELEVATE, PASTE, SHOW, COPY, COPY_PATH, RECYCLE, PIN, EDIT, NEW, DELETE, RECORD, REMOVE_KEYS, SHORTCUTS, LINE }

enum Kind { NOTHING, APP, FILE, CLIP, SNIPPET, WEB, SUM }

struct Subject
{
	Kind kind;
	bool is_in_search;   // And not in a list of its own
	bool is_in_panel;    // The one with the shortcuts of apps
	bool has_place;      // It is a file, or a program that is one
	bool has_shortcut;
	bool is_drive;       // Cannot be moved anywhere
	bool opens;          // A clip that a player opens instead of being pasted
	bool is_pinned;
	bool runs;           // Windows does something, and nothing opens
	bool can_elevate;    // An app that can run as administrator
}

struct Entry
{
	Deed deed;
	String text; // & is in front of the letter that chooses it
	String key;
}

const int MOST = 12;

fn void add(Entry[] all, sz* count, Deed deed, String text, String key = "") @private => all[(*count)++] = { deed, text, key };

fn Entry[] list_for(Subject* s) // Temporary
{
	Entry[] all = mem::talloc_array(Entry, MOST);
	sz n;
	if (s.is_in_panel)
	{
		if (s.kind != APP) return {};
		add(all, &n, RECORD, "&Record a shortcut", "Enter");
		if (s.has_shortcut) add(all, &n, REMOVE_KEYS, "Re&move its shortcut");
		return all[:n];
	}
	if (s.kind == SUM)
	{
		add(all, &n, COPY, "&Copy", "Enter");
		add(all, &n, PASTE, "&Paste", "Ctrl+Enter");
	}
	bool pastes = s.kind == SNIPPET || (s.kind == CLIP && !s.opens);
	if (s.kind != NOTHING && s.kind != SUM) add(all, &n, pastes ? Deed.PASTE : Deed.OPEN, pastes ? "&Paste" : s.runs ? "&Run" : "&Open", "Enter");
	if (s.kind == APP && s.can_elevate) add(all, &n, ELEVATE, "&Run as Administrator");
	if (s.kind == CLIP && s.opens) add(all, &n, PASTE, "&Paste", "Ctrl+Enter");
	if (s.kind == CLIP || s.kind == SNIPPET) add(all, &n, COPY, "&Copy", "Ctrl+C"); // Without pasting it
	if (s.has_place)
	{
		add(all, &n, SHOW, "&Show in Explorer", s.kind == CLIP ? "" : "Ctrl+Enter"); // There it pastes
		if (s.kind == FILE) add(all, &n, COPY, "&Copy", "Ctrl+C");
		add(all, &n, COPY_PATH, "Copy p&ath", "Ctrl+Shift+C");
	}
	if (s.kind == FILE && !s.is_drive) add(all, &n, RECYCLE, "Move to the Recycle &Bin");
	if (s.kind == SNIPPET && !s.is_in_search)
	{
		add(all, &n, EDIT, "&Edit", "Ctrl+E");
		add(all, &n, NEW, "&New", "Ctrl+N");
	}
	if (s.kind == CLIP) add(all, &n, PIN, s.is_pinned ? "Unp&in" : "P&in to the top", "Ctrl+P");
	if ((s.kind == CLIP || s.kind == SNIPPET) && !s.is_in_search) add(all, &n, DELETE, "&Delete", "Shift+Del");
	if (s.kind == APP)
	{
		add(all, &n, RECORD, s.has_shortcut ? "Change its shor&tcut…" : "Give it a shor&tcut…");
		if (s.has_shortcut) add(all, &n, REMOVE_KEYS, "Re&move its shortcut");
	}
	if (s.is_in_search)
	{
		if (n > 0) add(all, &n, LINE, "");
		add(all, &n, SHORTCUTS, "Shortcuts of a&ll apps", "Ctrl+Shift+K");
	}
	return all[:n];
}

// Whether Windows itself would offer it. The program is empty for apps of the Store. Some of them are ordinary programs in a
// package, such as the Terminal, and the others can never run as administrator
fn bool may_elevate(String program, uint host) => @pool()
{
	const uint PACKAGED_PROGRAM = 2;
	String small = program.to_lower_tcopy();
	return host == PACKAGED_PROGRAM || small.ends_with(".exe") || small.ends_with(".msc");
}

fn bool has(Entry[] all, Deed deed)
{
	foreach (one : all) if (one.deed == deed) return true;
	return false;
}