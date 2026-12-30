// The last letters that were typed anywhere, to find the keyword of a snippet in them. They are never written anywhere.
module sextant::keys;

const sz MOST_TYPED = 64; // Bytes

struct Typing
{
	char[MOST_TYPED] letters;
	sz length;
}

fn void Typing.clear(&self) => *self = {};

fn void Typing.add(&self, String letter)
{
	if (letter.len > MOST_TYPED) return;
	sz over = self.length + letter.len - MOST_TYPED;
	if (over > 0)
	{
		for (sz i = over; i < self.length; i++) self.letters[i - over] = self.letters[i];
		self.length -= over;
	}
	foreach (c : letter) self.letters[self.length++] = c;
}

fn void Typing.add_unit(&self, Char16 unit) // Of UTF-16. Without any memory: the thread that listens to the keyboard has none
{
	char[3] bytes;
	switch
	{
		case unit < 0x80:
			self.add((String)&&(char[1]) { (char)unit });
		case unit < 0x800:
			bytes = { (char)(0xC0 | unit >> 6), (char)(0x80 | (unit & 0x3F)), 0 };
			self.add((String)bytes[:2]);
		case unit >= 0xD800 && unit < 0xE000: self.clear(); // Half of an emoji. No keyword has one
		default:
			bytes = { (char)(0xE0 | unit >> 12), (char)(0x80 | (unit >> 6 & 0x3F)), (char)(0x80 | (unit & 0x3F)) };
			self.add((String)bytes[..]);
	}
}

fn void Typing.remove_last(&self)
{
	while (self.length > 0)
	{
		self.length--;
		if ((self.letters[self.length] & 0xC0) != 0x80) return;
	}
}

fn bool Typing.ends_with(&self, String keyword) // As a word of its own: not mail in email
{
	if (keyword.len == 0 || keyword.len > self.length) return false;
	sz from = self.length - keyword.len;
	if ((String)self.letters[from:keyword.len] != keyword) return false;
	return from == 0 || !is_part_of_word(keyword[0]) || !is_part_of_word(self.letters[from - 1]);
}

fn bool is_part_of_word(char c) @private => c >= 0x80 || (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');