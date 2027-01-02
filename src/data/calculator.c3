// Calculates what was typed: numbers, units and dates. What is not clearly a calculation has no answer, as it is a search
// then: 7-zip, 2027-03, log 5. Knows nothing of windows, and of no currencies, as those need the network.
module sextant::calculator;
import std::math;

struct Solution
{
	bool is_date;
	double number;
	String unit; // Behind the number, or empty
	int day;     // Of a date. Since 1970
}

struct Marks { String decimal; String group; } // How this PC writes numbers

const sz LONGEST @private = 200; // Bytes

enum Quantity @private { LENGTH, MASS, VOLUME, AREA, TIME, SPEED, DATA, POWER, ENERGY, PRESSURE, TEMPERATURE, ANGLE }

struct Measure @private
{
	Quantity quantity;
	double factor; // To the first one of its kind
	String shown;
	String names;  // With | between them. Upper case does not matter
	double offset;
}

const Measure[*] MEASURES @private = {
	{ LENGTH, 1, "m", "m|meter|meters|metre|metres", 0 }, { LENGTH, 1e-9, "nm", "nm", 0 }, { LENGTH, 1e-6, "µm", "µm|um", 0 }, { LENGTH, 1e-3, "mm", "mm", 0 },
	{ LENGTH, 1e-2, "cm", "cm", 0 }, { LENGTH, 1000, "km", "km|kilometer|kilometers|kilometre|kilometres", 0 }, { LENGTH, 0.0254, "in", "in|inch|inches", 0 },
	{ LENGTH, 0.3048, "ft", "ft|foot|feet", 0 }, { LENGTH, 0.9144, "yd", "yd|yard|yards", 0 }, { LENGTH, 1609.344, "mi", "mi|mile|miles", 0 }, { LENGTH, 1852, "nmi", "nmi", 0 },
	{ MASS, 1, "kg", "kg|kilo|kilos|kilogram|kilograms", 0 }, { MASS, 1e-6, "mg", "mg", 0 }, { MASS, 1e-3, "g", "g|gram|grams", 0 }, { MASS, 1000, "t", "t|tonne|tonnes", 0 },
	{ MASS, 0.028349523125, "oz", "oz|ounce|ounces", 0 }, { MASS, 0.45359237, "lb", "lb|lbs|pound|pounds", 0 }, { MASS, 6.35029318, "st", "st|stone", 0 },
	{ VOLUME, 1, "l", "l|liter|liters|litre|litres", 0 }, { VOLUME, 1e-3, "ml", "ml|cm3|cm³", 0 }, { VOLUME, 1e-2, "cl", "cl", 0 }, { VOLUME, 0.1, "dl", "dl", 0 },
	{ VOLUME, 1000, "m³", "m3|m³", 0 }, { VOLUME, 0.00492892159375, "tsp", "tsp", 0 }, { VOLUME, 0.01478676478125, "tbsp", "tbsp", 0 }, { VOLUME, 0.0295735295625, "fl oz", "fl oz|floz", 0 },
	{ VOLUME, 0.2365882365, "cups", "cup|cups", 0 }, { VOLUME, 0.473176473, "US pt", "pint|pints|pt", 0 }, { VOLUME, 3.785411784, "US gal", "gal|gallon|gallons", 0 },
	{ AREA, 1, "m²", "m2|m²|sqm", 0 }, { AREA, 1e-4, "cm²", "cm2|cm²", 0 }, { AREA, 1e6, "km²", "km2|km²", 0 }, { AREA, 10000, "ha", "ha|hectare|hectares", 0 },
	{ AREA, 4046.8564224, "acres", "acre|acres", 0 }, { AREA, 0.09290304, "ft²", "ft2|ft²|sqft", 0 },
	{ TIME, 1, "s", "s|sec|second|seconds", 0 }, { TIME, 1e-3, "ms", "ms", 0 }, { TIME, 60, "min", "min|minute|minutes", 0 }, { TIME, 3600, "h", "h|hour|hours", 0 },
	{ TIME, 86400, "days", "d|day|days", 0 }, { TIME, 604800, "weeks", "week|weeks", 0 }, { TIME, 31536000, "years", "year|years", 0 },
	{ SPEED, 1, "m/s", "m/s", 0 }, { SPEED, 1 / 3.6, "km/h", "km/h|kmh|kph", 0 }, { SPEED, 0.44704, "mph", "mph", 0 }, { SPEED, 1852 / 3600.0, "kn", "kn|knot|knots", 0 },
	{ DATA, 1, "B", "b|byte|bytes", 0 }, { DATA, 0.125, "bit", "bit|bits", 0 }, { DATA, 1e3, "KB", "kb", 0 }, { DATA, 1e6, "MB", "mb", 0 }, { DATA, 1e9, "GB", "gb", 0 }, { DATA, 1e12, "TB", "tb", 0 },
	{ DATA, 1024, "KiB", "kib", 0 }, { DATA, 1048576, "MiB", "mib", 0 }, { DATA, 1073741824, "GiB", "gib", 0 }, { DATA, 1099511627776, "TiB", "tib", 0 },
	{ DATA, 125, "kbit", "kbit", 0 }, { DATA, 125e3, "Mbit", "mbit", 0 }, { DATA, 125e6, "Gbit", "gbit", 0 },
	{ POWER, 1, "W", "w|watt|watts", 0 }, { POWER, 1000, "kW", "kw", 0 }, { POWER, 1e6, "MW", "mw", 0 }, { POWER, 745.69987158227022, "hp", "hp", 0 },
	{ ENERGY, 1, "J", "j|joule|joules", 0 }, { ENERGY, 1000, "kJ", "kj", 0 }, { ENERGY, 4.184, "cal", "cal", 0 }, { ENERGY, 4184, "kcal", "kcal", 0 }, { ENERGY, 3600, "Wh", "wh", 0 }, { ENERGY, 3.6e6, "kWh", "kwh", 0 },
	{ PRESSURE, 1, "Pa", "pa", 0 }, { PRESSURE, 100, "hPa", "hpa", 0 }, { PRESSURE, 1000, "kPa", "kpa", 0 }, { PRESSURE, 1e5, "bar", "bar", 0 }, { PRESSURE, 6894.757293168, "psi", "psi", 0 }, { PRESSURE, 101325, "atm", "atm", 0 },
	{ TEMPERATURE, 1, "K", "k|kelvin", 0 }, { TEMPERATURE, 1, "°C", "°c|c|celsius", 273.15 }, { TEMPERATURE, 5 / 9.0, "°F", "°f|f|fahrenheit", 459.67 * 5 / 9 },
	{ ANGLE, 1, "rad", "rad", 0 }, { ANGLE, math::PI / 180, "°", "°|deg|degree|degrees", 0 },
};

