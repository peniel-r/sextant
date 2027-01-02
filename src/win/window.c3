// The window, its messages, keys and the caret.
module sextant::win;
import sextant::look, std::os::win32;

const uint WM_ACTIVATE = 0x06;
const uint WM_ERASEBKGND = 0x14;
const uint WM_SETTINGCHANGE = 0x1A;
const uint WM_GETOBJECT = 0x3D;
const uint WM_DISPLAYCHANGE = 0x7E;
const uint WM_NCACTIVATE = 0x86;
const uint WM_SYSCOMMAND = 0x112;
const uint WM_LBUTTONDBLCLK = 0x203;
const uint WM_DPICHANGED = 0x2E0;
const uint WM_HOTKEY = 0x312;
const uint WM_THEMECHANGED = 0x31A;
const uint WM_TRAY = 0x8001;  // Our own from here on
const uint WM_OPEN = 0x8002;
const uint WM_APPS = 0x8003;  // The apps were read. l: List{App}*
const uint WM_ICONS = 0x8004; // l: List{Icon}*
const uint WM_SHORTCUT = 0x8005; // One with CapsLock was pressed. w: Shortcut.pack()
const uint WM_RECORDED = 0x8006; // The same, while recording
const uint WM_LOCK = 0x8007;     // CapsLock was pressed alone
const uint WM_FILES = 0x8008;    // Files were found. l: index::Answer*
const uint WM_CLIP = 0x8009;     // The clipboard was read. w: its number, l: Clip* that was saved, or null
const uint WM_PREVIEW = 0x800A;  // l: clipboard::Preview*
const uint WM_NOT_PASTED = 0x800B; // The clipboard could not be had
const uint WM_EXPAND = 0x800C;     // The keyword of a snippet was typed. w: its place in the list
const uint WM_RECYCLED = 0x800D;   // l: shell::Recycled*
const uint WM_NOT_DONE = 0x800E;   // w: the Act that Windows did not do
const uint WM_ELEVATED = 0x800F;   // w: shell::Elevation
const uint WM_CLIPBOARDUPDATE = 0x31D;
const uint WM_CONTEXTMENU = 0x7B;

constset Key : int
{
	BACKSPACE = 0x08,
	TAB = 0x09,
	ENTER = 0x0D,
	SHIFT = 0x10,
	CONTROL = 0x11,
	ESCAPE = 0x1B,
	SPACE = 0x20,
	PAGE_UP = 0x21,
	PAGE_DOWN = 0x22,
	END = 0x23,
	HOME = 0x24,
	LEFT = 0x25,
	UP = 0x26,
	RIGHT = 0x27,
	DOWN = 0x28,
	DELETE = 0x2E,
	LETTER_A = 'A',
	LETTER_C = 'C',
	LETTER_E = 'E',
	LETTER_F = 'F',
	LETTER_K = 'K',
	LETTER_N = 'N',
	LETTER_P = 'P',
	LETTER_V = 'V',
	LETTER_X = 'X',
	LETTER_Z = 'Z',
	COMMA = 0xBC,
}

struct TrackMouse @private { uint size; uint flags; Window window; uint time; }
struct Composition @private { uint style; Win32_POINT at; Win32_RECT area; }

extern fn void* set_capture(Window window) @cname("SetCapture") @private;
extern fn Win32_BOOL release_mouse() @cname("ReleaseCapture") @private;
extern fn Win32_BOOL track_event(TrackMouse* data) @cname("TrackMouseEvent") @private;
extern fn Win32_BOOL validate_rect(Window window, void* rect) @cname("ValidateRect") @private;
extern fn void* monitor_from_point(Win32_POINT at, uint flags) @cname("MonitorFromPoint") @private;
extern fn Win32_BOOL monitor_info(void* monitor, Win32_MONITORINFO* info) @cname("GetMonitorInfoW") @private;
extern fn int monitor_dpi(void* monitor, int type, uint* x, uint* y) @cname("GetDpiForMonitor") @private;
extern fn uint wait_messages(uint count, void** handles, uint milliseconds, uint wake, uint flags) @cname("MsgWaitForMultipleObjectsEx") @private;
extern fn int ole_initialize(void* reserved) @cname("OleInitialize") @private;
extern fn uint window_message(WString name) @cname("RegisterWindowMessageW") @private;
extern fn void* imm_get_context(Window window) @cname("ImmGetContext") @private;
extern fn Win32_BOOL imm_release_context(Window window, void* context) @cname("ImmReleaseContext") @private;
extern fn Win32_BOOL imm_set_composition(void* context, Composition* place) @cname("ImmSetCompositionWindow") @private;

fn void start_com() => ole_initialize(null); // For the shell, for dragging and for screen readers

