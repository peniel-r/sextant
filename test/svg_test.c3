module sextant::svg_test @test;
import sextant::app, sextant::files, sextant::svg, std::core::test;

fn void takes_the_nearest_drawing()
{
	foreach (one : (float[4][]) { { 16, 1, 16, 1 }, { 16, 1.25f, 22, 1 }, { 16, 1.5f, 24, 1 }, { 16, 2, 16, 2 }, { 22, 1, 22, 1 }, { 22, 1.5f, 32, 1 }, { 22, 2, 22, 2 }, { 22, 3, 22, 3 }, { 16, 0.5f, 16, 1 } })
	{
		Size best = svg::sizes_for((int)one[0], one[1])[0];
		test::eq(best.drawing, (int)one[2]);
		test::eq(best.times, (int)one[3]);
	}
	int sum;
	foreach (size : svg::sizes_for(22, 1)) sum += size.drawing;
	test::eq(sum, 16 + 22 + 24 + 32); // All of them, each once
}

fn void gives_icons_a_color() => @pool()
{
	test::eq(svg::colored(`<a stroke="currentColor" fill="currentColor"/>`, 0xFF0A0BFC), `<a stroke="#0a0bfc" fill="#0a0bfc"/>`);
	test::eq(svg::colored("currentColor", 0xFFFFFFFF), "#ffffff");
	foreach (same : (String[]) { "", "current", "<a/>" }) test::eq(svg::colored(same, 0), same);
}

fn void every_icon_has_its_files() => @pool()
{
	foreach (name : app::ICON_FILES) foreach (drawing : svg::DRAWINGS)
	{
		if (name == "drive-harddisk" && drawing == 16) continue; // Oxygen has none
		String text = files::read(string::tformat(`..\..\icons\oxygen\%d\%s.svg`, drawing, name));
		assert(text.contains("currentColor"), "%s at %d", name, drawing);
		assert(!svg::colored(text, 0).contains("currentColor"));
	}
}
