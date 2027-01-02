// What was typed: which kinds of results are wanted, and how to ask Windows Search or Everything for files. Also how a path is shown.
// Knows nothing of windows.
module sextant::query;

const int MOST = 40;       // Files from one search
const int MOST_ASKED = 200; // More, as many of them may lie in folders that nobody looks into
const int MOST_WORDS @private = 6;
const sz LONGEST @private = 64; // Bytes of a word. The beginning is enough

enum Scope { ALL, FILES, WEB }

enum SearchEngine { DUCKDUCKGO, GOOGLE, BRAVE, BING, KAGI, STARTPAGE, WIKIPEDIA, GITHUB, YOUTUBE, OFF }

const String[*] ENGINE_IDS = { "duckduckgo", "google", "brave", "bing", "kagi", "startpage", "wikipedia", "github", "youtube", "off" };
const String[*] ENGINE_NAMES = { "DuckDuckGo", "Google", "Brave Search", "Bing", "Kagi", "Startpage", "Wikipedia", "GitHub", "YouTube", "Off" };
const String[*] ENGINE_URLS @private = {
	"https://duckduckgo.com/?q=",
	"https://www.google.com/search?q=",
	"https://search.brave.com/search?q=",
	"https://www.bing.com/search?q=",
	"https://kagi.com/search?q=",
	"https://www.startpage.com/sp/search?query=",
	"https://en.wikipedia.org/w/index.php?search=",
	"https://github.com/search?q=",
	"https://www.youtube.com/results?search_query=",
	"",
};

fn int engine_named(String id) // -1: there is none
{
	foreach (i, one : ENGINE_IDS) if (one == id) return (int)i;
	return -1;
}

const sz MOST_URL @private = 2000; // Windows refuses very long ones

fn bool is_unreserved(char c) @private => (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~';

fn String web_url(SearchEngine engine, String text) // Temporary. Empty if there is nothing to ask for, or web search is off
{
	text = text.trim();
	String start = ENGINE_URLS[engine.ordinal];
	if (start.len == 0 || text.len == 0) return "";
	const char[*] HEX = "0123456789ABCDEF";
	DString out;
	out.tinit();
	out.append_string(start);
	sz i;
	while (i < text.len)
	{
		char first = text[i];
		if (is_unreserved(first))
		{
			if (out.len() + 1 > MOST_URL) break;
			out.append_char(first);
			i++;
			continue;
		}
		sz step = (first & 0x80) == 0 ? 1 : (first & 0xE0) == 0xC0 ? 2 : (first & 0xF0) == 0xE0 ? 3 : (first & 0xF8) == 0xF0 ? 4 : 1;
		if (i + step > text.len) step = 1;
		for (sz k = 1; k < step; k++) if ((text[i + k] & 0xC0) != 0x80) { step = k; break; }
		if (out.len() + step * 3 > MOST_URL) break; // Never cut inside a character
		for (sz k = 0; k < step; k++)
		{
			char b = text[i + k];
			out.append_char('%');
			out.append_char(HEX[b >> 4 & 0xF]);
			out.append_char(HEX[b & 0xF]);
		}
		i += step;
	}
	return out.len() > start.len ? out.str_view() : "";
}

struct Query
{
	Scope scope;
	String text; // A part of what was typed
}

fn Query read(String typed, String files_alias) => @pool() // "f notes" wants only files, "? notes" only the web
{
	while (typed.len > 0 && typed[0] == ' ') typed = typed[1..];
	sz length = files_alias.len;
	bool is_files = length > 0 && typed.len > length && typed[length] == ' ' && typed[:length].to_lower_tcopy() == files_alias.to_lower_tcopy();
	if (is_files) return { FILES, typed[length..].trim() };
	if (typed.starts_with("?")) return { WEB, typed[1..].trim() };
	return { ALL, typed.trim() };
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

fn String plain_path(String path) // Temporary, or a part of it. Windows puts something in front of a path that it has looked up
{
	const String NETWORK = `\\?\UNC\`;
	const String LONG = `\\?\`;
	if (path.starts_with(NETWORK)) return string::tformat(`\\%s`, path[NETWORK.len..]);
	return path.starts_with(LONG) ? path[LONG.len..] : path;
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