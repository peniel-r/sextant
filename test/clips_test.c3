module sextant::clips_test;
import sextant::clips, sextant::files;

fn Clip clip_of(long id, String text, long at = 0)
{
	Clip clip = { .id = id, .at = at, .bytes = text.len, .hash = clips::hash(text) };
	files::set_text(&clip.text, clips::beginning(text));
	return clip;
}

module sextant::clips_test @test;
import sextant::clips, sextant::snippets, sextant::match, sextant::files, sextant::query, sextant::settings, std::core::test, std::io;

fn void clips_survive_the_file() => @pool()
{
	Clips c;
	defer c.free();
	c.add(clip_of(1, "one\n\"two\"\té", 100));
	c.add({ .id = 2, .at = 200, .kind = IMAGE, .bytes = 5000, .width = 1920, .height = 1080, .hash = 0xFFFFFFFFFFFFFFFF });
	Clip paths = clip_of(3, "C:\\a\\b.txt\nC:\\c.txt", 300);
	paths.kind = FILES;
	c.add(paths);
	String text = c.write();
	Clips again;
	defer again.free();
	again.read(text);
	test::eq(again.write(), text);
	test::eq(again.last, 3L);
	test::eq(again.all[1].title(), "Image, 1920 × 1080");
	test::eq(again.all[2].title(), "b.txt and 1 more");
	assert(again.all[1].has_file() && !again.all[0].has_file());
	test::eq(again.all[1].file(), "2.png");
}

fn void the_last_line_counts() => @pool()
{
	Clips c;
	defer c.free();
	String first = string::tformat("%s%s", clip_of_line(1, "a"), clip_of_line(2, "b"));
	c.read(string::tformat("%s%s%s{\"id\":9}\nnonsense\n{\"id\":4,\"kind\":\"text\",\"text\":\"abc\",\"bytes\":1}\n%s", first, clip_of_line(1, "again"), clips::gone_line(2), clip_of_line(3, "c")[:20]));
	test::eq(c.all.len(), 1);
	test::eq(c.all[0].text, "again");
	test::eq(c.last, 2L);
	assert(c.lines > 4);
}

fn void old_and_large_clips_go() => @pool()
{
	Clips c;
	defer c.free();
	c.add(clip_of(1, "aaaa", 0));
	c.add(clip_of(2, "bbbb", 50 * clips::DAY));
	c.add(clip_of(3, "cccc", 100 * clips::DAY));
	long now = 100 * clips::DAY;
	test::eq(c.too_old(now, 90, 100).id, 1L);
	c.remove(1);
	assert(!c.too_old(now, 90, 100));
	assert(!c.too_old(now, 90, 8));
	test::eq(c.too_old(now, 90, 7).id, 2L);
	c.remove(2);
	c.remove(3);
	assert(!c.too_old(now, 90, 0));
}

fn void pinned_clips_stay() => @pool()
{
	Clips c;
	defer c.free();
	for (long id = 1; id <= 4; id++) c.add(clip_of(id, "aaaa", id));
	c.pin(c.all.get_ref(1), true);
	c.pin(c.all.get_ref(0), true);
	test::eq(c.all[1].pinned, 1L);
	test::eq(c.all[0].pinned, 2L);
	long late = 1000 * clips::DAY;
	test::eq(c.too_old(late, 90, 100).id, 3L);
	assert(!c.too_old(5, 90, 8)); // Only the others take room
	test::eq(c.too_old(5, 90, 7).id, 3L);
	c.remove(3);
	c.remove(4);
	assert(!c.too_old(late, 90, 0));
}

fn void pinning_survives_the_file() => @pool()
{
	Clips c;
	defer c.free();
	for (long id = 1; id <= 3; id++) c.add(clip_of(id, "text", id));
	String before = c.write();
	assert(!before.contains("pinned"));
	c.pin(c.all.get_ref(0), true);
	String line = c.all[0].line();
	Clips again;
	defer again.free();
	again.read(string::tformat("%s%s", before, line));
	test::eq(again.write(), c.write()); // At its old place, so it is as old as before when it is unpinned
	test::eq(again.all[0].pinned, 1L);
	again.read(`{"id":2,"at":2,"kind":"text","bytes":4,"hash":"1","pinned":-3,"text":"text"}`);
	test::eq(again.all[1].pinned, 0L);
	c.all[0].at = 9; // Pasted again
	again.read(c.all[0].line());
	test::eq(again.all[2].id, 1L);
}

