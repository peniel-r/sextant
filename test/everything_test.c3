module sextant::everything_test;
import std::collections::list;

fn void add_number(List{char}* to, uint value) { for (int i = 0; i < 4; i++) to.push((char)(value >> (8 * i))); }

fn void add_text(List{char}* to, String text)
{
	Char16[] wide = text.to_temp_utf16()!!;
	add_number(to, (uint)wide.len);
	foreach (c : wide) { to.push((char)c); to.push((char)(c >> 8)); }
	to.push(0);
	to.push(0);
}

fn char[] answer_with(String path, uint flags) // As Everything sends it, with one file
{
	List{char} all;
	all.init(tmem);
	foreach (n : (uint[]) { 1, 1, 0, 4, 14, flags, 28 }) add_number(&all, n);
	add_text(&all, path);
	return all.array_view();
}

module sextant::everything_test @test;
import sextant::everything, sextant::query, std::core::test;

fn void asks_as_the_sdk_says() => @pool()
{
	char[] q = everything::question(0x01020304, 7, "ñu", 200);
	test::eq(q.len, 28 + 6);
	test::eq(q[0], 4);
	test::eq(q[4], 7);
	test::eq(q[16], 200);
	test::eq(q[20], 4);
	test::eq(q[24], 14);
	test::eq(q[28], 0xF1);
	test::eq(q[30], 'u');
	test::eq(q[32] | q[33], 0);
}

fn void reads_an_answer() => @pool()
{
	Item file = everything::item(answer_with(`D:\größe\🎉.txt`, 0), 0)!!;
	test::eq(file.path, `D:\größe\🎉.txt`);
	assert(!file.is_folder);
	Item drive = everything::item(answer_with("D:", 3), 0)!!;
	test::eq(drive.path, `D:\`);
	assert(drive.is_folder);
}

fn void believes_no_number_of_an_answer() => @pool()
{
	char[] good = answer_with(`D:\a.txt`, 0);
	for (sz i = 0; i < good.len - 2; i++) // Cut off anywhere
	{
		char[] part = mem::talloc_array(char, i);
		part[..] = good[:i];
		assert(!@ok(everything::item(part, 0)));
	}
	assert(!@ok(everything::item(good, 1)));
	foreach (at : (sz[]) { 4, 24, 28 }) // How many, where, how long
	{
		foreach (value : (char[]) { 0x7F, 0xFF })
		{
			char[] bad = answer_with(`D:\a.txt`, 0);
			bad[at:4] = value;
			assert(everything::count(bad) <= 4);
			for (uint i = 0; i < 5; i++) if (try Item item = everything::item(bad, i)) assert(item.path.len < 100);
		}
	}
	good[12] = 3; // Without the whole path
	assert(everything::count(good) == 0);
}

fn void asks_everything_for_words() => @pool()
{
	String first = query::everything(`my no|tes" !<x`, false);
	assert(first.starts_with(`"my" "no" "tes" !ext:lnk !"\$recycle.bin\" !<"\node_modules\"|`));
	assert(first.ends_with(`|":\program files (x86)\">`));
	assert(query::everything("notes", true).contains(`bin\" <"\node_modules\"|`));
	test::eq(query::everything("x", false), "");
}

fn void folders_of_programs_come_last()
{
	foreach (path : (String[]) { `C:\Windows\a.log`, `C:\Program Files\x\a.txt`, `C:\Users\me\AppData\Local\a.txt`, `D:\x\build\a.o` }) assert(query::is_buried(path), "%s", path);
	foreach (path : (String[]) { `D:\work\windows\a.txt`, `C:\Windows`, `D:\build`, `\\nas\windows\a.txt`, `C:\a.txt` }) assert(!query::is_buried(path), "%s", path);
}