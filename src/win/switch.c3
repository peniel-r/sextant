// Finds the window of an app and brings it to the front.
module sextant::shell;
import sextant::query, sextant::shortcuts, sextant::win, std::os::win32;

struct PropertyKey @private { Win32_GUID set; uint id; }
struct Variant @private { ushort type; ushort[3] reserved; void* value; void* more; }

extern fn int store_of_window(win::Window window, Win32_GUID* id, void** out) @cname("SHGetPropertyStoreForWindow") @private;
extern fn int clear_variant(Variant* value) @cname("PropVariantClear") @private;
extern fn Win32_BOOL enum_windows(void* callback, void* data) @cname("EnumWindows") @private;
extern fn uint process_of(win::Window window, uint* process) @cname("GetWindowThreadProcessId") @private;
extern fn void* open_process(uint rights, Win32_BOOL inherits, uint id) @cname("OpenProcess") @private;
extern fn Win32_BOOL close_handle(void* handle) @cname("CloseHandle") @private;
extern fn Win32_BOOL program_of(void* process, uint flags, Char16* path, uint* size) @cname("QueryFullProcessImageNameW") @private;
extern fn int app_of(void* process, uint* size, Char16* id) @cname("GetApplicationUserModelId") @private;
extern fn uint final_path(void* file, Char16* path, uint size, uint flags) @cname("GetFinalPathNameByHandleW") @private;
extern fn int window_attribute(win::Window window, uint attribute, void* value, uint size) @cname("DwmGetWindowAttribute") @private;
extern fn sz window_long(win::Window window, int index) @cname("GetWindowLongPtrW") @private;
extern fn win::Window related_window(win::Window window, uint relation) @cname("GetWindow") @private;
extern fn win::Window front_window() @cname("GetForegroundWindow") @private;
extern fn Win32_BOOL is_minimized(win::Window window) @cname("IsIconic") @private;
extern fn Win32_BOOL show_soon(win::Window window, int how) @cname("ShowWindowAsync") @private;

const Win32_GUID ID_STORE @private = { 0x886d8eeb, 0x8cf2, 0x4446, x"8d02cdba1dbdcf99" };
const Win32_GUID ID_ITEM2 @private = { 0x7e9fb0d3, 0x919f, 0x4307, x"ab2e9b1860310c93" };
const PropertyKey APP_ID @private = { { 0x9F4C2855, 0x9F79, 0x4B39, x"A8D0E1D42DE1D5F3" }, 5 };
const PropertyKey HOST @private = { { 0x9F4C2855, 0x9F79, 0x4B39, x"A8D0E1D42DE1D5F3" }, 14 };
const PropertyKey TARGET @private = { { 0xB9B4B3FC, 0x2B51, 0x4A42, x"B5D8324146AFCF25" }, 2 };

alias GetValue @private = fn int(void*, PropertyKey*, Variant*);
alias GetNumber @private = fn int(void*, PropertyKey*, uint*);
alias GetText @private = fn int(void*, PropertyKey*, Char16**);

struct Search @private
{
	String app;
	String path;
	win::Window first; // The uppermost one
	win::Window last;
}

// Brings the uppermost window of the app to the front. If it is there already, the next one. False if it has none
fn bool focus_app(String app) => @pool()
{
	Search search = { .app = app, .path = path_of_app(app) };
	enum_windows(&on_window, &search);
	if (!search.first) return false;
	bring_to_front(search.first == front_window() ? search.last : search.first);
	return true;
}

fn void bring_to_front(win::Window window)
{
	const int RESTORE = 9;
	if (is_minimized(window)) show_soon(window, RESTORE);
	if (win32::setForegroundWindow(window) && front_window() == window) return;
	win::tap(win::WITHOUT_MEANING); // Windows allows it after input of our own
	win32::setForegroundWindow(window);
}

fn Win32_BOOL on_window(win::Window window, void* data) @private => @pool()
{
	Search* search = data;
	if (!is_for_people(window)) return 1;
	uint id;
	process_of(window, &id);
	const uint LIMITED = 0x1000;
	void* process = open_process(LIMITED, 0, id);
	defer if (process) close_handle(process);
	String app = id_of_window(window);
	Char16[1024] text;
	uint size = text.len;
	if (app.len == 0 && process && app_of(process, &size, &text) == 0) app = string::tfrom_wstring((WString)&text) ?? "";
	String path;
	size = text.len;
	if (search.path.len > 0 && process && program_of(process, 0, &text, &size)) path = real_path((WString)&text);
	if (!shortcuts::is_window_of(search.app, search.path, app, path)) return 1;
	if (!search.first) search.first = window;
	search.last = window;
	return 1;
}

fn bool is_for_people(win::Window window) @private // Would be in the taskbar
{
	const uint OWNER = 4;
	const int MORE_STYLES = -20;
	const sz TOOL = 0x80;
	const sz IN_TASKBAR = 0x40000;
	if (!win32::isWindowVisible(window) || related_window(window, OWNER)) return false;
	sz styles = window_long(window, MORE_STYLES);
	if (styles & TOOL != 0 && styles & IN_TASKBAR == 0) return false;
	uint is_cloaked; // Such as apps of the Store that sleep
	window_attribute(window, 14, &is_cloaked, 4);
	return is_cloaked == 0;
}

fn String id_of_window(win::Window window) @private // Temporary. Empty if the program does not say it
{
	void* store;
	if (store_of_window(window, &&ID_STORE, &store) < 0) return "";
	defer release(store);
	Variant value;
	if (call(store, 5, GetValue, &&APP_ID, &value) < 0) return "";
	defer clear_variant(&value);
	const ushort TEXT = 31;
	return value.type == TEXT && value.value ? (string::tfrom_wstring((WString)value.value) ?? "") : "";
}

fn String program_of_app(String app) // Temporary. As people write it. Empty for apps of the Store, and for what is no file
{
	String path = query::plain_path(path_of_app(app));
	return path.len > 0 && exists(path) ? path : "";
}

fn uint host_of_app(String app) => @pool() // 0: a program, 1: an app of the Store, 2: a program in a package
{
	void* item;
	WString? name = place_of_app(app).to_temp_wstring();
	if (catch name) return 0;
	if (item_from_name(name, null, &&ID_ITEM2, &item) < 0) return 0;
	defer release(item);
	uint host;
	return call(item, 18, GetNumber, &&HOST, &host) < 0 ? 0 : host;
}

fn String path_of_app(String app) @private // Temporary. Empty for apps of the Store
{
	void* item;
	WString? name = string::tformat(`shell:AppsFolder\%s`, app).to_temp_wstring();
	if (catch name) return "";
	if (item_from_name(name, null, &&ID_ITEM2, &item) < 0) return "";
	defer release(item);
	Char16* path;
	if (call(item, 17, GetText, &&TARGET, &path) < 0) return "";
	defer co_task_free(path);
	return real_path((WString)path);
}

fn String real_path(WString path) @private // Temporary. Scoop, for example, starts programs through a link to a folder
{
	const uint EVERYONE_MAY = 7;
	const uint EXISTING = 3;
	Win32_HANDLE file = win32::createFileW(path, 0, EVERYONE_MAY, null, EXISTING, 0, null);
	if (file == win32::INVALID_HANDLE_VALUE) return string::tfrom_wstring(path) ?? "";
	defer win32::closeHandle(file);
	Char16[1024] real;
	uint length = final_path(file, &real, real.len, 0);
	if (length == 0 || length >= real.len) return string::tfrom_wstring(path) ?? "";
	return string::tfrom_wstring((WString)&real) ?? "";
}