fn void each_clip_is_of_one_kind()
{
	foreach (text : (String[]) { "https://c3-lang.org", " http://a.b/c?d=e#f\n" }) assert(((Clip) { .text = text, .bytes = text.len }).is_link());
	foreach (text : (String[]) { "", "https://", "see https://a.b", "https://a.b and more", "c3-lang.org", "ftp://a.b" }) assert(!((Clip) { .text = text, .bytes = text.len }).is_link());
	foreach (clip : (Clip[]) { { .text = "a", .bytes = 1 }, { .text = "https://a.b", .bytes = 11 }, { .kind = IMAGE }, { .kind = FILES, .text = "https://a.b", .bytes = 11 } })
	{
		int count;
		for (int i = 1; i < (int)Filter::len; i++) if (clip.is_in((Filter)i)) count++;
		test::eq(count, 1);
		assert(clip.is_in(ALL));
	}
}

fn void finds_what_was_copied_before() => @pool()
{
	Clips c;
	defer c.free();
	c.add(clip_of(1, "same"));
	Clip same = clip_of(2, "same");
	Clip other = clip_of(3, "some");
	defer { files::set_text(&same.text, ""); files::set_text(&other.text, ""); }
	test::eq(c.same_as(&same).id, 1L);
	assert(!c.same_as(&other));
	assert(!c.same_as(c.all.get_ref(0)));
	same.kind = FILES;
	assert(!c.same_as(&same));
}

fn void long_texts_are_cut() => @pool()
{
	char[1500] letters;
	foreach (i, &l : letters) *l = i % 2 == 0 ? 0xC3 : 0xA9;
	Clip clip = clip_of(1, (String)letters[:1500]);
	defer files::set_text(&clip.text, "");
	test::eq(clip.text.len, 1000);
	assert(clip.has_file());
	test::eq(clips::beginning(string::tformat("a%s", (String)letters[:1400])).len, 999);
}

fn void searches_in_texts() => @pool()
{
	Name typed = match::prepare("ZWEITE uber");
	assert(match::contains("die erste\nund die Zweite Zeile, Über alles", &typed));
	assert(!match::contains("die zweite", &typed));
	typed = match::prepare("aab");
	assert(match::contains("aaab", &typed));
	assert(!match::contains("aa", &typed));
	typed = match::prepare("");
	assert(match::contains("", &typed));
	Clip image = { .kind = IMAGE, .width = 640, .height = 480 };
	typed = match::prepare("image 640");
	assert(image.fits(&typed));
}

fn void knows_a_video()
{
	Clip clip = { .kind = FILES, .text = "C:\\a\\Film.MP4", .bytes = 13 };
	assert(clip.is_video());
	clip.kind = TEXT;
	assert(!clip.is_video());
	clip = { .kind = FILES, .text = "C:\\a.mp4\nC:\\b.mp4", .bytes = 17 };
	assert(!clip.is_video());
	clip = { .kind = FILES, .text = "C:\\mp4", .bytes = 6 };
	assert(!clip.is_video());
}

fn void snippets_survive_the_file() => @pool()
{
	Snippets s;
	defer s.free();
	s.all.init(mem);
	s.all.get_ref(s.add()).set(" Address ", ";addr", "Street 1\nCity\n");
	s.all.get_ref(s.add()).set("", "two words", "  Kind regards,\nMe");
	test::eq(s.all[0].name, "Address");
	test::eq(s.all[1].name, "Kind regards,");
	test::eq(s.all[1].keyword, "");
	test::eq(s.with_keyword(";addr"), 0);
	test::eq(s.with_keyword(""), -1);
	String text = s.write();
	Snippets again;
	defer again.free();
	again.read(string::tformat("{\"name\":\"empty\"}\n%sbroken", text));
	test::eq(again.write(), text);
	Name typed = match::prepare(";ad");
	assert(again.all[0].score(&typed) > 0 && again.all[1].score(&typed) == 0);
	again.remove(0);
	again.remove(7);
	test::eq(again.all.len(), 1);
}

fn void lines_are_added_to_a_file() => @pool()
{
	const String PATH = "append-test.txt";
	(void)file::delete(PATH);
	files::append(PATH, "one\n")!!;
	files::append(PATH, "twö\n")!!;
	test::eq(files::read(PATH), "one\ntwö\n");
	(void)file::delete(PATH);
	assert(!@ok(files::append("no-such-folder/x.txt", "x")));
}

fn void folders_of_programs_come_last()
{
	assert(query::is_buried(`C:\a\node_modules\b\c.js`) && query::is_buried(`C:\A\Build\x.obj`));
	assert(!query::is_buried(`C:\a\build`) && !query::is_buried(`C:\rebuild\x`) && !query::is_buried("x"));
}

module sextant::clips_test;
import sextant::clips, sextant::files;

fn String clip_of_line(long id, String text) // Temporary
{
	Clip clip = clip_of(id, text);
	defer files::set_text(&clip.text, "");
	return clip.line();
}