// Lock, sleep, shut down, volume and the like.
module sextant::power;
import sextant::shell, sextant::system, sextant::win, std::os::win32, std::thread;

extern fn Win32_BOOL lock_station() @cname("LockWorkStation") @private;
extern fn char set_suspended(char hibernates, char is_forced, char without_wake) @cname("SetSuspendState") @private;
extern fn char is_hibernate_allowed() @cname("IsPwrHibernateAllowed") @private;
extern fn Win32_BOOL exit_windows(uint how, uint reason) @cname("ExitWindowsEx") @private;
extern fn void* this_process() @cname("GetCurrentProcess") @private;
extern fn Win32_BOOL open_token(void* process, uint access, void** token) @cname("OpenProcessToken") @private;
extern fn Win32_BOOL find_privilege(WString system, WString name, ulong* id) @cname("LookupPrivilegeValueW") @private;
extern fn Win32_BOOL adjust_token(void* token, Win32_BOOL without_all, Privilege* wanted, uint size, void* before, uint* needed) @cname("AdjustTokenPrivileges") @private;
extern fn Win32_BOOL close_token(void* token) @cname("CloseHandle") @private;
extern fn int query_bin(WString drive, BinInfo* info) @cname("SHQueryRecycleBinW") @private;
extern fn int empty_bin(win::Window window, WString drive, uint flags) @cname("SHEmptyRecycleBinW") @private;
extern fn uint last_error() @cname("GetLastError") @private;

struct Privilege @private { uint count; uint low; uint high; uint attributes; }
struct BinInfo @private { uint size; long bytes; long items; }
struct Job @private { win::Window window; Act act; }

$assert(Privilege::size == 16 && BinInfo::size == 24);

fn bool can_hibernate() => is_hibernate_allowed() != 0;

fn bool may_shut_down() // Windows wants this to be asked for, though everyone may
{
	const uint ADJUST_AND_QUERY = 0x28;
	const uint ON = 2;
	void* token;
	if (!open_token(this_process(), ADJUST_AND_QUERY, &token)) return false;
	defer close_token(token);
	ulong id;
	bool is_found;
	@pool() { is_found = find_privilege(null, "SeShutdownPrivilege".to_temp_wstring()!!, &id) != 0; };
	if (!is_found) return false;
	Privilege wanted = { 1, (uint)id, (uint)(id >> 32), ON };
	return adjust_token(token, 0, &wanted, 0, null, null) != 0 && last_error() == 0; // It also succeeds without giving it
}

// On a thread, as sleeping only returns when the PC is awake again, and a full bin takes a while. If it fails, WM_NOT_DONE comes
fn bool start(win::Window window, Act act)
{
	switch (act)
	{
		case MUTE: win::tap(0xAD); return true;
		case QUIETER: win::tap(0xAE); return true;
		case LOUDER: win::tap(0xAF); return true;
		case NEXT: win::tap(0xB0); return true;
		case PREVIOUS: win::tap(0xB1); return true;
		case PLAY: win::tap(0xB3); return true;
		default: break;
	}
	Job* job = mem::new(Job);
	*job = { window, act };
	Thread thread;
	if (catch thread.create(&run_on_thread, job))
	{
		mem::free(job);
		return false;
	}
	thread.detach();
	return true;
}

fn int run_on_thread(void* data) @private
{
	Job job = *(Job*)data;
	mem::free(data);
	@pool_init(mem, shell::THREAD_POOL)
	{
		if (!do_it(&job)) win32::postMessageW(job.window, win::WM_NOT_DONE, (Win32_WPARAM)job.act.ordinal, 0);
	};
	return 0;
}

fn bool do_it(Job* job) @private
{
	const uint LOG_OFF = 0;
	const uint REBOOT = 2;
	const uint POWER_OFF = 8;
	const uint FAST_START = 0x400000; // As the Start menu does. Without it, Windows would start slower the next time
	const uint PLANNED = 0x80000000;
	switch (job.act)
	{
		case LOCK: return lock_station() != 0;
		case SLEEP:
		case HIBERNATE:
			if (!may_shut_down()) return false;
			win32::sleep(500); // The key has to be up, or it would wake the PC
			return set_suspended(job.act == HIBERNATE ? 1 : 0, 0, 0) != 0;
		case SCREEN_OFF:
			const uint COMMAND = 0x112;
			const uint MONITOR_POWER = 0xF170;
			const uint OFF = 2;
			win32::sleep(500);
			return win32::postMessageW(job.window, COMMAND, MONITOR_POWER, OFF) != 0;
		case SIGN_OUT: return exit_windows(LOG_OFF, PLANNED) != 0;
		case RESTART: return may_shut_down() && exit_windows(REBOOT, PLANNED) != 0;
		case SHUT_DOWN: return may_shut_down() && exit_windows(POWER_OFF | FAST_START, PLANNED) != 0;
		case EMPTY_BIN:
			shell::co_initialize(null, 2);
			defer shell::co_uninitialize();
			BinInfo info = { .size = BinInfo::size };
			if (query_bin(null, &info) >= 0 && info.items == 0) return false;
			empty_bin(null, null, 0); // It asks, and says itself what goes wrong
			return true;
		default: return false;
	}
}