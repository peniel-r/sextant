// What Sextant needs from Windows, apart from drawing and the shell.
module sextant::win;
import sextant::keys, sextant::look, std::os::win32;

alias Window = Win32_HWND;

struct ContrastTheme @private { uint size; uint flags; Char16* name; }
struct Margins @private { int left; int right; int top; int bottom; }

extern fn Win32_BOOL parameters_info(uint action, uint size, void* value, uint flags) @cname("SystemParametersInfoW") @private;
extern fn uint system_color(int index) @cname("GetSysColor") @private;
extern fn int extend_frame(Window window, Margins* margins) @cname("DwmExtendFrameIntoClientArea") @private;
extern fn int set_attribute(Window window, uint attribute, void* value, uint size) @cname("DwmSetWindowAttribute") @private;
extern fn Win32_LRESULT send_message(Window window, uint message, Win32_WPARAM w, Win32_LPARAM l) @cname("SendMessageW") @private;
extern fn int dwm_flush() @cname("DwmFlush") @private;
extern fn Win32_BOOL query_counter(long* value) @cname("QueryPerformanceCounter") @private;
extern fn Win32_BOOL query_frequency(long* value) @cname("QueryPerformanceFrequency") @private;
extern fn void co_task_free(void* memory) @cname("CoTaskMemFree") @private;
extern fn Win32_BOOL notify_icon(uint message, NotifyIcon* data) @cname("Shell_NotifyIconW") @private;
extern fn Win32_BOOL register_hotkey(Window window, int id, uint modifiers, uint key) @cname("RegisterHotKey") @private;
extern fn Win32_BOOL unregister_hotkey(Window window, int id) @cname("UnregisterHotKey") @private;
extern fn void* create_menu() @cname("CreatePopupMenu") @private;
extern fn Win32_BOOL append_menu(void* menu, uint flags, usz id, WString text) @cname("AppendMenuW") @private;
extern fn int track_menu(void* menu, uint flags, int x, int y, int reserved, Window window, void* rect) @cname("TrackPopupMenu") @private;
extern fn Win32_BOOL destroy_menu(void* menu) @cname("DestroyMenu") @private;
extern fn uint module_name(void* library, Char16* path, uint size) @cname("GetModuleFileNameW") @private;
extern fn int set_value(Win32_HKEY key, WString path, WString name, uint type, void* data, uint size) @cname("RegSetKeyValueW") @private;
extern fn int delete_value(Win32_HKEY key, WString path, WString name) @cname("RegDeleteKeyValueW") @private;
extern fn void* named_mutex(void* security, Win32_BOOL owns, WString name) @cname("CreateMutexW") @private;
extern fn uint last_error() @cname("GetLastError") @private;
extern fn Window front_window() @cname("GetForegroundWindow") @private;
extern fn Window find_window(WString type, WString title) @cname("FindWindowW") @private;
extern fn Win32_BOOL allow_front(uint process) @cname("AllowSetForegroundWindow") @private;

const Win32_HKEY CURRENT_USER @private = (Win32_HKEY)(uptr)0x80000001;

fn double seconds() // Since some time, exact
{
	long count;
	long frequency;
	query_counter(&count);
	query_frequency(&frequency);
	return (double)count / (double)frequency;
}

extern fn Win32_BOOL process_times(void* process, ulong* created, ulong* ended, ulong* kernel, ulong* user) @cname("GetProcessTimes") @private;
extern fn void precise_time(ulong* time) @cname("GetSystemTimePreciseAsFileTime") @private;

fn double seconds_since_start() // Of the program
{
	ulong[4] times;
	ulong now;
	process_times((void*)(uptr)-1, &times[0], &times[1], &times[2], &times[3]);
	precise_time(&now);
	return (double)(now - times[0]) / 1e7;
}

fn void wait_for_screen() => dwm_flush();

const ulong SECOND @private = 10_000_000; // Windows counts in 100 ns, since 1601
const long UNTIL_1970 @private = 11644473600;

