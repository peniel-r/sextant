module sextant::data_test;
import sextant::match;

fn int fit(String name, String typed)
{
	Name a = match::prepare(name);
	Name b = match::prepare(typed);
	return match::score(&a, &b);
}

module sextant::data_test @test;
import sextant::match, sextant::picks, sextant::settings, sextant::look, sextant::keys, sextant::files, sextant::shell, std::core::test, std::io;

fn void finds_names()
{
	foreach (pair : (String[2][]) {
		{ "Visual Studio Code", "vsc" }, { "Visual Studio Code", "code" }, { "Visual Studio Code", "studio vis" }, { "Firefox", "ffx" },
		{ "Configuración", "configuracion" }, { "Configuracion", "configuración" }, { "PowerShell 7", "psh" }, { "OneNote", "note" },
		{ "Windows Terminal", "wt" }, { "Zed", "ZED" } })
	{
		assert(fit(pair[0], pair[1]) > 0, "%s should be found with %s", pair[0], pair[1]);
	}
	foreach (pair : (String[2][]) { { "Zed", "zedd" }, { "Paint", "x" }, { "Notepad", "" }, { "Notepad", "  " }, { "", "a" }, { "Calculator", "tor cap" } })
	{
		test::eq(fit(pair[0], pair[1]), 0);
	}
}

fn void better_names_come_first()
{
	assert(fit("Zed", "zed") > fit("Zed Preview", "zed"));
	assert(fit("Tern", "ter") > fit("termica", "ter"));
	assert(fit("Code", "code") > fit("Visual Studio Code", "code"));
	assert(fit("Visual Studio Code", "code") > fit("Barcode", "code"));
	assert(fit("Paint", "pa") > fit("Snipping Tool Party", "pa"));
	assert(fit("Visual Studio Code", "vsc") > fit("Vivaldi Second", "vsc"));
	assert(fit("Paint", "pai") > fit("Print Dialog App Install", "pai"));
}

fn void any_bytes_can_be_a_name() // Cut off, too long, not UTF-8
{
	foreach (text : (String[]) { "\xff", "\xe2\x82", "a\xf0", "\xc3", "日本語", "\x00a" }) fit(text, text);
	char[300] many;
	for (int i = 0; i < 100000; i++)
	{
		foreach (int j, &c : many) *c = (char)(i * 31 + j * j * 7 + i / 7);
		fit((String)many[:i % 300], (String)many[i % 200:i % 9]);
	}
	assert(fit("日本語", "日本") > 0);
}

fn void learns_what_was_picked() => @pool()
{
	Picks picks;
	defer picks.free();
	picks.add("Z", "zed");
	test::eq(picks.all[0].typed, "z");
	assert(picks.bonus("z", "zed") > 2000);
	picks.add("z", "zoom");
	assert(picks.bonus("z", "zoom") > 2000 && picks.bonus("z", "zed") < 2000); // The last one
	assert(picks.bonus("zo", "zoom") > 0 && picks.bonus("zo", "zoom") < 2000);
	test::eq(picks.bonus("z", "other"), 0);
	assert(picks.last_of("zoom") > picks.last_of("zed"));

	String text = picks.write();
	Picks again;
	defer again.free();
	again.read(text);
	test::eq(again.write(), text);
	test::eq(again.last, picks.last);
}

fn void picks_survive_damage() => @pool()
{
	Picks picks;
	defer picks.free();
	picks.read("{\"typed\":\"a\",\"id\":\"x\",\"count\":2,\"at\":7}\r\n{\"typed\":\"a\"}\n{\"id\":\"y\",\"id\":3}\n{\"id\":\"y\",\"typed\":\"b\"\n[]\n\xff\n\n{\"id\":\"z\",\"count\":-1}");
	test::eq(picks.all.len(), 1);
	test::eq(picks.last, 7L);
	for (int i = 0; i < 1000; i++) picks.add(string::tformat("q%d", i), "id");
	test::eq(picks.all.len(), picks::MOST);
	assert(picks.bonus("q999", "id") > 2000); // The oldest ones went
}