struct Value @private { double n; Measure* measure; bool is_percent; } // measure: null for a plain number

struct Reading @private
{
	String text;
	sz at;
	char decimal;  // Of this PC
	bool is_worth; // Something was calculated, and not only a number read
	int today;
}

fn Solution? solve(String text, char decimal, int today) // NOT_FOUND if it is no calculation
{
	text = text.trim();
	if (text.len < 2 || text.len > LONGEST) return NOT_FOUND~;
	Reading dates = { .text = text, .decimal = decimal, .today = today };
	Solution? by_date = dates.dates();
	if (try by_date) return by_date;
	if (is_like_date(text)) return NOT_FOUND~; // The beginning of a name, and no subtraction
	Reading r = { .text = text, .decimal = decimal };
	Value value = r.sum()!;
	bool is_inches = value.measure && value.measure.shown == "in";
	if (r.take("→") || r.word("in") || r.word("to") || r.word("as") || (is_inches && !r.is_done() && !r.has("="))) // 5 in cm
	{
		Measure* to = r.measure()!;
		value = convert(value, to)!;
		r.is_worth = true;
	}
	r.take("=");
	if (!r.is_done() || !r.is_worth || !math::is_finite(value.n)) return NOT_FOUND~;
	return { .number = value.n, .unit = value.measure ? value.measure.shown : "" };
}

fn bool is_like_date(String text) @private // 2027-03, and what begins with 2027-03-01, also if there is no such day
{
	Reading r = { .text = text };
	if (@catch(r.digits(4, 4)) || !r.take("-")) return false;
	sz before = r.at;
	if (@catch(r.digits(1, 2))) return false;
	if (r.at == text.len) return r.at - before == 2;
	return r.take("-") && @ok(r.digits(1, 2));
}

