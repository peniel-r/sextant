// CapsLock shortcuts, and recording new ones. Windows shows us every key for that, so it has a thread of its own: if the
// window is busy, typing in other programs does not wait. The thread is only there while it is needed.
module sextant::win;
import sextant::keys, std::os::win32, std::thread;

struct KeyEvent @private { uint key; uint scan; uint flags; uint time; usz tag; }
struct Input @private { uint type; uint gap; ushort key; ushort scan; uint flags; uint time; usz tag; ulong rest; }

$assert(Input::size == 40);

extern fn void* set_hook(int kind, void* callback, void* library, uint thread) @cname("SetWindowsHookExW") @private;
extern fn Win32_BOOL remove_hook(void* hook) @cname("UnhookWindowsHookEx") @private;
extern fn Win32_LRESULT next_hook(void* hook, int code, Win32_WPARAM w, KeyEvent* event) @cname("CallNextHookEx") @private;
extern fn short key_state(int key) @cname("GetAsyncKeyState") @private;
extern fn uint send_input(uint count, Input* inputs, int size) @cname("SendInput") @private;
extern fn void* create_thread(void* security, usz stack, void* run, void* data, uint flags, uint* id) @cname("CreateThread") @private;
extern fn Win32_BOOL post_to_thread(uint thread, uint message, usz w, sz l) @cname("PostThreadMessageW") @private;
extern fn void* create_event(void* security, Win32_BOOL stays, Win32_BOOL is_set, void* name) @cname("CreateEventW") @private;
extern fn Win32_BOOL set_event(void* event) @cname("SetEvent") @private;
extern fn uint wait_for(void* handle, uint milliseconds) @cname("WaitForSingleObject") @private;
extern fn Win32_BOOL close_handle(void* handle) @cname("CloseHandle") @private;
extern fn int get_message(Win32_MSG* message, Window window, uint first, uint last) @cname("GetMessageW") @private;

const usz OURS @private = 0x5E87A47; // Keys that we send ourselves have this mark
const ushort WITHOUT_MEANING = 0xFF;

struct Watch @private
{
	Mutex lock; // For what follows
	Keyboard keyboard;
	Shortcut[128] shortcuts;
	sz count;
	Window window;
	void* thread;  // Only of the window's thread, as is the rest
	uint thread_id;
	void* is_ready;
	bool can_hook;
	bool is_initialized;
}

Watch watch @private;

// Listens for these CapsLock shortcuts. While recording, every shortcut becomes a message instead. False if Windows refuses
fn bool watch_keys(Window window, Shortcut[] shortcuts, bool is_recording)
{
	if (!watch.is_initialized)
	{
		if (catch watch.lock.init()) return false;
		watch.is_initialized = true;
	}
	watch.lock.lock();
	watch.window = window;
	watch.count = shortcuts.len < watch.shortcuts.len ? shortcuts.len : watch.shortcuts.len;
	foreach (i, shortcut : shortcuts[:watch.count]) watch.shortcuts[i] = shortcut;
	watch.keyboard.is_recording = is_recording;
	watch.lock.unlock();
	bool is_needed = watch.count > 0 || is_recording;
	if (is_needed && !watch.thread) return start_watching();
	if (!is_needed) stop_watching();
	return true;
}

fn bool start_watching() @private
{
	watch.keyboard = { .is_recording = watch.keyboard.is_recording };
	watch.can_hook = false;
	watch.is_ready = create_event(null, 0, 0, null);
	if (!watch.is_ready) return false;
	watch.thread = create_thread(null, 0, &watch_on_thread, null, 0, &watch.thread_id);
	if (watch.thread) wait_for(watch.is_ready, 2000); // From then on it can be told to end
	close_handle(watch.is_ready);
	watch.is_ready = null;
	if (watch.thread && watch.can_hook) return true;
	stop_watching();
	return false;
}

fn void stop_watching()
{
	if (!watch.thread) return;
	post_to_thread(watch.thread_id, win32::WM_QUIT, 0, 0);
	wait_for(watch.thread, 2000);
	close_handle(watch.thread);
	watch.thread = null;
}

fn uint watch_on_thread(void* data) @private
{
	const int LOW_LEVEL_KEYBOARD = 13;
	void* hook = set_hook(LOW_LEVEL_KEYBOARD, &on_any_key, win32::getModuleHandleW(null), 0);
	Win32_MSG message;
	win32::peekMessageW(&message, null, 0, 0, 0); // Makes the queue
	watch.can_hook = hook != null;
	set_event(watch.is_ready);
	if (!hook) return 1;
	while (get_message(&message, null, 0, 0) > 0);
	remove_hook(hook);
	return 0;
}

fn bool is_held(int key) @private => key_state(key) < 0;

fn Win32_LRESULT on_any_key(int code, Win32_WPARAM w, KeyEvent* event) @private
{
	if (code != 0 || event.tag == OURS) return next_hook(null, code, w, event);
	bool is_key_down = w == 0x100 || w == 0x104;
	Shortcut held = { .alt = is_held(0x12), .control = is_held(0x11), .shift = is_held(0x10), .windows = is_held(0x5B) || is_held(0x5C) };
	watch.lock.lock();
	Verdict verdict = watch.keyboard.on_key(event.key, is_key_down, &held, watch.shortcuts[:watch.count]);
	Window window = watch.window;
	watch.lock.unlock();
	switch (verdict)
	{
		case PASS: return next_hook(null, code, w, event);
		case SWALLOW: break;
		case START:
		case RECORD:
			// Windows would think that Alt or Win was pressed alone, and open a menu
			if (held.alt || held.windows) tap(WITHOUT_MEANING);
			win32::postMessageW(window, verdict == START ? WM_SHORTCUT : WM_RECORDED, held.pack(), 0);
		case LOCK: win32::postMessageW(window, WM_LOCK, 0, 0);
	}
	return 1;
}

fn void tap(ushort key) // Down and up
{
	const uint KEYBOARD = 1;
	const uint UP = 2;
	Input[2] inputs = { { .type = KEYBOARD, .key = key, .tag = OURS }, { .type = KEYBOARD, .key = key, .flags = UP, .tag = OURS } };
	send_input(2, &inputs, Input::size);
}