// Placeholders in snippets: {date}, {time}, {day}, {clipboard}, {cursor} and {ask:Name}. What is none of them stays as it was
// written, so that code with braces is pasted unchanged. Knows nothing of windows.
module sextant::placeholders;

enum Hole { DATE, TIME, DAY, CLIPBOARD, CURSOR, ASK }
const String[(int)Hole::len] NAMES = { "date", "time", "day", "clipboard", "cursor", "ask" };

const sz MOST_ASKED = 8;       // Different values in one snippet
const sz LONGEST @private = 200; // Bytes of one of them
const int MOST_DAYS @private = 36500;

struct Piece // Parts of the text that it was read from
{
	bool is_hole;  // Or text that stays
	Hole hole;
	String text;   // As it was written
	String detail; // The format of a date, or the name of a value
	String preset; // What is suggested for a value
	int days;      // From today
}

struct Ask { String name; String preset; }

struct Filled
{
	String text; // Temporary
	sz after;    // So often the caret has to go left
}

alias Tell = fn String(Hole hole, int days, String format); // The date or the time. Temporary. Empty if the format makes no sense

fn Piece? next(String* rest) // NOT_FOUND at the end
{
	String text = *rest;
	if (text.len == 0) return NOT_FOUND~;
	Piece? hole = read_hole(text);
	if (try hole)
	{
		*rest = text[hole.text.len..];
		return hole;
	}
	sz end = 1;
	while (end < text.len && !@ok(read_hole(text[end..]))) end++;
	*rest = text[end..];
	return { .text = text[:end] };
}

fn Piece? read_hole(String text) @private // That it begins with
{
	if (text.len == 0 || text[0] != '{') return NOT_FOUND~;
	sz end = 1;
	while (true)
	{
		if (end >= text.len || end >= LONGEST || text[end] == '\n' || text[end] == '{') return NOT_FOUND~;
		if (text[end] == '}') break;
		end++;
	}
	String inside = text[1:end - 1];
	sz length;
	while (length < inside.len && inside[length] >= 'a' && inside[length] <= 'z') length++;
	Piece piece = { .is_hole = true, .text = text[:end + 1] };
	bool is_known;
	foreach (int i, name : NAMES)
	{
		if (name != inside[:length]) continue;
		piece.hole = (Hole)i;
		is_known = true;
	}
	if (!is_known) return NOT_FOUND~;
	String rest = inside[length..];
	bool has_days = rest.len > 1 && (rest[0] == '+' || rest[0] == '-') && (piece.hole == DATE || piece.hole == DAY);
	if (has_days)
	{
		sz digits = 1;
		while (digits < rest.len && rest[digits] >= '0' && rest[digits] <= '9')
		{
			piece.days = piece.days * 10 + (int)(rest[digits] - '0');
			if (piece.days > MOST_DAYS) return NOT_FOUND~;
			digits++;
		}
		if (digits == 1) return NOT_FOUND~;
		if (rest[0] == '-') piece.days = -piece.days;
		rest = rest[digits..];
	}
	if (rest.len == 0)
	{
		if (piece.hole == ASK) piece.detail = "Value";
		return piece;
	}
	if (rest[0] != ':' || rest.len == 1 || piece.hole == CLIPBOARD || piece.hole == CURSOR || piece.hole == DAY) return NOT_FOUND~;
	piece.detail = rest[1..];
	if (piece.hole != ASK) return piece;
	foreach (i, c : piece.detail)
	{
		if (c != '=') continue;
		piece.preset = piece.detail[i + 1..];
		piece.detail = piece.detail[:i];
		break;
	}
	piece.detail = piece.detail.trim();
	return piece.detail.len > 0 ? piece : NOT_FOUND~;
}

fn Ask[] asked(String text) // Temporary. What has to be asked, each name once. The first suggestion counts
{
	Ask[] all = mem::talloc_array(Ask, MOST_ASKED);
	sz count;
	while (try piece = next(&text))
	{
		if (!piece.is_hole || piece.hole != ASK) continue;
		sz at = place_of(all[:count], piece.detail);
		if (at >= 0)
		{
			if (all[at].preset.len == 0) all[at].preset = piece.preset;
			continue;
		}
		if (count < MOST_ASKED) all[count++] = { piece.detail, piece.preset };
	}
	return all[:count];
}

fn sz place_of(Ask[] all, String name) @private // -1: it is not among them
{
	foreach (i, one : all) if (one.name == name) return i;
	return -1;
}

fn bool has(String text, Hole hole)
{
	while (try piece = next(&text)) if (piece.is_hole && piece.hole == hole) return true;
	return false;
}

// What is put in is not looked at again, so nobody can sneak in a placeholder through the clipboard
fn Filled fill(String text, Ask[] asks, String[] answers, String clipboard, Tell tell)
{
	DString out;
	out.tinit();
	sz caret = -1;
	while (try piece = next(&text))
	{
		if (!piece.is_hole)
		{
			out.append_string(piece.text);
			continue;
		}
		switch (piece.hole)
		{
			case CLIPBOARD: out.append_string(clipboard);
			case CURSOR: if (caret < 0) caret = out.len();
			case ASK:
				sz at = place_of(asks, piece.detail);
				out.append_string(at >= 0 ? answers[at] : piece.text);
			default:
				String told = tell(piece.hole, piece.days, piece.detail);
				out.append_string(told.len > 0 ? told : piece.text);
		}
	}
	String all = out.str_view();
	return { all, caret < 0 ? 0 : steps(all[caret..]) };
}

fn sz steps(String text) @private // Of an arrow key. An accent of its own and the end of a line of Windows are no step more
{
	sz count;
	foreach (i, c : text)
	{
		if ((c & 0xC0) == 0x80 || (c == '\r' && i + 1 < text.len && text[i + 1] == '\n')) continue;
		bool is_accent = i + 1 < text.len && (c == 0xCC || (c == 0xCD && text[i + 1] < 0xB0));
		if (!is_accent) count++;
	}
	return count;
}