// As much JSON as our files need. Unlike the one of the library it keeps what it does not know as it was
// written, and never believes that a line is whole.
module sextant::json;

excuse { DAMAGED }

const int DEEPEST = 32;

struct Reader
{
	String text;
	sz at;
}

struct Member
{
	String key;   // Without quotes, as it was written
	String value; // As it was written, with quotes if it is a string
}

fn char Reader.peek(&self) => self.at < self.text.len ? self.text[self.at] : '\0';

fn void Reader.skip_space(&self)
{
	while (self.at < self.text.len && self.text[self.at] <= ' ' && self.text[self.at] != 0) self.at++;
}

fn void? Reader.expect(&self, char c)
{
	self.skip_space();
	if (self.peek() != c) return DAMAGED~;
	self.at++;
}

fn void? Reader.skip_string(&self)
{
	self.expect('"')!;
	while (self.at < self.text.len)
	{
		char c = self.text[self.at++];
		if (c == '"') return;
		if (c < 0x20) return DAMAGED~;
		if (c == '\\') self.at++;
	}
	return DAMAGED~;
}

fn void? Reader.skip_value(&self, int depth = 0)
{
	if (depth > DEEPEST) return DAMAGED~;
	self.skip_space();
	char c = self.peek();
	switch (c)
	{
		case '"': return self.skip_string();
		case '{':
		case '[':
			char end = c == '{' ? '}' : ']';
			self.at++;
			self.skip_space();
			if (self.peek() == end)
			{
				self.at++;
				return;
			}
			while (true)
			{
				if (c == '{')
				{
					self.skip_space();
					self.skip_string()!;
					self.expect(':')!;
				}
				self.skip_value(depth + 1)!;
				self.skip_space();
				if (self.peek() == end) break;
				self.expect(',')!;
			}
			self.at++;
		default:
			sz start = self.at;
			while (true)
			{
				c = self.peek();
				bool part = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || c == '-' || c == '+' || c == '.' || c == 'E';
				if (!part) break;
				self.at++;
			}
			String word = self.text[start:self.at - start];
			if (word == "true" || word == "false" || word == "null") return;
			if (word.len == 0 || (word[0] != '-' && (word[0] < '0' || word[0] > '9'))) return DAMAGED~;
			if (@catch(word.to_double())) return DAMAGED~;
	}
}

// The next member of an object, after its `{` was read. NOT_FOUND after the last one, and then nothing may follow
fn Member? Reader.next(&self, bool first)
{
	self.skip_space();
	if (self.peek() == '}')
	{
		self.at++;
		return NOT_FOUND~;
	}
	if (!first) self.expect(',')!;
	self.skip_space();
	sz start = self.at;
	self.skip_string()!;
	String key = self.text[start + 1:self.at - start - 2];
	self.expect(':')!;
	self.skip_space();
	start = self.at;
	self.skip_value()!;
	return { key, self.text[start:self.at - start] };
}

fn bool Reader.is_at_end(&self)
{
	self.skip_space();
	return self.at == self.text.len;
}

fn uint? hex4(String text, sz at) @local
{
	if (at + 4 > text.len) return DAMAGED~;
	uint value;
	foreach (c : text[at:4])
	{
		uint digit;
		switch (c)
		{
			case '0'..'9': digit = c - '0';
			case 'a'..'f': digit = c - 'a' + 10;
			case 'A'..'F': digit = c - 'A' + 10;
			default: return DAMAGED~;
		}
		value = value * 16 + digit;
	}
	return value;
}

fn String? read_string(Allocator allocator, String raw)
{
	if (raw.len < 2 || raw[0] != '"') return DAMAGED~;
	String text = raw[1:raw.len - 2];
	DString out = dstring::new_with_capacity(allocator, text.len + 1);
	defer catch out.free();
	for (sz i = 0; i < text.len; i++)
	{
		if (text[i] != '\\')
		{
			out.append_char(text[i]);
			continue;
		}
		if (++i >= text.len) return DAMAGED~;
		switch (text[i])
		{
			case '"':
			case '\\':
			case '/': out.append_char(text[i]);
			case 'n': out.append_char('\n');
			case 't': out.append_char('\t');
			case 'r': out.append_char('\r');
			case 'b': out.append_char('\b');
			case 'f': out.append_char('\f');
			case 'u':
				uint c = hex4(text, i + 1)!;
				i += 4;
				if (c >= 0xD800 && c < 0xDC00) // The first half of a character
				{
					if (i + 2 >= text.len || text[i + 1] != '\\' || text[i + 2] != 'u') return DAMAGED~;
					uint low = hex4(text, i + 3)!;
					if (low < 0xDC00 || low > 0xDFFF) return DAMAGED~;
					c = 0x10000 + ((c - 0xD800) << 10) + (low - 0xDC00);
					i += 6;
				}
				else if (c == 0 || (c >= 0xDC00 && c < 0xE000))
				{
					return DAMAGED~;
				}
				out.append_char32((Char32)c);
			default: return DAMAGED~;
		}
	}
	String result = out.copy_str(allocator);
	out.free();
	return result;
}

fn void write_string(DString* out, String text)
{
	out.append_char('"');
	foreach (c : text)
	{
		switch (c)
		{
			case '"': out.append_string(`\"`);
			case '\\': out.append_string(`\\`);
			case '\n': out.append_string(`\n`);
			case '\r': out.append_string(`\r`);
			case '\t': out.append_string(`\t`);
			default:
				if (c < 0x20)
				{
					out.appendf(`\u%04x`, c);
				}
				else
				{
					out.append_char(c);
				}
		}
	}
	out.append_char('"');
}

fn bool is_utf8(String text)
{
	sz i;
	while (i < text.len)
	{
		char c = text[i++];
		if (c < 0x80) continue;
		int more = c >= 0xC2 && c < 0xE0 ? 1 : c >= 0xE0 && c < 0xF0 ? 2 : c >= 0xF0 && c < 0xF5 ? 3 : 0;
		if (more == 0 || i + more > text.len) return false;
		char second = text[i];
		if ((c == 0xE0 && second < 0xA0) || (c == 0xED && second > 0x9F)) return false;
		if ((c == 0xF0 && second < 0x90) || (c == 0xF4 && second > 0x8F)) return false;
		for (int k = 0; k < more; k++) if ((text[i++] & 0xC0) != 0x80) return false;
	}
	return true;
}
