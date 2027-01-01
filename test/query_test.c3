module sextant::query_test @test;
import sextant::query, sextant::picks, sextant::settings, std::core::test;

fn void an_alias_wants_only_files()
{
	Query q = query::read("f  my notes ", "f");
	test::eq(q.scope, Scope.FILES);
	test::eq(q.text, "my notes");
	test::eq(query::read("F x", "f").scope, Scope.FILES);
	test::eq(query::read("  f ", "f").text, "");
	test::eq(query::read("f ", "f").scope, Scope.FILES);
	foreach (typed : (String[]) { "f", "firefox", "fi x", "", " " }) test::eq(query::read(typed, "f").scope, Scope.ALL);
	test::eq(query::read("datei x", "Datei").scope, Scope.FILES);
	test::eq(query::read("f x", "").text, "f x"); // Turned off
}

fn void asks_for_words() => @pool()
{
	String sql = query::sql("zed no 7 x");
	assert(sql.contains(`CONTAINS(System.FileName,'"zed*"') AND CONTAINS(System.FileName,'"no*"') AND CONTAINS(System.FileName,'"7*"') ORDER`));
	assert(query::sql("ñu").contains(`'"ñu*"'`));
	foreach (little : (String[]) { "", "a", "7", " a b ", "--", "'\"*" }) test::eq(query::sql(little), "");
}

fn void nothing_typed_changes_the_question() => @pool()
{
	String sql = query::sql(`it's" OR 1=1 --*`);
	assert(sql.contains(`'"it*"') AND CONTAINS(System.FileName,'"OR*"')`));
	assert(!sql.contains("--") && !sql.contains("1=1"));
	char[300] long_word;
	foreach (&c : long_word) *c = 'a';
	assert(query::sql((String)long_word[..]).len < 400);
	foreach (i, &c : long_word) *c = i % 2 == 0 ? 0xC3 : 0xA9;
	assert(query::sql((String)long_word[1..]).len < 400);
}

