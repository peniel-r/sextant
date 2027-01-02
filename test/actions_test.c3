module sextant::actions_test @test;
import sextant::actions, sextant::actions_test::help, sextant::query, std::core::test;

fn void each_kind_has_its_actions() => @pool()
{
	test::eq(help::deeds({ .kind = FILE, .is_in_search = true, .has_place = true }), "OPEN SHOW COPY COPY_PATH RECYCLE LINE SHORTCUTS");
	test::eq(help::deeds({ .kind = FILE, .is_in_search = true, .has_place = true, .is_drive = true }), "OPEN SHOW COPY COPY_PATH LINE SHORTCUTS");
	test::eq(help::deeds({ .kind = APP, .is_in_search = true, .has_place = true, .has_shortcut = true }), "OPEN SHOW COPY_PATH RECORD REMOVE_KEYS LINE SHORTCUTS");
	test::eq(help::deeds({ .kind = APP, .is_in_search = true }), "OPEN RECORD LINE SHORTCUTS"); // Of the Store
	test::eq(help::deeds({ .kind = APP, .is_in_search = true, .has_place = true, .can_elevate = true }), "OPEN ELEVATE SHOW COPY_PATH RECORD LINE SHORTCUTS");
	test::eq(help::deeds({ .kind = APP, .is_in_panel = true, .can_elevate = true }), "RECORD");
	test::eq(actions::list_for(&&(Subject) { .kind = APP, .is_in_search = true, .runs = true })[0].text, "&Run");
	test::eq(help::deeds({ .kind = WEB, .is_in_search = true }), "OPEN LINE SHORTCUTS");
	test::eq(help::deeds({ .kind = SUM, .is_in_search = true }), "COPY PASTE LINE SHORTCUTS");
	test::eq(help::deeds({ .is_in_search = true }), "SHORTCUTS");
	test::eq(help::deeds({ .kind = SNIPPET, .is_in_search = true }), "PASTE COPY LINE SHORTCUTS");
	test::eq(help::deeds({ .kind = SNIPPET }), "PASTE COPY EDIT NEW DELETE");
	test::eq(help::deeds({ .kind = CLIP }), "PASTE COPY PIN DELETE");
	test::eq(help::deeds({ .kind = CLIP, .has_place = true, .opens = true }), "OPEN PASTE COPY SHOW COPY_PATH PIN DELETE");
	test::eq(help::deeds({ .kind = APP, .is_in_panel = true }), "RECORD");
	test::eq(help::deeds({ .kind = APP, .is_in_panel = true, .has_shortcut = true }), "RECORD REMOVE_KEYS");
	test::eq(help::deeds({ .is_in_panel = true }), "");
	test::eq(help::deeds({}), "");
}

fn void no_key_and_no_letter_has_two_meanings() => @pool()
{
	for (int bits = 0; bits < 128 * (int)Kind::len; bits++) @pool()
	{
		Subject s = { .kind = (Kind)(bits / 128), .is_in_search = bits & 1 != 0, .is_in_panel = bits & 2 != 0, .has_place = bits & 4 != 0,
		              .has_shortcut = bits & 8 != 0, .is_drive = bits & 16 != 0, .opens = bits & 32 != 0, .can_elevate = bits & 64 != 0 };
		if ((s.kind == NOTHING || s.kind == SUM) && s.has_place) continue; // There is no such thing
		Entry[] all = actions::list_for(&s);
		if (all.len > 0) test::eq(all[0].key, s.kind == NOTHING ? "Ctrl+Shift+K" : "Enter");
		foreach (i, a : all)
		{
			if (a.deed == LINE) continue;
			assert(help::letter_of(a.text) != 0);
			foreach (b : all[i + 1..])
			{
				assert(a.deed != b.deed);
				assert(a.key.len == 0 || a.key != b.key);
				assert(help::letter_of(a.text) != help::letter_of(b.text), "%s and %s", a.text, b.text);
			}
		}
	};
}

fn void only_programs_can_run_as_administrator()
{
	foreach (program : (String[]) { `C:\a\b.exe`, `C:\a\B.EXE`, `C:\Windows\System32\services.msc` }) assert(actions::may_elevate(program, 0));
	foreach (program : (String[]) { "", `C:\a\help.chm`, `C:\a\page.url`, `C:\exe` }) assert(!actions::may_elevate(program, 0));
	assert(actions::may_elevate("", 2));  // The Terminal
	assert(!actions::may_elevate("", 1)); // The calculator of Windows
}

fn void paths_are_shown_as_people_write_them() => @pool()
{
	test::eq(query::plain_path(`\\?\C:\a\b.exe`), `C:\a\b.exe`);
	test::eq(query::plain_path(`\\?\UNC\nas\share\b.exe`), `\\nas\share\b.exe`);
	foreach (same : (String[]) { `C:\a`, `\\nas\share`, "" }) test::eq(query::plain_path(same), same);
}

module sextant::actions_test::help; // Functions of a module with @test take nothing
import sextant::actions;

fn String deeds(Subject s) // Temporary
{
	DString out;
	out.tinit();
	foreach (one : actions::list_for(&s))
	{
		if (out.len() > 0) out.append_char(' ');
		out.append_string(one.deed.description);
	}
	return out.str_view();
}

fn char letter_of(String text)
{
	foreach (i, c : text) if (c == '&' && i + 1 < text.len) return text[i + 1] | 0x20;
	return 0;
}
