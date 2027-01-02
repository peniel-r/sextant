module sextant::system_test::help;
import sextant::system, sextant::match;

fn int score(String id, String typed)
{
	Command* one = system::find(id);
	Name name = match::prepare(one.name);
	Name words = match::prepare(one.words);
	Name what = match::prepare(typed);
	return system::score(match::score(&name, &what), &words, &what);
}

module sextant::system_test @test;
import sextant::system, sextant::system_test::help, sextant::match, std::core::test;

fn void each_one_is_named_once()
{
	foreach (i, &a : system::COMMANDS)
	{
		assert(a.id.starts_with(a.act == PAGE ? system::PAGE_PREFIX : system::PREFIX) && a.name.len > 0 && a.words.len > 0);
		assert(a.name.len < match::MOST && a.words.len < match::MOST, "%s", a.id);
		assert((a.act == PAGE) == (a.page().len > 0));
		foreach (&b : system::COMMANDS[i + 1..]) assert(a.id != b.id && a.name != b.name && (a.act == PAGE || a.act != b.act), "%s", a.id);
	}
	test::eq(system::find("windows:page/display").page(), "display");
	assert(system::find("windows:nothing") == null && system::find("") == null);
}

fn void what_costs_work_asks_first()
{
	foreach (&one : system::COMMANDS)
	{
		bool costs = one.act == SIGN_OUT || one.act == RESTART || one.act == SHUT_DOWN;
		test::eq(one.question().len > 0, costs);
		if (costs || one.act == SLEEP || one.act == LOCK || one.act == HIBERNATE || one.act == EMPTY_BIN || one.act == SCREEN_OFF) assert(!one.is_harmless());
	}
}

fn void is_found_by_name_and_by_other_words()
{
	assert(help::score("windows:lock", "lock") > 900);
	assert(help::score("windows:restart", "reboot") > 0 && help::score("windows:restart", "reb") > 0);
	assert(help::score("windows:page/network-wifi", "wifi") > 0 && help::score("windows:page/network-wifi", "wi-fi") > 0);
	assert(help::score("windows:page/colors", "dark mode") > 0);
	assert(help::score("windows:page/appsfeatures", "uninstall") > 0);
	test::eq(help::score("windows:restart", "re boot"), 0);
	test::eq(help::score("windows:page/colors", "da"), 0);   // Too little for the other words
	test::eq(help::score("windows:page/colors", "ode"), 0);  // Not the beginning of one
	test::eq(help::score("windows:page/notifications", "ntfc"), 0); // Only somewhere in it
	Name app = match::prepare("Lockdown");
	Name typed = match::prepare("lock");
	assert(match::score(&app, &typed) > help::score("windows:page/lockscreen", "lock")); // The app comes first
}