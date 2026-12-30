// A text that the user edits, without anything about windows or drawing. Positions count bytes of UTF-8 and never lie
// inside a character.
module sextant::edit;
import std::collections::list;

const sz MOST = 4000; // Bytes
const sz UNDO_STEPS = 50;

struct Snapshot
{
	String text;
	sz caret;
}

struct Edit
{
	DString text;
	sz caret;
	sz anchor;     // What lies between them is selected
	bool has_lines;
	bool is_typing; // The next character belongs to the same step of undo
	List{Snapshot} before;
}

enum Unit { CHARACTER, WORD, LINE }

fn void Edit.init(&self, String text, bool has_lines = false)
{
	self.free();
	self.text.init(mem);
	self.text.append_string(text);
	self.before.init(mem);
	self.has_lines = has_lines;
	self.caret = self.anchor = text.len;
}

fn void Edit.free(&self)
{
	if (self.before.is_initialized())
	{
		foreach (&step : self.before) step.text.free(mem);
		self.before.free();
		self.text.free();
	}
	*self = {};
}

fn String Edit.str(&self) => self.before.is_initialized() ? self.text.str_view() : "";
fn sz Edit.from(&self) => self.caret < self.anchor ? self.caret : self.anchor;
fn sz Edit.to(&self) => self.caret < self.anchor ? self.anchor : self.caret;
fn String Edit.selected(&self) => self.from() == self.to() ? "" : self.str()[self.from():self.to() - self.from()];

fn bool is_inside(String text, sz at) @local => at < text.len && (text[at] & 0xC0) == 0x80;

fn bool is_space(char c) @local => c == ' ' || c == '\n' || c == '\t';

fn sz Edit.step(&self, Unit unit, bool forward)
{
	String text = self.str();
	sz at = self.caret;
	switch (unit)
	{
		case CHARACTER:
			if (forward)
			{
				if (at < text.len) at++;
				while (is_inside(text, at)) at++;
			}
			else
			{
				if (at > 0) at--;
				while (is_inside(text, at)) at--;
			}
		case WORD:
			if (forward)
			{
				while (at < text.len && !is_space(text[at])) at++;
				while (at < text.len && is_space(text[at])) at++;
			}
			else
			{
				while (at > 0 && is_space(text[at - 1])) at--;
				while (at > 0 && !is_space(text[at - 1])) at--;
			}
		case LINE:
			if (forward)
			{
				while (at < text.len && text[at] != '\n') at++;
			}
			else
			{
				while (at > 0 && text[at - 1] != '\n') at--;
			}
	}
	return at;
}

fn void Edit.place(&self, sz at, bool selects)
{
	String text = self.str();
	if (at > text.len) at = text.len;
	while (is_inside(text, at)) at--;
	self.caret = at;
	if (!selects) self.anchor = at;
	self.is_typing = false;
}

fn void Edit.move(&self, Unit unit, bool forward, bool selects)
{
	if (!selects && unit == CHARACTER && self.caret != self.anchor)
	{
		self.place(forward ? self.to() : self.from(), false);
		return;
	}
	self.place(self.step(unit, forward), selects);
}

fn void Edit.select_all(&self)
{
	self.anchor = 0;
	self.caret = self.str().len;
	self.is_typing = false;
}

fn void Edit.select_word(&self, sz at)
{
	self.place(at, false);
	String text = self.str();
	sz from = self.caret;
	sz to = self.caret;
	while (from > 0 && !is_space(text[from - 1])) from--;
	while (to < text.len && !is_space(text[to])) to++;
	self.anchor = from;
	self.caret = to;
}

fn void Edit.remember(&self)
{
	if (self.before.len() == UNDO_STEPS)
	{
		self.before[0].text.free(mem);
		self.before.remove_at(0);
	}
	self.before.push({ self.str().copy(mem), self.caret });
}

fn void Edit.remove_selected(&self)
{
	sz from = self.from();
	sz length = self.to() - from;
	if (length > 0) self.text.delete(from, length);
	self.caret = self.anchor = from;
}

fn void Edit.insert(&self, String text, bool is_typed = false) // As much as fits. A field of one line has no line breaks
{
	if (!is_typed || !self.is_typing || self.caret != self.anchor) self.remember();
	self.remove_selected();
	sz room = MOST - self.str().len;
	if (text.len > room)
	{
		while (room > 0 && is_inside(text, room)) room--;
		text = text[:room];
	}
	sz at = self.caret;
	foreach (c : text)
	{
		if (c == '\r') continue;
		if (c == '\n' && !self.has_lines) c = ' ';
		if (c < 0x20 && c != '\n' && c != '\t') continue;
		self.text.insert_char_at(at++, c);
	}
	self.caret = self.anchor = at;
	self.is_typing = is_typed && text != " ";
}

fn void Edit.delete(&self, Unit unit, bool forward)
{
	sz caret = self.caret;
	sz to = self.step(unit, forward);
	if (caret == self.anchor && to == caret) return;
	self.remember();
	if (caret == self.anchor) self.anchor = to;
	self.remove_selected();
	self.is_typing = false;
}

fn void Edit.undo(&self)
{
	Snapshot? last = self.before.pop();
	if (catch last) return;
	self.text.clear();
	self.text.append_string(last.text);
	self.caret = self.anchor = last.caret;
	last.text.free(mem);
	self.is_typing = false;
}

// DirectWrite counts units of UTF-16

fn sz units_before(String text, sz at)
{
	sz units;
	foreach (c : text[:at]) if ((c & 0xC0) != 0x80) units += c >= 0xF0 ? 2 : 1;
	return units;
}

fn sz byte_of(String text, sz units)
{
	sz at;
	while (at < text.len && units > 0)
	{
		units -= text[at] >= 0xF0 ? 2 : 1;
		at++;
		while (is_inside(text, at)) at++;
	}
	return at;
}