extern fn Win32_BOOL parts_of_time(ulong* time, SystemTime* parts) @cname("FileTimeToSystemTime") @private;
extern fn Win32_BOOL to_local(void* zone, SystemTime* from, SystemTime* to) @cname("SystemTimeToTzSpecificLocalTime") @private;
extern fn int date_text(void* locale, uint flags, SystemTime* time, void* format, Char16* out, int size, void* calendar) @cname("GetDateFormatEx") @private;
extern fn int time_text(void* locale, uint flags, SystemTime* time, void* format, Char16* out, int size) @cname("GetTimeFormatEx") @private;
struct SystemTime @private { ushort year; ushort month; ushort weekday; ushort day; ushort hour; ushort minute; ushort second; ushort rest; }

fn long now() // Seconds since 1970
{
	ulong time;
	precise_time(&time);
	return (long)(time / SECOND) - UNTIL_1970;
}

fn SystemTime local_time(long at) @private
{
	ulong time = (ulong)(at + UNTIL_1970) * SECOND;
	SystemTime parts;
	SystemTime local;
	parts_of_time(&time, &parts);
	to_local(null, &parts, &local);
	return local;
}

fn String when(long at) // Temporary. As people here write it
{
	SystemTime time = local_time(at);
	SystemTime today = local_time(now());
	Char16[64] text;
	const uint WITHOUT_SECONDS = 2;
	const uint MONTH_AND_DAY = 0x80;
	time_text(null, WITHOUT_SECONDS, &time, null, &text, text.len);
	String clock = string::tfrom_wstring((WString)&text) ?? "";
	if (time.year == today.year && time.month == today.month && time.day == today.day) return string::tformat("today, %s", clock);
	date_text(null, MONTH_AND_DAY, &time, null, &text, text.len, null);
	return string::tformat("%s, %s", string::tfrom_wstring((WString)&text) ?? "", clock);
}

extern fn Win32_BOOL to_file_time(SystemTime* parts, ulong* time) @cname("SystemTimeToFileTime") @private;

fn String date_in(int days, String format) // Temporary. From today. The short one of this PC without a format. Empty if it makes no sense
{
	SystemTime day = local_time(now());
	ulong time;
	if (!to_file_time(&day, &time)) return "";
	time += (ulong)((long)days * 86400 * (long)SECOND);
	if (!parts_of_time(&time, &day)) return "";
	Char16[200] text;
	WString? wide = format.to_temp_wstring();
	if (catch wide) return "";
	if (date_text(null, 0, &day, format.len > 0 ? (void*)wide : null, &text, text.len, null) == 0) return "";
	return string::tfrom_wstring((WString)&text) ?? "";
}

fn int today() // Since 1970, as it is here
{
	SystemTime day = local_time(now());
	ulong time;
	if (!to_file_time(&day, &time)) return 0;
	return (int)((long)(time / (86400 * SECOND)) - DAYS_BEFORE_1970);
}

const int DAYS_BEFORE_1970 @private = 134774; // Since 1601

fn String date_of(int day, bool is_long) // Temporary. As this PC writes dates
{
	const uint SHORT = 1;
	const uint LONG = 2;
	ulong time = (ulong)((long)day + DAYS_BEFORE_1970) * 86400 * SECOND;
	SystemTime parts;
	Char16[200] text;
	if (!parts_of_time(&time, &parts) || date_text(null, is_long ? LONG : SHORT, &parts, null, &text, text.len, null) == 0) return "";
	return string::tfrom_wstring((WString)&text) ?? "";
}

extern fn int locale_text(void* locale, uint what, Char16* out, int size) @cname("GetLocaleInfoEx") @private;

fn String mark_of_numbers(bool is_decimal) // Temporary. The point of 1,234.5, or its comma
{
	const uint DECIMAL = 0xE;
	const uint GROUP = 0xF;
	Char16[16] text;
	if (locale_text(null, is_decimal ? DECIMAL : GROUP, &text, text.len) == 0) return is_decimal ? "." : ",";
	return string::tfrom_wstring((WString)&text) ?? "";
}