fn void reads_shortcuts() => @pool()
{
	foreach (text : (String[]) { "Alt+Space", "Ctrl+Alt+Shift+F12", "Win+Shift+Z", "Ctrl+1", "Alt+PageDown", "Caps+Z", "Caps+Ctrl+Shift+Left" })
	{
		Shortcut one = keys::parse(text)!!;
		test::eq(one.text(), text);
		test::eq(keys::unpack(one.pack()).text(), text);
	}
	test::eq(keys::parse(" shift + ctrl + a ")!!.text(), "Ctrl+Shift+A");
	foreach (bad : (String[]) { "", "Space", "Shift+A", "Alt", "Alt+", "Alt+A+B", "Alt+F25", "Alt+F", "Alt+Fx", "Alt+é", "+", "Caps", "Caps+Shift" })
	{
		if (bad == "Alt+F") continue; // The letter
		assert(!@ok(keys::parse(bad)), "%s", bad);
	}
}

fn void settings_survive_damage() => @pool()
{
	Settings s;
	s.read(`{"later":[1],"open":"Ctrl+Space"}`);
	test::eq(s.open.text(), "Ctrl+Space");
	Settings again;
	again.read(s.write());
	test::eq(again.open.text(), "Ctrl+Space");
	foreach (bad : (String[]) { "", "{", "[]", `{"open":3}`, `{"open":"A"}`, "\xff" }) again.read(bad);
	test::eq(again.open.text(), "Ctrl+Space");
	Settings fresh;
	fresh.read("");
	test::eq(fresh.open.text(), "Alt+Space");
}

fn void taste_is_kept() => @pool()
{
	Settings s;
	s.read("{}"); // As it was before there were themes
	assert(s.taste.theme == 0 && s.taste.backdrop == THEME && s.taste.transparency == look::THEME_DECIDES);
	s.read(`{"theme":"catppuccin-mocha","backdrop":"mica_alt","text":"light","transparency":35}`);
	Settings again;
	again.read(s.write());
	test::eq(look::THEMES[again.taste.theme].id, "catppuccin-mocha");
	assert(again.taste.backdrop == MICA_ALT && again.taste.text == LIGHT && again.taste.transparency == 35);
	foreach (bad : (String[]) { `{"theme":"gone","backdrop":"fog","transparency":101}`, `{"theme":3,"backdrop":null,"transparency":-5}`, `{"transparency":"much","text":"red"}` }) again.read(bad);
	test::eq(look::THEMES[again.taste.theme].id, "catppuccin-mocha");
	assert(again.taste.backdrop == MICA_ALT && again.taste.text == LIGHT && again.taste.transparency == 35);
	s.taste.transparency = look::THEME_DECIDES;
	again.read(s.write());
	test::eq(again.taste.transparency, look::THEME_DECIDES);
}

fn void icons_are_multiplied() // Some programs multiply the colors of their icons with the opacity, others do not
{
	uint[3] plain = { 0x80FFFFFF, 0xFF102030, 0x00FFFFFF };
	shell::multiply(&plain);
	test::eq(plain[0], 0x80808080);
	test::eq(plain[1], 0xFF102030);
	test::eq(plain[2], 0u);
	uint[2] done = { 0x80808080, 0x40100000 };
	shell::multiply(&done);
	test::eq(done[0], 0x80808080);
	test::eq(done[1], 0x40100000u);
	uint[2] old = { 0x00102030, 0x00FFFFFF }; // From before there was opacity
	shell::multiply(&old);
	test::eq(old[0], 0xFF102030);
}

fn void files_are_replaced() => @pool()
{
	files::replace("test-files.txt", "one")!!;
	files::replace("test-files.txt", "two")!!;
	test::eq(files::read("test-files.txt"), "two");
	assert(!@ok(files::replace("no-such-folder/x.txt", "one")));
	test::eq(files::read("no-such-folder/x.txt"), "");
	(void)file::delete("test-files.txt");
}
