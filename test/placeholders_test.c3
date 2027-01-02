module sextant::placeholders_test;
import sextant::placeholders;

fn String tell(Hole hole, int days, String format)
{
	if (format == "bad") return "";
	return string::tformat("<%s %d %s>", placeholders::NAMES[hole.ordinal], days, format);
}

fn Filled filled(String text, String[] answers = {}, String clipboard = "CLIP") => placeholders::fill(text, placeholders::asked(text), answers, clipboard, &tell);

module sextant::placeholders_test @test;
import sextant::placeholders, std::core::test;

fn void fills_in_what_it_knows() => @pool()
{
	test::eq(placeholders_test::filled("On {date} at {time}, a {day}.").text, "On <date 0 > at <time 0 >, a <day 0 >.");
	test::eq(placeholders_test::filled("{date+7:yyyy-MM-dd}{date-1}{day+2}{time:HH:mm}").text, "<date 7 yyyy-MM-dd><date -1 ><day 2 ><time 0 HH:mm>");
	test::eq(placeholders_test::filled("({clipboard})({clipboard})", clipboard: "{date}").text, "({date})({date})"); // Not looked at again
	test::eq(placeholders_test::filled("é{date}é").text, "é<date 0 >é");
}

fn void the_rest_stays_as_it_is() => @pool()
{
	foreach (text : (String[]) { "", "{", "}", "{}", "{x}", "{Date}", "{date", "{date }", "{date:}", "{date+}", "{date+x}", "{date+99999999999}", "{time+1}", "{day:dddd}", "{clipboard:x}", "{cursor+1}",
	                             "{ask:}", "{ask: =x}", "{dates}", "{date\n}", "if (a) { return {b}; }", "{date:bad}", "f\"{value:>10}\"" })
	{
		test::eq(placeholders_test::filled(text).text, text);
		test::eq(placeholders_test::filled(text).after, (sz)0);
	}
	test::eq(placeholders_test::filled("{{date}}").text, "{<date 0 >}");
}

fn void asks_for_each_value_once() => @pool()
{
	String text = "Dear {ask:Name}, {ask:Sum=10 €} by {ask:Name=Ada}. {ask}";
	Ask[] all = placeholders::asked(text);
	test::eq(all.len, 3);
	test::eq(all[0].name, "Name");
	test::eq(all[0].preset, "Ada");
	test::eq(all[1].preset, "10 €");
	test::eq(all[2].name, "Value");
	test::eq(placeholders_test::filled(text, { "{date}", "", "x" }).text, "Dear {date},  by {date}. x");
	String many = "{ask:a}{ask:b}{ask:c}{ask:d}{ask:e}{ask:f}{ask:g}{ask:h}{ask:i}";
	test::eq(placeholders::asked(many).len, placeholders::MOST_ASKED);
	test::eq(placeholders_test::filled(many, { "1", "2", "3", "4", "5", "6", "7", "8" }).text, "12345678{ask:i}");
}

fn void knows_where_the_caret_goes() => @pool()
{
	test::eq(placeholders_test::filled("a{cursor}bc").text, "abc");
	test::eq(placeholders_test::filled("a{cursor}bc").after, (sz)2);
	test::eq(placeholders_test::filled("a{cursor}b{cursor}c").after, (sz)2);
	test::eq(placeholders_test::filled("abc{cursor}").after, (sz)0);
	test::eq(placeholders_test::filled("{cursor}é\r\n\n😀e\u0301").after, (sz)5);
	test::eq(placeholders_test::filled("{cursor}{clipboard}").after, (sz)4);
	assert(placeholders::has("x{clipboard}", CLIPBOARD) && !placeholders::has("x{clipboard", CLIPBOARD) && !placeholders::has("{date}", CLIPBOARD));
}