fn bool is_digit(char c) @private => c >= '0' && c <= '9';
fn bool is_letter(char c) @private => c >= 0x80 || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
fn char small(char c) @private => c >= 'A' && c <= 'Z' ? c + 32 : c;

// ---- Reading

fn String Reading.rest(&self) // Without the spaces in front
{
	while (self.at < self.text.len && self.text[self.at] == ' ') self.at++;
	return self.text[self.at..];
}

fn bool Reading.is_done(&self) => self.rest().len == 0;
fn bool Reading.has(&self, String sign) => self.rest().starts_with(sign);

fn bool Reading.take(&self, String sign)
{
	if (!self.has(sign)) return false;
	self.at += sign.len;
	return true;
}

fn bool begins_with(String text, String name) @private // Whatever the case of its letters
{
	if (text.len < name.len) return false;
	foreach (i, c : name) if (small(text[i]) != c) return false;
	return true;
}

fn bool Reading.word(&self, String name) // A whole one
{
	String rest = self.rest();
	if (!begins_with(rest, name) || (rest.len > name.len && is_letter(rest[name.len]))) return false;
	self.at += name.len;
	return true;
}

fn Measure*? Reading.measure(&self) // The longest name that fits: km/h and not km
{
	String rest = self.rest();
	Measure* best;
	sz longest;
	foreach (&one : MEASURES)
	{
		String names = one.names;
		while (names.len > 0)
		{
			sz end;
			while (end < names.len && names[end] != '|') end++;
			String name = names[:end];
			names = end < names.len ? names[end + 1..] : "";
			if (name.len <= longest || !begins_with(rest, name)) continue;
			if (rest.len > name.len && (is_digit(rest[name.len]) || (is_letter(rest[name.len]) && !rest[name.len..].starts_with("→")))) continue;
			best = one;
			longest = name.len;
		}
	}
	if (!best) return NOT_FOUND~;
	self.at += longest;
	return best;
}

fn double? Reading.number(&self) // 1,234.5 or 1.234,5
{
	String rest = self.rest();
	sz end;
	while (end < rest.len && (is_digit(rest[end]) || ((rest[end] == '.' || rest[end] == ',') && end + 1 < rest.len && is_digit(rest[end + 1])))) end++;
	if (end == 0) return NOT_FOUND~;
	String digits = rest[:end];
	char other = self.decimal == ',' ? '.' : ',';
	int own_count;
	int other_count;
	bool is_grouped = digits[0] != '0' && digits[0] != other; // Three digits behind each, or it is no mark of groups
	sz since = -1;
	sz first = -1;
	foreach (i, c : digits)
	{
		if (c == other)
		{
			if (own_count > 0) return NOT_FOUND~;
			if (since >= 0 && since != 3) is_grouped = false;
			if (first < 0) first = i;
			other_count++;
			since = 0;
			continue;
		}
		if (c == self.decimal)
		{
			if (since >= 0 && since != 3) return NOT_FOUND~;
			own_count++;
			since = -1;
			continue;
		}
		if (since >= 0) since++;
	}
	if (since >= 0 && since != 3) is_grouped = false;
	if (first > 3) is_grouped = false;
	if (own_count > 1 || (other_count > 1 && !is_grouped) || (other_count > 0 && own_count > 0 && !is_grouped)) return NOT_FOUND~;
	sz length = end;
	if (end < rest.len && small(rest[end]) == 'e') // 1e6
	{
		sz from = end + 1;
		if (from < rest.len && (rest[from] == '-' || rest[from] == '+')) from++;
		sz to = from;
		while (to < rest.len && is_digit(rest[to])) to++;
		if (to > from) length = to;
	}
	char[LONGEST + 1] clean;
	sz count;
	foreach (c : rest[:length])
	{
		if (c == other && is_grouped && other_count > 0) continue;
		if (count == 0 && (c == '.' || c == ',')) clean[count++] = '0';
		clean[count++] = c == ',' ? '.' : c;
	}
	double n = ((String)clean[:count]).to_double()!;
	self.at += length;
	return n;
}

// ---- Calculating

