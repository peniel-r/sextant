// What was copied. index.jsonl has a line for each clip, and a later line for the same id counts. Only a long text and an
// image have a file of their own next to it, named after the id. Knows nothing of windows.
module sextant::clips;
import sextant::files, sextant::json, sextant::match, sextant::query, std::collections::list, std::io;

const sz SHOWN = 1000;   // Bytes of a text that are kept in memory. The search looks at these
const sz MOST = 10000;   // Clips
const long DAY = 86400;

enum ClipKind { TEXT, IMAGE, FILES }
const String[3] KINDS @private = { "text", "image", "files" };

struct Clip
{
	long id;
	long at;       // Seconds since 1970
	ClipKind kind;
	String text;   // The beginning of the text, or paths with a line for each. Owned
	long bytes;    // Of all of it
	int width;     // Of an image
	int height;
	ulong hash;    // Of all of it
	long pinned;   // Its place among those that are pinned, from 1. 0: it is not
}

enum Filter { ALL, TEXT, LINKS, IMAGES, FILES }
const String[(int)Filter::len] FILTER_NAMES = { "All kinds", "Only text", "Only links", "Only images", "Only files" };

struct Clips
{
	List{Clip} all; // The oldest first
	long last;      // The highest id
	sz lines;       // In the file. More than there are clips after a while
}

fn void Clips.free(&self)
{
	foreach (&clip : self.all) files::set_text(&clip.text, "");
	self.all.free();
	*self = {};
}

fn bool Clip.has_file(&self) => self.kind == IMAGE || self.bytes > self.text.len;

fn String Clip.file(&self) => string::tformat("%d.%s", self.id, self.kind == IMAGE ? "png" : "txt"); // Temporary

fn sz Clips.find(&self, long id) // -1: not there
{
	for (sz i = self.all.len(); i > 0; i--) if (self.all[i - 1].id == id) return i - 1;
	return -1;
}

fn Clip* Clips.same_as(&self, Clip* clip) // The same was copied before
{
	foreach (&one : self.all) if (one.hash == clip.hash && one.bytes == clip.bytes && one.kind == clip.kind && one.id != clip.id) return one;
	return null;
}

fn void Clips.add(&self, Clip clip) // Takes its text over
{
	if (!self.all.is_initialized()) self.all.init(mem);
	if (clip.id > self.last) self.last = clip.id;
	self.all.push(clip);
}

fn void Clips.remove(&self, long id)
{
	sz at = self.find(id);
	if (at < 0) return;
	files::set_text(&self.all[at].text, "");
	self.all.remove_at(at);
}

fn Clip* Clips.too_old(&self, long now, long days, long most_bytes) // The next one that has to go, or null
{
	Clip* oldest;
	long bytes;
	sz count;
	foreach (&clip : self.all)
	{
		if (clip.pinned) continue; // Stays, and takes no room from the others
		if (!oldest) oldest = clip;
		bytes += clip.bytes;
		count++;
	}
	return oldest && (now - oldest.at > days * DAY || count > MOST || bytes > most_bytes) ? oldest : null;
}

fn void Clips.pin(&self, Clip* clip, bool is_on) // After those that are pinned already
{
	clip.pinned = 0;
	if (!is_on) return;
	long last;
	foreach (&one : self.all) if (one.pinned > last) last = one.pinned;
	clip.pinned = last + 1;
}

fn String beginning(String text) // As much as is kept in memory, without half a character
{
	if (text.len <= SHOWN) return text;
	sz end = SHOWN;
	while (end > 0 && (text[end] & 0xC0) == 0x80) end--;
	return text[:end];
}

fn ulong hash(char[] bytes, ulong before = 14695981039346656037)
{
	foreach (c : bytes) before = (before ^ c) * 1099511628211;
	return before;
}

fn String Clip.title(&self) // Temporary, or a part of it
{
	switch (self.kind)
	{
		case IMAGE: return string::tformat("Image, %d × %d", self.width, self.height);
		case FILES:
			sz count = 1;
			foreach (c : self.text) if (c == '\n') count++;
			String first = self.text;
			foreach (i, c : self.text)
			{
				if (c != '\n') continue;
				first = self.text[:i];
				break;
			}
			String name = query::name_of(first);
			if (count == 1 && !self.has_file()) return name;
			return self.has_file() ? string::tformat("%s and many more", name) : string::tformat("%s and %d more", name, count - 1);
		case TEXT:
			String rest = self.text.trim();
			foreach (i, c : rest) if (c == '\n' || c == '\r') return rest[:i];
			return rest;
	}
}

