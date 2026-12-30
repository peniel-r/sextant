// What was typed: which kinds of results are wanted, and how to ask Windows Search or Everything for files. Also how a path is shown.
// Knows nothing of windows.
module sextant::query;

const int MOST = 40;       // Files from one search
const int MOST_ASKED = 200; // More, as many of them may lie in folders that nobody looks into
const int MOST_WORDS @private = 6;
const sz LONGEST @private = 64; // Bytes of a word. The beginning is enough

enum Scope { ALL, FILES }

struct Query
{
	Scope scope;
	String text; // A part of what was typed
}

fn Query read(String typed, String files_alias) => @pool() // "f notes" wants only files
{
	while (typed.len > 0 && typed[0] == ' ') typed = typed[1..];
	sz length = files_alias.len;
	bool is_files = length > 0 && typed.len > length && typed[length] == ' ' && typed[:length].to_lower_tcopy() == files_alias.to_lower_tcopy();
	return is_files ? { FILES, typed[length..].trim() } : { ALL, typed.trim() };
}

fn bool is_letter(char c) @private => c >= 0x80 || (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');

// A part of the text, and the text gets shorter. Everything but letters and digits only separates words, so nothing typed
// can change the meaning of a question
fn String next_word(String* text) @private // Empty: there is none
{
	while (text.len > 0 && !is_letter((*text)[0])) *text = (*text)[1..];
	sz length;
	while (length < text.len && is_letter((*text)[length])) length++;
	String word = (*text)[:length];
	*text = (*text)[length..];
	if (word.len <= LONGEST) return word;
	sz end = LONGEST;
	while (end > 0 && (word[end] & 0xC0) == 0x80) end--;
	return word[:end];
}

fn String[] words(String text) @private // Temporary. None if there is too little to ask for: a single letter takes Windows ten times as long as a word
{
	String[] all = mem::talloc_array(String, MOST_WORDS);
	sz count;
	bool has_long;
	while (count < MOST_WORDS)
	{
		String word = next_word(&text);
		if (word.len == 0) break;
		bool is_digit = word[0] >= '0' && word[0] <= '9';
		if (word.len == 1 && !is_digit) continue;
		if (word.len > 1) has_long = true;
		all[count++] = word;
	}
	return has_long ? all[:count] : {};
}

fn String sql(String text) // For Windows Search. Temporary. Empty if there is too little to ask for
{
	String[] all = words(text);
	if (all.len == 0) return "";
	DString out;
	out.tinit();
	out.appendf("SELECT TOP %d System.ItemUrl, System.ItemType FROM SystemIndex WHERE SCOPE='file:' AND System.ItemType <> '.lnk'", MOST_ASKED);
	foreach (word : all) out.appendf(` AND CONTAINS(System.FileName,'"%s*"')`, word);
	out.append_string(" ORDER BY System.DateModified DESC");
	return out.str_view();
}

// For Everything, which knows whole drives. The newest files there are those that programs write all day, so they are only
// asked for on their own. Temporary. Empty if there is too little to ask for
fn String everything(String text, bool is_buried)
{
	String[] all = words(text);
	if (all.len == 0) return "";
	DString out;
	out.tinit();
	foreach (word : all) out.appendf(`"%s" `, word);
	out.append_string(`!ext:lnk !"\$recycle.bin\" `);
	out.append_string(is_buried ? "<" : "!<");
	foreach (i, name : BURIED) out.appendf(`%s"\%s\"`, i > 0 ? "|" : "", name);
	foreach (name : BURIED_ON_DRIVE) out.appendf(`|":\%s\"`, name);
	out.append_string(">");
	return out.str_view();
}
fn String path_of_url(String url) // Temporary. Windows writes file:C:/a b.txt, without any encoding. Empty if it is no file
{
	if (!url.starts_with("file:")) return "";
	String path = url[5..].tcopy();
	foreach (&c : path) if (*c == '/') *c = '\\';
	return path;
}

const String[*] BURIED @private = { "node_modules", "vendor", "build", "dist", "target", "obj", "cmakefiles", "__pycache__", "site-packages", "venv", ".venv", ".git", ".cache", "appdata" };
const String[*] BURIED_ON_DRIVE @private = { "windows", "windows.old", "programdata", "program files", "program files (x86)" }; // Only at its top

fn bool is_buried(String path) => @pool() // In a folder that programs fill, not people. Such files come last
{
	String[] parts = path.to_lower_tcopy().tsplit("\\");
	foreach (part : parts[:parts.len - 1]) foreach (name : BURIED) if (part == name) return true;
	if (parts.len < 3 || !parts[0].ends_with(":")) return false;
	foreach (name : BURIED_ON_DRIVE) if (parts[1] == name) return true;
	return false;
}
fn String name_of(String path) // A part of the path
{
	for (sz i = path.len; i > 0; i--) if (path[i - 1] == '\\') return i < path.len ? path[i..] : path;
	return path;
}

fn String folder_of(String path, sz most) // Temporary. If it is long, only its end: that tells more
{
	String name = name_of(path);
	if (name.len >= path.len) return "";
	String folder = path[:path.len - name.len];
	if (folder.len > 3) folder = folder[:folder.len - 1]; // C:\ stays as it is
	if (folder.len <= most) return folder;
	for (sz i = folder.len - most; i < folder.len; i++) if (folder[i] == '\\') return string::tformat("…%s", folder[i..]);
	return string::tformat(`…\%s`, name_of(folder));
}