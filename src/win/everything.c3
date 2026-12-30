// Asks Everything for files, if it is running. It answers with a message, so the thread that asks has a window for a moment.
module sextant::index;
import sextant::everything, sextant::files, sextant::query, sextant::win, std::os::win32;

struct CopyData @private { usz kind; uint size; void* data; }
struct Reply @private { Answer* answer; uint kind; bool has_come; }

extern fn sz send_for(win::Window window, uint message, usz w, void* l, uint flags, uint milliseconds, usz* result) @cname("SendMessageTimeoutW") @private;
extern fn uint wait_messages(uint count, void** handles, uint milliseconds, uint wake, uint flags) @cname("MsgWaitForMultipleObjectsEx") @private;
extern fn ulong milliseconds() @cname("GetTickCount64") @private;
extern fn win::Window window_of(WString type, WString title) @cname("FindWindowW") @private;

const uint WM_COPYDATA @private = 0x4A;
const uint GIVE_UP_IF_HUNG @private = 2;
const ulong PATIENCE @private = 2000; // Milliseconds. Then Windows Search is asked
const ulong REST @private = 60_000;   // And Everything not again for so long, or each word would wait

ulong rests_until @private; // There is only one search at a time

tlocal Reply reply @private; // The window belongs to the thread, too

fn win::Window everything_window() @private => @pool() // null if it is not running
{
	win::Window window = window_of("EVERYTHING_TASKBAR_NOTIFICATION".to_temp_wstring()!!, null);
	return window ? window : window_of("EVERYTHING_TASKBAR_NOTIFICATION_(1.5a)".to_temp_wstring()!!, null); // The alpha of 1.5
}

fn bool ask_everything(Answer* answer) @private // False if it is not running, not ready, or does not answer
{
	if (milliseconds() < rests_until) return false;
	win::Window other = everything_window();
	if (!other) return false;
	const uint WM_IPC = 0x400;
	const usz IS_READY = 401;
	usz is_ready;
	if (send_for(other, WM_IPC, IS_READY, null, GIVE_UP_IF_HUNG, 500, &is_ready) == 0) rests_until = milliseconds() + REST;
	if (is_ready == 0) return false;
	win::Window ours = reply_window();
	if (!ours) return false;
	defer win32::destroyWindow(ours);
	reply = { .answer = answer };
	if (!ask_once(other, ours, query::everything(answer.text, false))) return false;
	int good;
	foreach (&hit : answer.hits) if (!query::is_buried(hit.path)) good++;
	if (good < query::MOST) ask_once(other, ours, query::everything(answer.text, true)); // What we have is an answer already
	return true;
}

fn bool ask_once(win::Window other, win::Window ours, String text) @private => @pool()
{
	if (text.len == 0) return false;
	reply.kind++;
	reply.has_come = false;
	char[] question = everything::question((uint)(uptr)ours, reply.kind, text, query::MOST_ASKED);
	CopyData data = { everything::ASK, (uint)question.len, question.ptr };
	ulong end = milliseconds() + PATIENCE;
	usz is_taken;
	if (send_for(other, WM_COPYDATA, (usz)(uptr)ours, &data, GIVE_UP_IF_HUNG, (uint)PATIENCE, &is_taken) == 0) rests_until = milliseconds() + REST;
	if (is_taken == 0) return false;
	while (!reply.has_come)
	{
		Win32_MSG message;
		while (win32::peekMessageW(&message, null, 0, 0, 1)) win32::dispatchMessage(&message);
		ulong now = milliseconds();
		if (reply.has_come || now >= end) break;
		const uint ALL_INPUT = 0x04FF;
		const uint ALSO_OLD_INPUT = 4;
		wait_messages(0, null, (uint)(end - now), ALL_INPUT, ALSO_OLD_INPUT);
	}
	if (!reply.has_come) rests_until = milliseconds() + REST;
	return reply.has_come;
}

fn win::Window reply_window() @private => @pool()
{
	Win32_HINSTANCE instance = (Win32_HINSTANCE)win32::getModuleHandleW(null);
	WString name = "SextantReply".to_temp_wstring()!!;
	Win32_WNDCLASSEXW type = { .cbSize = Win32_WNDCLASSEXW::size, .lpfnWndProc = &on_reply, .hInstance = instance, .lpszClassName = name };
	win32::registerClassExW(&type); // Only the first time
	win::Window only_messages = (win::Window)(uptr)-3;
	return win32::createWindowExW(0, name, name, 0, 0, 0, 0, 0, only_messages, null, instance, null);
}

fn Win32_LRESULT on_reply(win::Window window, Win32_UINT message, Win32_WPARAM w, Win32_LPARAM l) @private => @pool()
{
	if (message != WM_COPYDATA) return win32::defWindowProcW(window, message, w, l);
	CopyData* data = (CopyData*)(uptr)l;
	if (!data || !data.data || data.kind != reply.kind || reply.has_come) return 0;
	char[] all = ((char*)data.data)[:data.size];
	uint count = everything::count(all);
	for (uint i = 0; i < count; i++) @pool()
	{
		Item? item = everything::item(all, i);
		if (catch item) continue;
		Hit hit = { .is_folder = item.is_folder };
		files::set_text(&hit.path, item.path);
		reply.answer.hits.push(hit);
	};
	reply.has_come = true;
	return 1;
}