fn Value? convert(Value value, Measure* to) @private
{
	if (value.measure == to) return value;
	if (!value.measure || !to || value.measure.quantity != to.quantity) return NOT_FOUND~;
	return { .n = (value.n * value.measure.factor + value.measure.offset - to.offset) / to.factor, .measure = to };
}

fn bool Value.is_temperature(&self) => self.measure && self.measure.quantity == TEMPERATURE; // 20 °C and 5 °C are not 25 °C: nobody can know what was meant

fn Value? Reading.sum(&self)
{
	Value left = self.product()!;
	while (true)
	{
		bool is_plus = self.take("+");
		if (!is_plus && !self.take("-") && !self.take("−")) return left;
		Value right = self.product()!;
		double sign = is_plus ? 1 : -1;
		self.is_worth = true;
		if (right.is_percent && !left.is_percent) // 200 + 10%
		{
			left.n *= 1 + sign * right.n;
			continue;
		}
		if (left.is_temperature()) return NOT_FOUND~;
		right = convert(right, left.measure)!;
		left.n += sign * right.n;
	}
}

fn Value? Reading.product(&self)
{
	Value left = self.unary()!;
	while (true)
	{
		bool is_by = self.take("/") || self.take("÷");
		bool is_rest = !is_by && (self.take("%") || self.word("mod"));
		bool is_times = !is_by && !is_rest && (self.take("*") || self.take("×") || self.take("·") || self.word("x") || (left.is_percent && self.word("of")));
		if (!is_by && !is_rest && !is_times && !self.begins_factor()) return left;
		Value right = self.unary()!;
		self.is_worth = true;
		left.is_percent = false;
		if (left.is_temperature() || right.is_temperature()) return NOT_FOUND~;
		if (is_by || is_rest)
		{
			if (right.measure)
			{
				right = convert(right, left.measure)!;
				if (is_by) left.measure = null;
			}
			left.n = is_by ? left.n / right.n : left.n - right.n * math::floor(left.n / right.n);
			continue;
		}
		if (left.measure && right.measure) return NOT_FOUND~;
		if (right.measure) left.measure = right.measure;
		left.n *= right.n;
	}
}

fn bool Reading.begins_factor(&self) // 2(3 + 4), 2 pi
{
	if (self.has("(") || self.has("√") || self.has("π")) return true;
	sz at = self.at;
	defer self.at = at;
	return self.word("pi") || @ok(self.function());
}

fn Value? Reading.unary(&self)
{
	if (self.take("-") || self.take("−"))
	{
		Value value = self.unary()!;
		value.n = -value.n;
		return value;
	}
	if (self.take("+")) return self.unary();
	Value value = self.postfix()!;
	if (!self.take("^") && !self.take("**")) return value;
	Value power = self.unary()!;
	if (value.measure || power.measure) return NOT_FOUND~;
	self.is_worth = true;
	return { .n = math::pow(value.n, power.n) };
}

fn Value? Reading.postfix(&self)
{
	Value value = self.primary()!;
	while (!value.measure)
	{
		if (self.take("!"))
		{
			if (value.n < 0 || value.n > 170 || value.n != math::floor(value.n)) return NOT_FOUND~;
			double n = 1;
			for (double i = 2; i <= value.n; i++) n *= i;
			value = { .n = n };
			self.is_worth = true;
			continue;
		}
		if (!self.has("%")) break;
		sz at = self.at;
		self.take("%");
		String rest = self.rest();
		if (rest.len > 0 && (is_digit(rest[0]) || rest[0] == '(')) // 10 % 3 is what is left over
		{
			self.at = at;
			break;
		}
		value = { .n = value.n / 100, .is_percent = true };
	}
	if (value.measure || value.is_percent) return value;
	Measure*? measure = self.measure();
	if (catch measure) return value;
	value.measure = measure;
	while (true) // 5 ft 3 in
	{
		String rest = self.rest();
		if (rest.len == 0 || !is_digit(rest[0])) return value;
		Value more = { .n = self.number()!, .measure = self.measure()! };
		if (value.is_temperature()) return NOT_FOUND~;
		value.n += convert(more, value.measure)!.n * (value.n < 0 ? -1 : 1);
	}
}