fn String time_now(String format) // Temporary, as above
{
	const uint WITHOUT_SECONDS = 2;
	SystemTime time = local_time(now());
	Char16[200] text;
	WString? wide = format.to_temp_wstring();
	if (catch wide) return "";
	if (time_text(null, format.len > 0 ? 0 : WITHOUT_SECONDS, &time, format.len > 0 ? (void*)wide : null, &text, text.len) == 0) return "";
	return string::tfrom_wstring((WString)&text) ?? "";
}

// ---- How the user has set up Windows

struct Look
{
	Palette palette;
	Palette solid; // The same for what lies on something opaque: fields, messages and questions
	bool is_animated;
	Glass glass;
	float text_scale;
}

fn bool Look.is_same(&self, Look* other)
{
	return self.is_animated == other.is_animated && self.text_scale == other.text_scale
		&& self.glass.backdrop == other.glass.backdrop && self.glass.bars == other.glass.bars && self.glass.body == other.glass.body
		&& self.palette.is_same(&other.palette) && self.solid.is_same(&other.solid);
}

fn uint read_number(String key, String name, uint otherwise) @private => @pool()
{
	uint value;
	uint size = 4;
	const uint AS_NUMBER = 0x10;
	WString wide_key = key.to_temp_wstring()!!;
	return win32::regGetValueW(CURRENT_USER, wide_key, name.to_temp_wstring()!!, AS_NUMBER, null, &value, &size) == 0 ? value : otherwise;
}

fn uint from_bgr(uint color) @private => 0xFF000000 | (color & 0xFF) << 16 | (color & 0xFF00) | (color >> 16 & 0xFF);

// --look light,accent=FFE600,scale=1.5 tries another setting of Windows without changing it. For tests
String pretended;

fn String pretend(String name) @private // The value of one of them, or its own name if it has none, or empty
{
	foreach (part : pretended.tsplit(","))
	{
		if (part == name) return part;
		if (part.starts_with(name) && part.len > name.len && part[name.len] == '=') return part[name.len + 1..];
	}
	return "";
}

fn float pretended_scale() => @pool()
{
	return (float)(pretend("scale").to_double() ?? 0);
}

fn Look look_now(Taste* taste) => @pool()
{
	const String PERSONALIZE = `Software\Microsoft\Windows\CurrentVersion\Themes\Personalize`;
	bool is_translucent = read_number(PERSONALIZE, "EnableTransparency", 1) != 0;
	if (pretend("opaque").len > 0) is_translucent = false;
	Look look = { .is_animated = true, .glass = is_translucent ? look::glass_for(taste) : look::NO_GLASS };
	Win32_BOOL animates = 1;
	if (parameters_info(0x1042, 0, &animates, 0)) look.is_animated = animates != 0;
	look.text_scale = (float)read_number(`Software\Microsoft\Accessibility`, "TextScaleFactor", 100) / 100;
	if (look.text_scale < 1 || look.text_scale > 2.25f) look.text_scale = 1;

	if (pretend("still").len > 0) look.is_animated = false;

	ContrastTheme theme = { .size = ContrastTheme::size };
	bool is_pretended = pretend("contrast").len > 0;
	if (is_pretended || (parameters_info(0x42, theme.size, &theme, 0) && theme.flags & 1))
	{
		uint background = is_pretended ? 0xFF2D3236 : from_bgr(system_color(5)); // As "Dusk"
		uint text = is_pretended ? 0xFFFFFFFF : from_bgr(system_color(8));
		uint chosen = is_pretended ? 0xFFA1BFDE : from_bgr(system_color(13));
		uint on_chosen = is_pretended ? 0xFF212D3B : from_bgr(system_color(14));
		look.is_animated = false;
		look.glass = look::NO_GLASS;
		look.palette = {
			.is_contrast = true, .is_dark = look::luminance(background) < 0.2f,
			.pastel = background, .well = background, .field = background, .frost = background, .text = text, .muted = text,
			.hairline = text, .accent = chosen, .on_accent = on_chosen, .icon = text, .negative = text,
			.ink = text
		};
		look.solid = look.palette;
		return look;
	}
	bool is_dark = read_number(PERSONALIZE, "AppsUseLightTheme", 1) == 0;
	if (pretend("light").len > 0) is_dark = false;
	if (pretend("dark").len > 0) is_dark = true;
	uint accent = from_bgr(read_number(`Software\Microsoft\Windows\DWM`, "AccentColor", 0xFFD47800));
	String other = pretend("accent");
	if (other.len > 0) accent = (uint)(other.to_uint(16) ?? 0) | 0xFF000000;
	look.solid = look::palette_for(taste.theme, accent, is_dark);
	look.palette = look.solid.with_text(taste.text, &look.glass);
	return look;
}

