module sextant::edit_test @test;
import sextant::edit, std::core::test, std::math::random;

fn void never_splits_a_character()
{
	Edit e;
	defer e.free();
	e.init("aé🎂b");
	e.move(CHARACTER, false, false);
	e.delete(CHARACTER, false);
	test::eq(e.str(), "aéb");
	e.delete(CHARACTER, false);
	test::eq(e.str(), "ab");
	e.undo();
	e.undo();
	test::eq(e.str(), "aé🎂b");
	test::eq(edit::units_before("aé🎂b", 7), 4);
	test::eq(edit::byte_of("aé🎂b", 4), 7);
	e.place(4, false); // Inside the cake
	test::eq(e.caret, 3);
}

fn void selects_and_replaces()
{
	Edit e;
	defer e.free();
	e.init("lunch with Ana");
	e.select_word(7);
	test::eq(e.selected(), "with");
	e.insert("without");
	test::eq(e.str(), "lunch without Ana");
	e.move(WORD, false, true);
	e.delete(CHARACTER, true);
	test::eq(e.str(), "lunch  Ana"); // Both spaces stay, as everywhere
	e.select_all();
	e.insert("two\r\nlines");
	test::eq(e.str(), "two lines");
	e.init("", true);
	e.insert("two\r\nlines");
	test::eq(e.str(), "two\nlines");
}

fn void typing_is_one_step()
{
	Edit e;
	defer e.free();
	e.init("");
	foreach (c : (String[]) { "a", "b", " ", "c" }) e.insert(c, true);
	test::eq(e.str(), "ab c");
	e.undo();
	test::eq(e.str(), "ab ");
	e.undo();
	test::eq(e.str(), "");
	e.undo();
}

fn void survives_random_use()
{
	Edit e;
	defer e.free();
	e.init("", true);
	Lcg64Random random;
	random.set_seed("sextant!");
	String[*] texts = { "a", "é", "🎂", "\n", "two words", "" };
	for (int i = 0; i < 50_000; i++)
	{
		bool yes = random::next(&random, 2) == 0;
		Unit unit = (Unit)random::next(&random, 3);
		switch (random::next(&random, 7))
		{
			case 0:
			case 1: e.insert(texts[random::next(&random, texts.len)], yes);
			case 2: e.delete(unit, yes);
			case 3: e.move(unit, yes, random::next(&random, 2) == 0);
			case 4: e.place(random::next(&random, 40), yes);
			case 5: e.undo();
			default: e.select_word(random::next(&random, 40));
		}
		assert(e.caret <= e.str().len && e.anchor <= e.str().len && e.str().len <= edit::MOST);
	}
}