enum Function @private { SQRT, CBRT, ABS, ROUND, FLOOR, CEIL, LN, LOG2, LOG, EXP, ASIN, ACOS, ATAN, SIN, COS, TAN }
const String[(int)Function::len] FUNCTIONS @private = { "sqrt", "cbrt", "abs", "round", "floor", "ceil", "ln", "log2", "log", "exp", "asin", "acos", "atan", "sin", "cos", "tan" };

fn Function? Reading.function(&self) // Only with a bracket: "log 5" may be the name of a file
{
	sz at = self.at;
	foreach (int i, name : FUNCTIONS) 
	{
		if (self.word(name) && self.has("(")) return (Function)i;
		self.at = at;
	}
	return NOT_FOUND~;
}

fn Value? Reading.primary(&self)
{
	if (self.take("("))
	{
		Value value = self.sum()!;
		return self.take(")") || self.is_done() ? value : NOT_FOUND~; // The last ones may be missing
	}
	if (self.take("√"))
	{
		Value value = self.postfix()!;
		self.is_worth = true;
		return value.measure ? NOT_FOUND~ : (Value) { .n = math::sqrt(value.n) };
	}
	if (self.take("π") || self.word("pi")) return { .n = math::PI };
	if (self.word("e")) return { .n = math::E };
	Function? function = self.function();
	if (catch function) return { .n = self.number()! };
	self.take("(");
	Value value = self.sum()!;
	if (!self.take(")") && !self.is_done()) return NOT_FOUND~;
	self.is_worth = true;
	bool takes_angle = function == SIN || function == COS || function == TAN;
	bool keeps_measure = function == ABS || function == ROUND || function == FLOOR || function == CEIL;
	if (value.measure && !keeps_measure)
	{
		if (!takes_angle || value.measure.quantity != ANGLE) return NOT_FOUND~;
		value = { .n = value.n * value.measure.factor };
	}
	double x = value.n;
	value.is_percent = false;
	switch (function)
	{
		case SQRT: x = math::sqrt(x);
		case CBRT: x = x < 0 ? -math::pow(-x, 1 / 3.0) : math::pow(x, 1 / 3.0);
		case ABS: x = x < 0 ? -x : x;
		case ROUND: x = math::round(x);
		case FLOOR: x = math::floor(x);
		case CEIL: x = math::ceil(x);
		case LN: x = math::ln(x);
		case LOG2: x = math::log2(x);
		case LOG: x = math::log10(x);
		case EXP: x = math::exp(x);
		case ASIN: x = math::asin(x);
		case ACOS: x = math::acos(x);
		case ATAN: x = math::atan(x);
		case SIN: x = math::sin(x);
		case COS: x = math::cos(x);
		case TAN: x = math::tan(x);
	}
	if (takes_angle && x < 1e-15 && x > -1e-15) x = 0; // sin(pi)
	value.n = x;
	return value;
}

// ---- Dates. A day is a number, since 1970

struct Day { int year; int month; int day; }

const int FIRST_YEAR @private = 1601; // Windows writes none before
const int LAST_YEAR @private = 9999;

fn int number_of(int year, int month, int day) // By the calendar of today, also for the past
{
	int y = month <= 2 ? year - 1 : year;
	int era = y / 400;
	int of_era = y - era * 400;
	int of_year = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1;
	return era * 146097 + of_era * 365 + of_era / 4 - of_era / 100 + of_year - 719468;
}

fn Day day_of(int number)
{
	int z = number + 719468;
	int era = z / 146097;
	int of_era = z - era * 146097;
	int y = (of_era - of_era / 1460 + of_era / 36524 - of_era / 146096) / 365;
	int of_year = of_era - (365 * y + y / 4 - y / 100);
	int m = (5 * of_year + 2) / 153;
	int month = m < 10 ? m + 3 : m - 9;
	return { y + era * 400 + (month <= 2 ? 1 : 0), month, of_year - (153 * m + 2) / 5 + 1 };
}

fn int days_in(int year, int month) @private
{
	if (month == 2) return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28;
	return month == 4 || month == 6 || month == 9 || month == 11 ? 30 : 31;
}