struct Accent @private { int state; int flags; uint color; int animation; }
struct Attribute @private { uint kind; void* data; usz size; }
alias SetComposition @private = fn Win32_BOOL(Window window, Attribute* attribute);

fn bool set_glass(Window window, bool is_on) @private => @pool() // Blurs without a tint. Windows has no documented way. False if this one is gone
{
	SetComposition set = (SetComposition)win32::getProcAddress(win32::getModuleHandleW("user32.dll".to_temp_wstring()!!), "SetWindowCompositionAttribute");
	const uint ACCENT_POLICY = 19;
	const int BLUR_BEHIND = 3;
	Accent accent = { .state = is_on ? BLUR_BEHIND : 0 };
	return set && set(window, &&(Attribute) { ACCENT_POLICY, &accent, Accent::size }) != 0;
}

Backdrop backdrop_now @private;

fn void set_backdrop(Window window, Look* look) // As in backdrop.c of Brim
{
	Backdrop kind = look.glass.backdrop;
	Backdrop before = backdrop_now;
	backdrop_now = kind;
	if (before == GLASS && kind != GLASS) set_glass(window, false);
	if (kind == GLASS && !set_glass(window, true)) kind = ACRYLIC;
	int none = 1;
	int type = kind == ACRYLIC ? 3 : kind == MICA ? 2 : kind == MICA_ALT ? 4 : none;
	bool is_typed = type != none;
	Win32_BOOL is_dark = look.palette.is_dark ? 1 : 0;
	int round = 2;
	int small = 3;
	Margins all = { -1, -1, -1, -1 };
	Margins nothing;
	if (is_typed && before != kind) set_attribute(window, 38, &none, 4); // From one to another only over nothing
	extend_frame(window, is_typed ? &all : &nothing);
	set_attribute(window, 20, &is_dark, 4);
	set_attribute(window, 33, is_typed ? &small : &round, 4);
	set_attribute(window, 38, &type, 4);
	if (!is_typed) return;
	// Windows only begins to draw it when the corners change after this. Found out for Brim
	send_message(window, WM_NCACTIVATE, 1, 0);
	dwm_flush();
	set_attribute(window, 33, &round, 4);
}

// ---- The program

fn String app_data() => known_folder({ 0x3EB685DB, 0x65F9, 0x4CF6, x"A03AE3EF65729F3D" }); // Temporary
fn String windows_folder() => known_folder({ 0xF38BF404, 0x1D43, 0x42F2, x"930567DE0B28FC23" }); // Temporary
fn String local_app_data() => known_folder({ 0xF1B32785, 0x6FBA, 0x4FCF, x"9D557B8E7F157091" }); // Stays on this PC

fn String known_folder(Win32_KNOWNFOLDERID id) @private
{
	Win32_PWSTR path;
	defer co_task_free(path);
	if (win32::shGetKnownFolderPath(&id, 0, null, &path) != 0) return ".";
	return string::tfrom_wstring((WString)path) ?? ".";
}

