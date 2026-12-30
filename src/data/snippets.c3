// Texts that are pasted again and again: snippets.jsonl. Knows nothing of windows.
module sextant::snippets;
import sextant::files, sextant::json, sextant::match, std::collections::list;

struct Snippet
{
	String name;    // Owned, as are the others
	String keyword; // Without spaces, or empty
	String text;
	Name name_key;
	Name keyword_key;
}

struct Snippets
{
	List{Snippet} all;
}

fn void Snippet.set(&self, String name, String keyword, String text)
{
	files::set_text(&self.text, text);
	files::set_text(&self.keyword, is_keyword(keyword.trim()) ? keyword.trim() : "");
	files::set_text(&self.name, name.trim());
	if (self.name.len == 0) files::set_text(&self.name, first_words(self.text)); // Without a name nobody would find it
	self.name_key = match::prepare(self.name);
	self.keyword_key = match::prepare(self.keyword);
}

fn String first_words(String text) @private
{
	text = text.trim();
	sz end;
	while (end < text.len && text[end] != '\n' && end < 40) end++;
	while (end > 0 && end < text.len && (text[end] & 0xC0) == 0x80) end--;
	return text[:end].trim();
}

fn bool is_keyword(String text)
{
	if (text.len > 32) return false;
	foreach (c : text) if (c <= ' ') return false;
	return true;
}

fn void Snippet.free(&self)
{
	foreach (text : (String*[]) { &self.name, &self.keyword, &self.text }) files::set_text(text, "");
}

fn void Snippets.free(&self)
{
	foreach (&one : self.all) one.free();
	self.all.free();
	*self = {};
}

fn sz Snippets.add(&self) // An empty one. Returns its place
{
	if (!self.all.is_initialized()) self.all.init(mem);
	self.all.push({});
	return self.all.len() - 1;
}

fn void Snippets.remove(&self, sz at)
{
	if (at < 0 || at >= self.all.len()) return;
	self.all[at].free();
	self.all.remove_at(at);
}

fn sz Snippets.with_keyword(&self, String keyword) // -1: none
{
	if (keyword.len > 0) foreach (i, &one : self.all) if (one.keyword == keyword) return i;
	return -1;
}

fn int Snippet.score(&self, Name* typed) // 0: does not fit
{
	int by_name = match::score(&self.name_key, typed);
	int by_keyword = self.keyword.len > 0 ? match::score(&self.keyword_key, typed) : 0;
	return by_name > by_keyword ? by_name : by_keyword;
}

fn void Snippets.read(&self, String text) => @pool() // A damaged line is left out
{
	foreach (line : text.tsplit("\n")) (void)self.read_line(line);
}

fn void? Snippets.read_line(&self, String line)
{
	json::Reader reader = { .text = line };
	reader.expect('{')!;
	String name;
	String keyword;
	String text;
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
			case "name": name = json::read_string(tmem, member.value)!;
			case "keyword": keyword = json::read_string(tmem, member.value)!;
			case "text": text = json::read_string(tmem, member.value)!;
		}
	}
	if (text.len == 0) return json::DAMAGED~;
	self.all.get_ref(self.add()).set(name, keyword, text);
}

fn String Snippets.write(&self) // Temporary
{
	DString out;
	out.tinit();
	foreach (&one : self.all)
	{
		out.append_string(`{"name":`);
		json::write_string(&out, one.name);
		out.append_string(`,"keyword":`);
		json::write_string(&out, one.keyword);
		out.append_string(`,"text":`);
		json::write_string(&out, one.text);
		out.append_string("}\n");
	}
	return out.str_view();
}