fn void say(String text) => @pool()
{
	win32::messageBoxW(null, text.to_temp_wstring()!!, "Sextant".to_temp_wstring()!!, 0x10);
}

fn bool ask(String text) => @pool() // Not done unless the user says so: Cancel is chosen at first
{
	const uint OK_OR_CANCEL = 1;
	const uint WARNING = 0x30;
	const uint SECOND_BUTTON = 0x100;
	const uint IN_FRONT = 0x10000 | 0x40000;
	return win32::messageBoxW(null, text.to_temp_wstring()!!, "Sextant".to_temp_wstring()!!, OK_OR_CANCEL | WARNING | SECOND_BUTTON | IN_FRONT) == 1;
}

fn bool is_down(Key key) => win32::getKeyState((int)key) < 0;
fn void capture(Window window) => set_capture(window);
fn void release_capture() => release_mouse();
fn void validate(Window window) => validate_rect(window, null);
fn void track_mouse(Window window) => track_event(&&(TrackMouse) { TrackMouse::size, 2, window, 0 });
fn void make_folder(String path) => @pool() { win32::createDirectoryW(path.to_temp_wstring()!!, null); }
fn uint tray_was_made() => @pool() { return window_message("TaskbarCreated".to_temp_wstring()!!); } // Explorer has started again

fn Window create_window(Win32_WNDPROC on_message, String type_name) => @pool()
{
	Win32_HMODULE instance = win32::getModuleHandleW(null);
	WString name = type_name.to_temp_wstring()!!;
	Win32_WNDCLASSEXW type = {
		.cbSize = Win32_WNDCLASSEXW::size, .style = 8, .lpfnWndProc = on_message, .hInstance = (Win32_HINSTANCE)instance,
		.hIcon = win32::loadIconW((Win32_HINSTANCE)instance, (WString)(uptr)1), .hCursor = win32::loadCursorW(null, (WString)(uptr)32512),
		.lpszClassName = name
	};
	win32::registerClassExW(&type);
	const uint NO_BITMAP = 0x00200000; // The picture comes from DirectComposition
	const uint TOPMOST = 0x8;
	const uint NOT_IN_TASKBAR = 0x80;
	const uint POPUP = 0x80000000;
	return win32::createWindowExW(NO_BITMAP | TOPMOST | NOT_IN_TASKBAR, name, "Sextant".to_temp_wstring()!!, POPUP, 0, 0, 100, 100, null, null, (Win32_HINSTANCE)instance, null);
}

struct Screen // Without the taskbar, in physical pixels
{
	int x;
	int y;
	int width;
	int height;
	float scale;
}

fn Screen screen_of_pointer()
{
	Win32_POINT at;
	win32::getCursorPos(&at);
	void* monitor = monitor_from_point(at, 2);
	Win32_MONITORINFO info = { .cbSize = Win32_MONITORINFO::size };
	monitor_info(monitor, &info);
	uint x = 96;
	uint y = 96;
	monitor_dpi(monitor, 0, &x, &y);
	return { info.rcWork.left, info.rcWork.top, info.rcWork.right - info.rcWork.left, info.rcWork.bottom - info.rcWork.top, (float)x / 96 };
}

fn void place(Window window, int x, int y, int width, int height)
{
	const uint NOT_ACTIVE_NOT_ORDERED = 0x14;
	win32::setWindowPos(window, null, x, y, width, height, NOT_ACTIVE_NOT_ORDERED);
}

fn void show(Window window, bool is_active)
{
	win32::showWindow(window, is_active ? 5 : 4);
	if (is_active) win32::setForegroundWindow(window);
}

fn void hide(Window window) => win32::showWindow(window, 0);

// Handles one message. NOT_FOUND when there is none, false when the program should end
fn bool? next_message()
{
	Win32_MSG message;
	if (!win32::peekMessageW(&message, null, 0, 0, 1)) return NOT_FOUND~;
	if (message.message == win32::WM_QUIT) return false;
	win32::translateMessage(&message);
	win32::dispatchMessage(&message);
	return true;
}

fn void wait() // Sleeps until there is a message. Nothing else ever wakes the program
{
	const uint ALL_INPUT = 0x04FF;
	const uint ALSO_OLD_INPUT = 4;
	wait_messages(0, null, 0xFFFFFFFF, ALL_INPUT, ALSO_OLD_INPUT);
}

fn void place_candidates(Window window, Box caret, float scale) // Where the list of an input method appears
{
	if (caret.height == 0) return;
	void* context = imm_get_context(window);
	if (!context) return;
	Composition place = { .style = 2, .at = { (int)(caret.x * scale), (int)(caret.y * scale) } };
	imm_set_composition(context, &place);
	imm_release_context(window, context);
}
