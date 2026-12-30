// The messages of Everything (voidtools.com), as everything_ipc.h of its SDK has them. Knows nothing of windows.
module sextant::everything;

const uint ASK = 18;            // EVERYTHING_IPC_COPYDATA_QUERY2W, since 1.4.1
const uint FULL_PATH @private = 4;
const uint NEWEST_FIRST @private = 14;
const uint IS_FOLDER @private = 1;
const uint LONGEST @private = 32767; // Characters of a path in Windows

struct Question @private { uint window; uint kind; uint flags; uint offset; uint most; uint wanted; uint order; }
struct Heading @private { uint found; uint count; uint offset; uint has; uint order; }
struct Entry @private { uint flags; uint at; }

struct Item
{
	String path; // Temporary
	bool is_folder;
}

fn char[] question(uint window, uint kind, String text, uint most) // Temporary. The answer comes to the window, with this kind
{
	Char16[] wide = text.to_temp_utf16() ?? {};
	char[] all = mem::talloc_array(char, Question::size + (wide.len + 1) * 2);
	Question head = { window, kind, 0, 0, most, FULL_PATH, NEWEST_FIRST };
	mem::copy(all.ptr, &head, Question::size);
	mem::copy(all.ptr + Question::size, wide.ptr, wide.len * 2);
	all[^2] = all[^1] = 0;
	return all;
}

fn uint count(char[] answer) // 0 too if it is no answer to our question
{
	if (answer.len < Heading::size) return 0;
	Heading head;
	mem::copy(&head, answer.ptr, Heading::size);
	if (head.has & FULL_PATH == 0) return 0;
	return (uint)min((ulong)head.count, (ulong)(answer.len - Heading::size) / Entry::size);
}

fn Item? item(char[] answer, uint i) // It comes from another program, so no number in it is trusted
{
	if (i >= count(answer)) return NOT_FOUND~;
	Entry entry;
	mem::copy(&entry, answer.ptr + Heading::size + (usz)i * Entry::size, Entry::size);
	ulong size = answer.len;
	ulong at = entry.at;
	if (at + 4 > size) return NOT_FOUND~;
	uint length;
	mem::copy(&length, answer.ptr + at, 4);
	if (length == 0 || length > LONGEST || at + 4 + (ulong)length * 2 > size) return NOT_FOUND~;
	Char16[] wide = mem::talloc_array(Char16, length); // In the answer it can begin at an odd place
	mem::copy(wide.ptr, answer.ptr + at + 4, (sz)length * 2);
	String path = string::tfrom_utf16(wide)!;
	if (path.len == 2 && path[1] == ':') path = string::tformat(`%s\`, path); // Without it, it would be the last folder there
	return { path, entry.flags & IS_FOLDER != 0 };
}