fn bool is_first() => @pool() // Otherwise the one that runs already is asked to open
{
	const uint EXISTS = 183;
	named_mutex(null, 0, `Local\Sextant`.to_temp_wstring()!!); // Windows closes it with the program
	if (last_error() != EXISTS) return true;
	Window other = find_window("Sextant".to_temp_wstring()!!, null);
	if (other)
	{
		allow_front(0xFFFFFFFF);
		win32::postMessageW(other, WM_OPEN, 0, 0);
	}
	return false;
}

const String RUN @private = `Software\Microsoft\Windows\CurrentVersion\Run`;

fn sz own_path(Char16[] path) @private // With quotes. Returns its length without the 0 at the end. 0: it does not fit
{
	uint length = module_name(null, &path[1], (uint)path.len - 3);
	if (length == 0 || (sz)length >= path.len - 3) return 0;
	path[0] = '"';
	path[length + 1] = '"';
	path[length + 2] = 0;
	return (sz)length + 2;
}

fn String program_folder() // Temporary. Empty if it is not known
{
	Char16[1024] path;
	uint length = module_name(null, &path, path.len);
	if (length == 0 || (sz)length >= path.len) return "";
	while (length > 0 && path[length - 1] != '\\') length--;
	path[length > 0 ? length - 1 : 0] = 0;
	return string::tfrom_wstring((WString)&path) ?? "";
}

fn bool starts_with_windows() => @pool() // This program. A copy of it somewhere else does not count
{
	Char16[1024] told;
	Char16[1024] own;
	uint size = 2048;
	const uint AS_TEXT = 2;
	if (win32::regGetValueW(CURRENT_USER, RUN.to_temp_wstring()!!, "Sextant".to_temp_wstring()!!, AS_TEXT, null, &told, &size) != 0) return false;
	if (own_path(&own) == 0) return false;
	String a = string::tfrom_wstring((WString)&told) ?? "";
	String b = string::tfrom_wstring((WString)&own) ?? "-";
	return a.to_lower_tcopy() == b.to_lower_tcopy();
}

fn void set_starts_with_windows(bool does) => @pool()
{
	WString path = RUN.to_temp_wstring()!!;
	WString name = "Sextant".to_temp_wstring()!!;
	if (!does)
	{
		delete_value(CURRENT_USER, path, name);
		return;
	}
	Char16[1024] program;
	sz length = own_path(&program);
	if (length > 0) set_value(CURRENT_USER, path, name, 1, &program, (uint)(length + 1) * 2);
}

fn bool take_shortcut(Window window, int id, Shortcut shortcut) // False if another program has it
{
	const uint ONCE = 0x4000; // Not again while it is held down
	uint modifiers = (shortcut.alt ? 1 : 0) | (shortcut.control ? 2 : 0) | (shortcut.shift ? 4 : 0) | (shortcut.windows ? 8 : 0);
	unregister_hotkey(window, id);
	return register_hotkey(window, id, modifiers | ONCE, shortcut.key) != 0;
}

fn Window front() => front_window();

fn void leave_shortcut(Window window, int id) => unregister_hotkey(window, id);

// ---- The clipboard

const uint UNICODE_TEXT @private = 13;

fn String paste(Window window) // Temporary
{
	if (!win32::openClipboard(window)) return "";
	defer win32::closeClipboard();
	void* data = win32::getClipboardData(UNICODE_TEXT);
	if (!data) return "";
	void* text = win32::globalLock(data);
	if (!text) return "";
	defer win32::globalUnlock(data);
	return string::tfrom_wstring((WString)text) ?? "";
}

fn void copy(Window window, String text) => @pool()
{
	Char16[]? wide = text.to_temp_utf16();
	if (catch wide) return;
	if (text.len == 0 || !win32::openClipboard(window)) return;
	defer win32::closeClipboard();
	win32::emptyClipboard();
	void* data = win32::globalAlloc(2, (usz)(wide.len + 1) * 2);
	if (!data) return;
	Char16* to = win32::globalLock(data);
	mem::copy(to, wide.ptr, wide.len * 2);
	to[wide.len] = 0;
	win32::globalUnlock(data);
	if (!win32::setClipboardData(UNICODE_TEXT, data)) win32::globalFree(data);
}

