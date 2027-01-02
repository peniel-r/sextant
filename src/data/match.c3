// How well a name fits what was typed. Knows nothing of windows.
module sextant::match;

const int MOST = 64; // Characters of a name that count

struct Name // Prepared once, compared often
{
	char[MOST] letters; // Small, without accents
	char length;
	ulong starts;       // A bit for each letter that begins a word
}

fn char plain(uint c) @private // One small letter without its accent
{
	const String LATIN = "aaaaaaaceeeeiiiidnooooo*ouuuuypsaaaaaaaceeeeiiiidnooooo*ouuuuypy"; // From U+00C0 on
	if (c >= 'A' && c <= 'Z') return (char)c + 32;
	if (c < 0x80) return (char)c;
	if (c >= 0xC0 && c < 0x100) return LATIN[(sz)c - 0xC0];
	return (char)(0x80 | ((c ^ (c >> 7)) & 0x7F)); // Other scripts are compared as they are, nearly always rightly
}

fn bool is_gap(uint c) @private => c == ' ' || c == '-' || c == '_' || c == '.' || c == '(' || c == ')' || c == '+' || c == '&' || c == '\\' || c == '/';

fn Name prepare(String text)
{
	Name name;
	uint before = ' ';
	sz i;
	while (i < text.len && name.length < MOST)
	{
		uint c = next(text, &i);
		bool is_large = c >= 'A' && c <= 'Z';
		bool was_large = before >= 'A' && before <= 'Z';
		bool is_digit = c >= '0' && c <= '9';
		bool was_digit = before >= '0' && before <= '9';
		if (!is_gap(c) && (is_gap(before) || (is_large && !was_large) || (is_digit && !was_digit))) name.starts |= 1UL << name.length;
		name.letters[name.length++] = plain(c);
		before = c;
	}
	return name;
}

// Whether every word of what was typed is somewhere in the text. For what is too long to be a name
fn bool contains(String text, Name* typed)
{
	int from;
	for (int at = 0; at <= typed.length; at++)
	{
		if (at < typed.length && typed.letters[at] != ' ') continue;
		if (at > from && !contains_word(text, typed.letters[from:at - from])) return false;
		from = at + 1;
	}
	return true;
}

fn bool contains_word(String text, char[] word) @private
{
	sz start;
	while (start < text.len)
	{
		sz at = start;
		if (plain(next(text, &start)) != word[0]) continue;
		sz found;
		while (at < text.len && found < word.len && plain(next(text, &at)) == word[found]) found++;
		if (found == word.len) return true;
	}
	return false;
}

fn uint next(String text, sz* at) @private // The character there. Any bytes will do
{
	uint c = text[(*at)++];
	int more = c >= 0xF0 ? 3 : c >= 0xE0 ? 2 : c >= 0xC0 ? 1 : 0;
	if (more > 0) c &= 0x3F >> more;
	for (; more > 0 && *at < text.len; more--) c = c << 6 | (text[(*at)++] & 0x3F);
	return c;
}

fn bool Name.begins(&self, int at) => (self.starts >> at & 1) != 0;

fn int score_word(Name* name, char[] word) @private // 0: does not fit
{
	int length = name.length;
	// In one piece: at the beginning, at that of a word, or anywhere
	int best;
	for (int at = 0; at + (int)word.len <= length; at++)
	{
		if (name.letters[at] != word[0] || name.letters[at:word.len] != word) continue;
		int score = at == 0 ? 1000 : name.begins(at) ? 800 - at : 400 - at;
		if (at == 0 && word.len == length) score += 200;
		if (score > best) best = score;
	}
	if (best >= 400) return best;
	// The first letters of words, such as vsc for Visual Studio Code
	sz found;
	for (int at = 0; at < length && found < word.len; at++) if (name.begins(at) && name.letters[at] == word[found]) found++;
	if (found == word.len && word.len > 1) return 600;
	if (best > 0) return best;
	// Somewhere in this order. It begins at the beginning of a word, or nearly everything would fit
	for (int start = 0; start < length; start++)
	{
		if (!name.begins(start) || name.letters[start] != word[0]) continue;
		found = 1;
		int last = start;
		for (int at = start + 1; at < length && found < word.len; at++)
		{
			if (name.letters[at] != word[found]) continue;
			found++;
			last = at;
		}
		if (found < word.len) continue;
		int score = 200 - 4 * (last - start + 1 - (int)word.len) - start;
		if (score > best) best = score;
	}
	return best > 0 ? best : 0;
}

// Whether every word of what was typed is the beginning of one of these, with at least three letters
fn bool begins_words(Name* words, Name* typed)
{
	const int LEAST = 3;
	int from;
	bool has_one;
	for (int at = 0; at <= typed.length; at++)
	{
		if (at < typed.length && typed.letters[at] != ' ') continue;
		if (at > from)
		{
			char[] word = typed.letters[from:at - from];
			bool is_there;
			for (int i = 0; i + (int)word.len <= words.length; i++) if (words.begins(i) && words.letters[i:word.len] == word) is_there = true;
			if (word.len < LEAST || !is_there) return false;
			has_one = true;
		}
		from = at + 1;
	}
	return has_one;
}

// Every word of what was typed has to fit. More is better, 0 does not fit
fn int score(Name* name, Name* typed)
{
	int total;
	int words;
	int from;
	for (int at = 0; at <= typed.length; at++)
	{
		if (at < typed.length && typed.letters[at] != ' ') continue;
		if (at > from)
		{
			int one = score_word(name, typed.letters[from:at - from]);
			if (one == 0) return 0;
			total += one;
			words++;
		}
		from = at + 1;
	}
	if (words == 0) return 0;
	int result = total / words - name.length; // Of two that fit alike, the shorter one
	return result > 1 ? result : 1;
}
