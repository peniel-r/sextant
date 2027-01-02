module sextant::calculator_test;
import sextant::calculator, std::io;

const int TODAY = 20819; // Friday, 2027-01-01

fn String solved(String text, char decimal = '.') // Temporary. ? without an answer
{
	Solution? answer = calculator::solve(text, decimal, TODAY);
	if (catch answer) return "?";
	if (answer.is_date)
	{
		Day day = calculator::day_of(answer.day);
		return string::tformat("%04d-%02d-%02d", day.year, day.month, day.day);
	}
	return calculator::write(&answer, decimal == ',' ? { ",", "." } : { ".", "," }, true);
}

fn void check(String[2][] all, char decimal = '.')
{
	foreach (pair : all) @pool()
	{
		String got = solved(pair[0], decimal);
		if (got != pair[1]) io::printfn("%s: %s instead of %s", pair[0], got, pair[1]);
		assert(got == pair[1]);
	};
}

module sextant::calculator_test @test;
import sextant::calculator, std::core::test;

fn void calculates() => calculator_test::check({
	{ "2+2", "4" }, { "2 + 3 * 4", "14" }, { "(2+3)*4", "20" }, { "(2+3)*(4", "20" }, { "2^3^2", "512" }, { "2**10", "1,024" }, { "-2^2", "-4" }, { "2^-1", "0.5" }, { "10 - 4 - 3", "3" },
	{ "7/2", "3.5" }, { "0.1+0.2", "0.3" }, { "1/3", "0.333333333333" }, { "2/3*3", "2" }, { "1234*1000", "1,234,000" }, { "1,234.5*2", "2,469" }, { "3x4", "12" }, { "3 × 4 ÷ 2", "6" }, { "2+2=", "4" },
	{ "10 % 3", "1" }, { "10 mod 4", "2" }, { "200 + 10%", "220" }, { "200 - 10 %", "180" }, { "20% of 50", "10" }, { "5!", "120" }, { "2(3+4)", "14" }, { "2pi", "6.28318530718" },
	{ "sqrt(16)", "4" }, { "√9+1", "4" }, { "log(1000)", "3" }, { "ln(e)", "1" }, { "sin(pi)", "0" }, { "sin(30°)", "0.5" }, { "cos(60 deg)", "0.5" }, { "round(2.6)", "3" }, { "cbrt(27)", "3" }, { "abs(-3)", "3" },
	{ "2^70", "1.18059162072e21" }, { "1/10^9", "1e-9" }, { "1e3*2", "2,000" }, { "999999999999*9", "8,999,999,999,991" }, { "1-1", "0" }, { "1.5-3", "-1.5" }, { ".5*2", "1" },
});

fn void leaves_a_search_alone() => calculator_test::check({
	{ "", "?" }, { "7", "?" }, { "7-zip", "?" }, { "7-", "?" }, { "-5", "?" }, { "+", "?" }, { "c++", "?" }, { "pi", "?" }, { "e", "?" }, { "log 5", "?" }, { "sqrt", "?" }, { "3d", "?" }, { "5 km", "?" }, { "20%", "?" },
	{ "2027-03-01", "?" }, { "2027-03", "?" }, { "2026-12-30 notes", "?" }, { "1.3.2027", "?" }, { "today", "?" }, { "friday", "?" }, { "may", "?" }, { "in", "?" }, { "days", "?" }, { "word", "?" }, { "1/0", "?" }, { "0/0", "?" },
	{ "sqrt(-1)", "?" }, { "5 usd in eur", "?" }, { "5 km in kg", "?" }, { "5 km * 3 km", "?" }, { "20 c + 5 c", "?" }, { "1.2.3+1", "?" }, { "200!", "?" }, { "2.5!", "?" }, { "x", "?" }, { "3 x", "?" }, { "a+b", "?" }, { "vs code 2", "?" }, { "))", "?" },
});

fn void converts_units() => calculator_test::check({
	{ "5 km in mi", "3.106856 mi" }, { "100 km/h to mph", "62.137119 mph" }, { "72 f in c", "22.222222 °C" }, { "-40 c in f", "-40 °F" }, { "0 °C to K", "273.15 K" }, { "5 ft 3 in in cm", "160.02 cm" }, { "5 in cm", "12.7 cm" },
	{ "12 in in cm", "30.48 cm" }, { "1 kg + 500 g", "1.5 kg" }, { "2 * 3 m", "6 m" }, { "10 km / 2 km", "5" }, { "90 min in hours", "1.5 h" }, { "24 h in days", "1 day" }, { "2 weeks in days", "14 days" }, { "1 GiB in MB", "1,073.7418 MB" },
	{ "100 mbit in mb", "12.5 MB" }, { "10 m2 in ft2", "107.6391 ft²" }, { "1 gal in l", "3.7854118 l" }, { "180° in rad", "3.1415927 rad" }, { "1 kwh in kj", "3,600 kJ" }, { "(2+3) km to m", "5,000 m" }, { "100 km→mi", "62.137119 mi" },
});

fn void counts_days() => calculator_test::check({
	{ "today + 7", "2027-01-08" }, { "today+3 weeks", "2027-01-22" }, { "tomorrow - 2 days", "2026-12-31" }, { "2027-01-31 + 1 month", "2027-02-28" }, { "2028-02-29 + 1 year", "2029-02-28" }, { "in 3 weeks", "2027-01-22" },
	{ "10 days ago", "2026-12-22" }, { "2 weeks from now", "2027-01-15" }, { "10 days before 24 dec", "2027-12-14" }, { "1 month after 2027-01-31", "2027-02-28" }, { "days until 24 dec", "357 days" }, { "days until tomorrow", "1 day" },
	{ "days since 24 december", "8 days" }, { "days until friday", "7 days" }, { "days until Mon", "3 days" }, { "days since thursday", "1 day" }, { "2027-03-01 - 2027-02-01", "28 days" }, { "1.3.2027 - today", "59 days" },
	{ "days between 2024-01-01 and 2025-01-01", "366 days" }, { "march 3, 2028 + 1 day", "2028-03-04" }, { "friday + 1 week", "2027-01-15" }, { "2027-02-30 + 1", "?" }, { "today + 99999 years", "?" }, { "9999-12-31 + 1", "?" }, { "days until 29 feb", "?" },
});

fn void knows_the_comma() => calculator_test::check({
	{ "1,5*2", "3" }, { "1.234,5*2", "2.469" }, { "1.234*2", "2.468" }, { "1.5*3", "4,5" }, { "0.125*2", "0,25" }, { "1.000.000/2", "500.000" }, { "1,5,5+1", "?" }, { "1.3.2027 + 1", "2027-03-02" },
}, ',');

fn void days_have_numbers()
{
	test::eq(calculator::number_of(1970, 1, 1), 0);
	test::eq(calculator::number_of(2027, 1, 1), 20819);
	for (int i = -134774; i < 400000; i += 97)
	{
		Day day = calculator::day_of(i);
		test::eq(calculator::number_of(day.year, day.month, day.day), i);
	}
}