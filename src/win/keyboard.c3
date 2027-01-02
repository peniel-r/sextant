// CapsLock shortcuts, recording new ones, and keywords of snippets. Windows shows us every key for that, so it has a
// thread of its own: if the window is busy, typing in other programs does not wait. The thread is only there while it is
// needed.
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

const sz MOST_KEYWORDS @private = 200;
struct Keyword @private { char[32] letters; sz length; }

extern fn int letter_of(uint key, uint scan, char* state, Char16* out, int size, uint flags, void* layout) @cname("ToUnicodeEx") @private;
extern fn void* layout_of(uint thread) @cname("GetKeyboardLayout") @private;
extern fn uint thread_of(Window window, uint* process) @cname("GetWindowThreadProcessId") @private;
extern fn short toggle_state(int key) @cname("GetKeyState") @private;

struct Watch @private
{
	Mutex lock; // For what follows
	Keyboard keyboard;
	Typing typing;
	Window typed_into;
	Keyword[MOST_KEYWORDS] keywords;
	sz keyword_count;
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
// A keyword that was typed becomes WM_EXPAND
fn bool watch_keys(Window window, Shortcut[] shortcuts, bool is_recording, String[] keywords)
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
	watch.keyword_count = keywords.len < MOST_KEYWORDS ? keywords.len : MOST_KEYWORDS;
	bool has_keyword = false;
	foreach (i, keyword : keywords[:watch.keyword_count])
	{
		Keyword* to = &watch.keywords[i];
		to.length = keyword.len <= to.letters.len ? keyword.len : 0;
		foreach (j, c : keyword[:to.length]) to.letters[j] = c;
		if (to.length > 0) has_keyword = true;
	}
	watch.typing.clear();
	watch.lock.unlock();
	bool is_needed = watch.count > 0 || is_recording || has_keyword;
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
	sz typed = verdict == PASS && is_key_down && !watch.keyboard.is_recording ? typed_keyword(event, &held) : -1;
	if (typed >= 0) watch.keyboard.swallow(event.key, true);
	watch.lock.unlock();
	if (typed >= 0)
	{
		win32::postMessageW(window, WM_EXPAND, (Win32_WPARAM)typed, 0);
		return 1;
	}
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

fn sz typed_keyword(KeyEvent* event, Shortcut* held) @private // Which one is complete with this key. -1: none
{
	if (watch.keyword_count == 0 || keys::is_modifier(event.key)) return -1;
	Window front = front_window();
	bool was_clicked; // Since the last key, so the caret may be elsewhere
	foreach (button : (int[]) { 1, 2 }) if (key_state(button) != 0) was_clicked = true;
	if (was_clicked || front != watch.typed_into) watch.typing.clear();
	watch.typed_into = front;
	const uint BACKSPACE_KEY = 0x08;
	if (event.key == BACKSPACE_KEY && !held.control)
	{
		watch.typing.remove_last();
		return -1;
	}
	bool is_command = (held.control != held.alt) || held.windows; // Both together are AltGr
	Char16[8] letters;
	int count;
	if (!is_command && front != watch.window)
	{
		char[256] state;
		if (held.shift) state[0x10] = 0x80;
		if (held.control) state[0x11] = 0x80;
		if (held.alt) state[0x12] = 0x80;
		if (toggle_state(0x14) & 1) state[0x14] = 1;
		const uint LEAVE_DEAD_KEYS_ALONE = 4;
		count = letter_of(event.key, event.scan, &state, &letters, letters.len, LEAVE_DEAD_KEYS_ALONE, layout_of(thread_of(front, null)));
	}
	if (count <= 0 || letters[0] < ' ')
	{
		if (count >= 0) watch.typing.clear(); // Enter, an arrow or a command: the caret may be elsewhere
		return -1;
	}
	foreach (unit : letters[:count]) watch.typing.add_unit(unit);
	foreach (i, &keyword : watch.keywords[:watch.keyword_count])
	{
		if (!watch.typing.ends_with((String)keyword.letters[:keyword.length])) continue;
		watch.typing.clear();
		return i;
	}
	return -1;
}

fn void press_paste() // Ctrl+V, whatever is still held down
{
	const uint KEYBOARD = 1;
	const uint UP = 2;
	Input[14] inputs;
	uint count;
	foreach (ushort key : (ushort[]) { 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0x5B, 0x5C })
	{
		if (is_held(key)) inputs[count++] = { .type = KEYBOARD, .key = key, .flags = UP, .tag = OURS };
	}
	const ushort CONTROL_KEY = 0x11;
	inputs[count++] = { .type = KEYBOARD, .key = CONTROL_KEY, .tag = OURS };
	inputs[count++] = { .type = KEYBOARD, .key = 'V', .tag = OURS };
	inputs[count++] = { .type = KEYBOARD, .key = 'V', .flags = UP, .tag = OURS };
	inputs[count++] = { .type = KEYBOARD, .key = CONTROL_KEY, .flags = UP, .tag = OURS };
	send_input(count, &inputs, Input::size);
}

fn void go_left(sz times) // With the arrow key
{
	const uint KEYBOARD = 1;
	const uint ARROW = 1; // And not the 4 of the number pad
	const uint UP = 2;
	const ushort LEFT_KEY = 0x25;
	Input[2] inputs = { { .type = KEYBOARD, .key = LEFT_KEY, .flags = ARROW, .tag = OURS }, { .type = KEYBOARD, .key = LEFT_KEY, .flags = ARROW | UP, .tag = OURS } };
	for (sz i = 0; i < times; i++) send_input(2, &inputs, Input::size);
}

fn void tap(ushort key) // Down and up
{
	const uint KEYBOARD = 1;
	const uint UP = 2;
	Input[2] inputs = { { .type = KEYBOARD, .key = key, .tag = OURS }, { .type = KEYBOARD, .key = key, .flags = UP, .tag = OURS } };
	send_input(2, &inputs, Input::size);
}