fn int? checked(int year, int month, int day) @private
{
	if (year < FIRST_YEAR || year > LAST_YEAR || month < 1 || month > 12 || day < 1 || day > days_in(year, month)) return NOT_FOUND~;
	return number_of(year, month, day);
}

fn int? add_months(int number, int months) @private // The 31st becomes the last one of a shorter month
{
	Day day = day_of(number);
	int all = day.year * 12 + day.month - 1 + months;
	int year = all / 12;
	int month = all % 12 + 1;
	if (year < FIRST_YEAR || year > LAST_YEAR) return NOT_FOUND~;
	int last = days_in(year, month);
	return number_of(year, month, day.day < last ? day.day : last);
}

const String[*] MONTHS @private = { "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december" };
const String[*] DAYS @private = { "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday" };

fn int? Reading.name_of(&self, String[] names) // Whole, or its first three letters. From 0
{
	foreach (int i, name : names) if (self.word(name) || self.word(name[:3])) return i;
	return NOT_FOUND~;
}

fn int? Reading.digits(&self, sz least, sz most)
{
	String rest = self.rest();
	int n;
	sz count;
	while (count < rest.len && count <= most && is_digit(rest[count])) n = n * 10 + (int)(rest[count++] - '0');
	if (count < least || count > most) return NOT_FOUND~;
	self.at += count;
	return n;
}

fn int? Reading.written_date(&self) // 2027-03-01 or 1.3.2027
{
	sz at = self.at;
	int? year = self.digits(4, 4);
	if (try year)
	{
		if (!self.take("-")) { self.at = at; return NOT_FOUND~; }
		int? month = self.digits(1, 2);
		bool has_day = @ok(month) && self.take("-");
		int? day = self.digits(1, 2);
		if (!has_day || @catch(day)) { self.at = at; return NOT_FOUND~; }
		return checked(year, month, day);
	}
	int? day = self.digits(1, 2);
	bool has_month = @ok(day) && self.take(".");
	int? month = self.digits(1, 2);
	bool has_year = has_month && @ok(month) && self.take(".");
	int? last = self.digits(4, 4);
	if (!has_year || @catch(last)) { self.at = at; return NOT_FOUND~; }
	return checked(last, month, day);
}

fn int? Reading.date(&self, bool is_past = false) // Without a year it is the next one, or the last one
{
	if (self.word("today") || self.word("now")) return self.today;
	if (self.word("tomorrow")) return self.today + 1;
	if (self.word("yesterday")) return self.today - 1;
	sz at = self.at;
	int? written = self.written_date();
	if (try written) return written;
	self.at = at;
	int? weekday = self.name_of(&DAYS);
	if (try weekday)
	{
		int now = (self.today + 3) % 7; // 1970 began on a Thursday
		if (now < 0) now += 7;
		int ahead = (weekday - now + 7) % 7;
		if (is_past) return self.today - (ahead == 0 ? 7 : 7 - ahead);
		return self.today + (ahead == 0 ? 7 : ahead);
	}
	int? day = self.digits(1, 2);
	int month = self.name_of(&MONTHS)!;
	if (catch day) day = self.digits(1, 2)!;
	sz before = self.at;
	self.take(",");
	int? year = self.digits(4, 4);
	if (try year) return checked(year, month + 1, day);
	self.at = before;
	int this_year = day_of(self.today).year;
	int found = checked(this_year, month + 1, day)!;
	if (!is_past && found < self.today) return checked(this_year + 1, month + 1, day);
	if (is_past && found > self.today) return checked(this_year - 1, month + 1, day);
	return found;
}

fn int? Reading.later(&self, int from, int sign) // 3 weeks later than a day. A number alone means days
{
	int count = self.digits(1, 5)!;
	if (self.word("weeks") || self.word("week") || self.word("w")) return from + sign * count * 7;
	if (self.word("months") || self.word("month")) return add_months(from, sign * count);
	if (self.word("years") || self.word("year") || self.word("y")) return add_months(from, sign * count * 12);
	if (self.word("days") || self.word("day") || self.word("d") || self.is_done() || self.has("+") || self.has("-")) return from + sign * count;
	return NOT_FOUND~;
}