// ---- The tray

struct NotifyIcon @private
{
	uint size; Window window; uint id; uint flags; uint message; void* icon; Char16[128] tip; uint state; uint state_mask;
	Char16[256] text; uint version; Char16[64] title; uint info_flags; char[16] guid; void* balloon;
}

fn void put_text(Char16[] field, String text) @private => @pool()
{
	Char16[]? wide = text.to_temp_utf16();
	if (catch wide) return;
	sz length = wide.len < field.len ? wide.len : field.len - 1;
	foreach (i, c : wide[:length]) field[i] = c;
	field[length] = 0;
}

fn NotifyIcon tray_icon(Window window) @private
{
	NotifyIcon icon = { .size = NotifyIcon::size, .window = window, .id = 1, .flags = 1 | 2 | 4, .message = WM_TRAY,
	                    .icon = win32::loadIconW(win32::getModuleHandleW(null), (WString)(uptr)1) };
	put_text(&icon.tip, "Sextant");
	return icon;
}

fn void show_tray(Window window) => notify_icon(0, &&tray_icon(window));
fn void hide_tray(Window window) => notify_icon(2, &&tray_icon(window));

fn void notify(Window window, String text) // Next to the icon in the tray
{
	NotifyIcon icon = tray_icon(window);
	icon.flags |= 0x10;
	icon.info_flags = 4 | 0x80;
	put_text(&icon.title, "Sextant");
	put_text(&icon.text, text);
	notify_icon(1, &icon);
}

enum Choice { NOTHING, OPEN, SETTINGS, START_WITH_WINDOWS, EXIT }

fn Choice ask_tray(Window window) => @pool() // A menu of Windows (W8)
{
	void* menu = create_menu();
	defer destroy_menu(menu);
	append_menu(menu, 0, (usz)Choice.OPEN.ordinal, "Open".to_temp_wstring()!!);
	append_menu(menu, 0, (usz)Choice.SETTINGS.ordinal, "Settings".to_temp_wstring()!!);
	append_menu(menu, starts_with_windows() ? 8 : 0, (usz)Choice.START_WITH_WINDOWS.ordinal, "Start with Windows".to_temp_wstring()!!);
	append_menu(menu, 0x800, 0, null);
	append_menu(menu, 0, (usz)Choice.EXIT.ordinal, "Exit".to_temp_wstring()!!);
	Win32_POINT at;
	win32::getCursorPos(&at);
	win32::setForegroundWindow(window); // Or the menu would stay when the user clicks elsewhere
	const uint RETURNS = 0x100;
	const uint RIGHT_BUTTON = 2;
	int choice = track_menu(menu, RETURNS | RIGHT_BUTTON, at.x, at.y, 0, window, null);
	return (Choice)choice;
}

enum Corner : (uint flags) // Of the menu, which is put at a point
{
	TOP_LEFT { 0 },
	TOP_RIGHT { 8 },
	BOTTOM_RIGHT { 8 | 0x20 },
}

// From a menu at this point of the window. -1: none. An empty text is a line between the others, and a key comes after a tab
fn sz choose(Window window, String[] texts, sz now, int x, int y, Corner corner = TOP_RIGHT) => @pool()
{
	void* menu = create_menu();
	defer destroy_menu(menu);
	foreach (i, text : texts) append_menu(menu, text.len == 0 ? 0x800 : i == now ? 8 : 0, (usz)i + 1, text.to_temp_wstring()!!);
	Win32_POINT at = { x, y };
	win32::clientToScreen(window, &at);
	const uint RETURNS = 0x100;
	return (sz)track_menu(menu, RETURNS | corner.flags, at.x, at.y, 0, window, null) - 1;
}