fn void shows_paths() => @pool()
{
	test::eq(query::path_of_url("file:C:/a b/c#1%20.txt"), `C:\a b\c#1%20.txt`);
	test::eq(query::path_of_url("file://nas/share/x"), `\\nas\share\x`);
	test::eq(query::path_of_url("mapi:x"), "");
	test::eq(query::name_of(`C:\a\b.txt`), "b.txt");
	test::eq(query::name_of(`C:\`), `C:\`);
	test::eq(query::folder_of(`C:\b.txt`, 20), `C:\`);
	test::eq(query::folder_of(`C:\a\b.txt`, 20), `C:\a`);
	test::eq(query::folder_of(`C:\Users\me\Documents\work\b.txt`, 20), `…\me\Documents\work`);
	test::eq(query::folder_of(`C:\a\a very long name of a folder\b.txt`, 10), `…\a very long name of a folder`);
	test::eq(query::folder_of(`C:\`, 10), "");
	test::eq(query::folder_of("b.txt", 10), "");
}

fn void files_can_be_forgotten()
{
	Picks picks;
	defer picks.free();
	picks.add("no", `file:C:\notes.md`);
	picks.add("not", `file:C:\notes.md`);
	picks.add("no", "notepad");
	picks.remove(`file:C:\notes.md`);
	test::eq(picks.all.len(), 1);
	test::eq(picks.last_of("notepad"), 3L);
}

fn void limits_of_the_clipboard_can_be_changed() => @pool()
{
	Settings s;
	s.read(`{"clipboard_days": -1, "clipboard_mb": "5", "expand_snippets": 1}`);
	test::eq(s.clipboard_days, 90L);
	test::eq(s.clipboard_mb, 1024L);
	assert(!s.expands_snippets);
	s.read(`{"clipboard_days": 0, "clipboard_mb": 5, "expand_snippets": true}`);
	Settings again;
	again.read(s.write());
	test::eq(again.clipboard_days, 0L);
	test::eq(again.clipboard_mb, 5L);
	assert(again.expands_snippets);
}

fn void settings_can_be_read_aloud() => @pool()
{
	test::eq(settings::days_text(0), "Off");
	test::eq(settings::days_text(1), "1 day");
	test::eq(settings::days_text(90), "90 days");
	test::eq(settings::days_text(365), "1 year");
	test::eq(settings::space_text(500), "500 MB");
	test::eq(settings::space_text(1024), "1 GB");
	test::eq(settings::space_text(1500), "1500 MB");
	test::eq(settings::space_text(5120), "5 GB");
}

fn void the_alias_can_be_changed() => @pool()
{
	Settings s;
	s.read("");
	test::eq(s.files_alias(), "f");
	s.read(`{"files": " Datei "}`);
	test::eq(s.files_alias(), "Datei");
	foreach (bad : (String[]) { `{"files": "a b"}`, `{"files": 3}`, `{"files": "a name that is much too long"}` })
	{
		s.read(bad);
		test::eq(s.files_alias(), "Datei");
	}
	Settings again;
	again.read(s.write());
	test::eq(again.files_alias(), "Datei");
	s.read(`{"files": ""}`);
	test::eq(s.files_alias(), "");
}

fn void a_question_mark_wants_only_the_web()
{
	Query q = query::read("?  c3 language ", "f");
	test::eq(q.scope, Scope.WEB);
	test::eq(q.text, "c3 language");
	test::eq(query::read("?rust", "f").scope, Scope.WEB);
	test::eq(query::read("?rust", "f").text, "rust");
	test::eq(query::read("  ? ", "f").scope, Scope.WEB);
	test::eq(query::read("  ? ", "f").text, "");
	test::eq(query::read("what?", "f").scope, Scope.ALL);
	test::eq(query::read("f ?notes", "f").scope, Scope.FILES);
}

fn void makes_urls_for_search_engines() => @pool()
{
	test::eq(query::web_url(DUCKDUCKGO, " c3 lang "), "https://duckduckgo.com/?q=c3%20lang");
	test::eq(query::web_url(GOOGLE, "C++ & C# 100%"), "https://www.google.com/search?q=C%2B%2B%20%26%20C%23%20100%25");
	test::eq(query::web_url(BRAVE, "a/b?c=1#top"), "https://search.brave.com/search?q=a%2Fb%3Fc%3D1%23top");
	test::eq(query::web_url(WIKIPEDIA, "日本語"), "https://en.wikipedia.org/w/index.php?search=%E6%97%A5%E6%9C%AC%E8%AA%9E");
	test::eq(query::web_url(OFF, "c3"), "");
	test::eq(query::web_url(DUCKDUCKGO, "   "), "");
	foreach (int i, id : query::ENGINE_IDS)
	{
		test::eq(query::engine_named(id), i);
		SearchEngine engine = (SearchEngine)i;
		String url = query::web_url(engine, "sextant");
		if (engine == OFF) { test::eq(url, ""); } else { assert(url.starts_with("https://") && url.ends_with("sextant")); }
	}
	test::eq(query::engine_named("altavista"), -1);

	char[3000] many; // Never too long for Windows, and never cut inside a character
	for (sz i = 0; i < many.len; i += 3)
	{
		many[i] = 0xE6;
		many[i + 1] = 0x97;
		many[i + 2] = 0xA5;
	}
	String capped = query::web_url(GOOGLE, (String)many[..]);
	assert(capped.len > 1000 && capped.len <= 2000);
	assert(capped.ends_with("%E6%97%A5"));
}

fn void the_search_engine_can_be_changed() => @pool()
{
	Settings s;
	s.read("{}");
	test::eq(s.web, SearchEngine.DUCKDUCKGO);
	foreach (int i, id : query::ENGINE_IDS)
	{
		s.read(string::tformat(`{"web": "%s"}`, id));
		Settings again;
		again.read(s.write());
		test::eq(again.web, (SearchEngine)i);
	}
	s.read(`{"web": "brave"}`);
	foreach (bad : (String[]) { `{"web": "altavista"}`, `{"web": 4}`, `{"web": null}` }) s.read(bad);
	test::eq(s.web, SearchEngine.BRAVE);
}