fn Solution? Reading.dates(&self)
{
	if (self.word("days"))
	{
		if (self.word("until") || self.word("till") || self.word("to")) return self.between(self.today, self.date()!);
		if (self.word("since")) return self.between(self.date(is_past: true)!, self.today);
		if (!self.word("from") && !self.word("between")) return NOT_FOUND~;
		int from = self.date()!;
		if (!self.word("to") && !self.word("and") && !self.word("until")) return NOT_FOUND~;
		return self.between(from, self.date()!);
	}
	if (self.word("in")) return self.on(self.later(self.today, 1)!);
	sz at = self.at;
	int? day = self.date();
	if (catch day) // 3 weeks ago, 10 days before 24 dec
	{
		self.at = at;
		(void)self.later(self.today, 1)!; // Only to see how long it is
		if (self.word("ago")) return self.again(at, self.today, -1);
		bool is_before = self.word("before");
		if (!is_before && !self.word("after") && !self.word("from")) return NOT_FOUND~;
		return self.again(at, self.date()!, is_before ? -1 : 1);
	}
	bool is_changed;
	while (!self.is_done())
	{
		bool is_minus = self.take("-") || self.take("−");
		if (!is_minus && !self.take("+")) return NOT_FOUND~;
		sz here = self.at;
		if (is_minus && !is_changed)
		{
			int? other = self.date();
			if (try other) return self.between(other, day);
			self.at = here;
		}
		day = self.later(day, is_minus ? -1 : 1)!;
		is_changed = true;
	}
	return is_changed ? self.on(day) : NOT_FOUND~;
}

fn Solution? Reading.again(&self, sz at, int from, int sign) // Reads how long it is once more, now that it is known from when
{
	if (!self.is_done()) return NOT_FOUND~;
	self.at = at;
	int day = self.later(from, sign)!;
	self.at = self.text.len;
	return self.on(day);
}

fn Solution? Reading.between(&self, int from, int to)
{
	if (!self.is_done()) return NOT_FOUND~;
	return { .number = (double)(to - from), .unit = "days" };
}

fn Solution? Reading.on(&self, int day)
{
	if (!self.is_done() || day < number_of(FIRST_YEAR, 1, 1) || day > number_of(LAST_YEAR, 12, 31)) return NOT_FOUND~;
	return { .is_date = true, .day = day };
}

// ---- Writing

// A number and its unit. Temporary. Twelve digits hide what computers get wrong in the last ones; eight are enough for units
fn String write(Solution* answer, Marks marks, bool is_grouped)
{
	double n = answer.number;
	bool is_minus = n < 0;
	if (is_minus) n = -n;
	bool has_unit = answer.unit.len > 0;
	int most = has_unit ? 8 : 12;
	bool is_whole = n == math::floor(n) && n < 1e15;
	int exponent = n == 0 ? 0 : (int)math::floor(math::log10(n));
	bool is_far = n != 0 && (n >= 1e15 || n < 1e-6);
	if (is_far) n /= math::pow(10.0, (double)exponent);
	int places = is_whole ? 0 : most - 1 - (is_far ? 0 : exponent);
	if (places < 0) places = 0;
	String digits = string::tformat("%.*f", places, n);
	sz dot = digits.len;
	foreach (i, c : digits) if (c == '.') dot = i;
	sz end = digits.len;
	if (dot < end)
	{
		while (digits[end - 1] == '0') end--;
		if (digits[end - 1] == '.') end--;
	}
	DString out;
	out.tinit();
	bool is_zero = digits[:end] == "0";
	if (is_minus && !is_zero) out.append_char('-');
	foreach (i, c : digits[:dot])
	{
		if (is_grouped && i > 0 && (dot - i) % 3 == 0) out.append_string(marks.group);
		out.append_char(c);
	}
	if (end > dot)
	{
		out.append_string(marks.decimal);
		out.append_string(digits[dot + 1:end - dot - 1]);
	}
	if (is_far) out.appendf("e%d", exponent);
	if (!has_unit) return out.str_view();
	String unit = answer.unit;
	bool is_word = unit == "days" || unit == "weeks" || unit == "years" || unit == "cups" || unit == "acres";
	if (is_word && digits[:end] == "1" && !is_far) unit = unit[:unit.len - 1];
	if (unit != "°") out.append_char(' ');
	out.append_string(unit);
	return out.str_view();
}