fn bool Clip.is_video(&self) // A single file that a player opens
{
	if (self.kind != FILES || self.has_file() || self.text.contains("\n")) return false;
	bool is_one;
	@pool()
	{
		String path = self.text.to_lower_tcopy();
		foreach (end : (String[]) { ".mp4", ".mkv", ".mov", ".webm", ".avi", ".wmv", ".m4v", ".mpg", ".mpeg" }) if (path.ends_with(end)) is_one = true;
	};
	return is_one;
}

fn bool Clip.is_link(&self) // Nothing but the address of a page
{
	if (self.kind != TEXT || self.has_file()) return false;
	String text = self.text.trim();
	bool is_web = text.starts_with("https://") || text.starts_with("http://");
	foreach (c : text) if (c <= ' ') return false;
	return is_web && !text.ends_with("://");
}

fn bool Clip.is_in(&self, Filter filter)
{
	switch (filter)
	{
		case ALL: return true;
		case TEXT: return self.kind == TEXT && !self.is_link();
		case LINKS: return self.is_link();
		case IMAGES: return self.kind == IMAGE;
		case FILES: return self.kind == FILES;
	}
}

fn bool Clip.fits(&self, Name* typed)
{
	if (self.kind != IMAGE) return match::contains(self.text, typed);
	bool fits;
	@pool() { fits = match::contains(self.title(), typed); };
	return fits;
}

// ---- The file

fn String Clip.line(&self) // Temporary
{
	DString out;
	out.tinit();
	out.appendf(`{"id":%d,"at":%d,"kind":"%s","bytes":%d,"hash":"%x"`, self.id, self.at, KINDS[self.kind.ordinal], self.bytes, self.hash);
	if (self.kind == IMAGE) out.appendf(`,"width":%d,"height":%d`, self.width, self.height);
	if (self.pinned) out.appendf(`,"pinned":%d`, self.pinned);
	if (self.text.len > 0)
	{
		out.append_string(`,"text":`);
		json::write_string(&out, self.text);
	}
	out.append_string("}\n");
	return out.str_view();
}

fn String gone_line(long id) => string::tformat("{\"id\":%d,\"kind\":\"gone\"}\n", id); // Temporary

fn String Clips.write(&self) // Temporary
{
	DString out;
	out.tinit();
	foreach (&clip : self.all) @pool() { out.append_string(clip.line()); };
	return out.str_view();
}

fn void Clips.read(&self, String text) // A damaged line is left out
{
	if (!self.all.is_initialized()) self.all.init(mem);
	sz from;
	for (sz i = 0; i <= text.len; i++)
	{
		if (i < text.len && text[i] != '\n') continue;
		if (i > from) @pool()
		{
			self.lines++;
			(void)self.read_line(text[from:i - from]);
		};
		from = i + 1;
	}
}

fn void? Clips.read_line(&self, String line)
{
	json::Reader reader = { .text = line };
	reader.expect('{')!;
	Clip clip;
	String text;
	int kind = -1;
	bool is_gone;
	bool first = true;
	while (true)
	{
		json::Member? member = reader.next(first);
		if (catch err = member)
		{
			if (err != NOT_FOUND) return err~;
			break;
		}
		first = false;
		switch (member.key)
		{
			case "id": clip.id = member.value.to_long()!;
			case "at": clip.at = member.value.to_long()!;
			case "bytes": clip.bytes = member.value.to_long()!;
			case "width": clip.width = member.value.to_int()!;
			case "height": clip.height = member.value.to_int()!;
			case "pinned": clip.pinned = member.value.to_long()!;
			case "hash": clip.hash = json::read_string(tmem, member.value)!.to_ulong(16)!;
			case "text": text = json::read_string(tmem, member.value)!;
			case "kind":
				String name = json::read_string(tmem, member.value)!;
				is_gone = name == "gone";
				foreach (int i, one : KINDS) if (one == name) kind = i;
		}
	}
	if (clip.id <= 0) return json::DAMAGED~;
	if (is_gone)
	{
		self.remove(clip.id);
		if (clip.id > self.last) self.last = clip.id; // Never used again: its file may still be there
		return;
	}
	bool is_sound = kind >= 0 && clip.bytes >= text.len && clip.at >= 0 && clip.pinned >= 0;
	if (!is_sound) return json::DAMAGED~;
	clip.kind = (ClipKind)kind;
	files::set_text(&clip.text, text);
	sz at = self.find(clip.id);
	if (at >= 0 && self.all[at].at == clip.at) // It was only pinned or unpinned, so it is as old as before
	{
		files::set_text(&self.all[at].text, "");
		self.all[at] = clip;
		return;
	}
	self.remove(clip.id);
	self.add(clip);
}