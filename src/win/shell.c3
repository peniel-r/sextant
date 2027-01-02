// The apps of this PC, icons, opening and dragging. The Apps folder of Windows has both the Start menu and the Store.
// Reading takes a while, so threads do it. They send what they found to the window, which owns it from then on.
module sextant::shell;
import sextant::files, sextant::look, sextant::match, sextant::query, sextant::win, std::os::win32, std::collections::list, std::thread;

struct App
{
	String name; // Owned, as is the id
	String id;   // Its name in the Apps folder
	Name key;
	Name words;    // That also find it. Only for what Windows itself can do
	bool is_system;
	void* picture; // Belongs to render
	Tone tone;
	bool is_asked; // Its icon is on its way, or there is none
}

struct Icon
{
	String place;  // What it was asked for with. Owned, as are the pixels
	uint[] pixels; // BGRA, multiplied, from the top. Empty if there is none
	int size;
}

alias Apps = List{App};
alias Icons = List{Icon};

struct Size @private { int width; int height; }
struct BitmapInfo @private { uint size; int width; int height; ushort planes; ushort bits; uint compression; uint[5] more; uint[3] masks; }
struct Bitmap @private { int type; int width; int height; int row; ushort planes; ushort bits; void* data; }

extern fn int co_initialize(void* reserved, uint mode) @cname("CoInitializeEx");
extern fn void co_uninitialize() @cname("CoUninitialize");
extern fn void co_task_free(void* memory) @cname("CoTaskMemFree");
extern fn int known_item(Win32_GUID* folder, uint flags, void* token, Win32_GUID* id, void** out) @cname("SHGetKnownFolderItem") @private;
extern fn int item_from_name(WString name, void* context, Win32_GUID* id, void** out) @cname("SHCreateItemFromParsingName") @private;
extern fn int get_object(void* object, int size, void* out) @cname("GetObjectW") @private;
extern fn int get_pixels(void* dc, void* bitmap, uint first, uint rows, void* pixels, BitmapInfo* info, uint usage) @cname("GetDIBits") @private;
extern fn void* shell_execute(win::Window window, WString verb, WString file, WString parameters, WString folder, int show) @cname("ShellExecuteW") @private;
extern fn uint attributes_of(WString path) @cname("GetFileAttributesW") @private;
extern fn int do_drag_drop(win::Window window, void* data, void* source, uint effects, uint* effect) @cname("SHDoDragDrop") @private;
extern fn Win32_BOOL allow_front(uint process) @cname("AllowSetForegroundWindow") @private;

const Win32_GUID APPS_FOLDER @private = { 0x1e87508d, 0x89c2, 0x42f0, x"8a7e645a0f50ca58" };
const Win32_GUID ENUM_ITEMS @private = { 0x94f60519, 0x2850, 0x4924, x"aa5ad15e84868039" };
const Win32_GUID ID_ENUM @private = { 0x70629033, 0xe363, 0x4a28, x"a5670db78006e6d7" };
const Win32_GUID ID_ITEM @private = { 0x43826d1e, 0xe718, 0x42ee, x"bc55a1e261c37bfe" };
const Win32_GUID DATA_OF_ITEM @private = { 0xb8c0bd9f, 0xed24, 0x455c, x"83e6d5390c4fe8c4" };
const Win32_GUID ID_DATA @private = { 0x0000010e, 0x0000, 0x0000, x"c000000000000046" };
const Win32_GUID ID_IMAGES @private = { 0xbcc18b79, 0xba16, 0x442f, x"80c48a59c30c463b" };

macro call(void* object, int $slot, $Method, ...) => (($Method)(*(void***)object)[$slot])(object, ...$vaarg);
alias Release @private = fn uint(void*);
alias Bind @private = fn int(void*, void*, Win32_GUID*, Win32_GUID*, void**);
alias NextItem @private = fn int(void*, uint, void**, uint*);
alias GetName @private = fn int(void*, int, Char16**);
alias GetImage @private = fn int(void*, Size, int, void**);

fn void release(void* object)
{
	if (object) call(object, 2, Release);
}

fn void free_apps(Apps* apps)
{
	foreach (&one : *apps)
	{
		files::set_text(&one.name, "");
		files::set_text(&one.id, "");
	}
	apps.free();
}

fn void free_icons(Icons* icons)
{
	foreach (&icon : *icons)
	{
		files::set_text(&icon.place, "");
		if (icon.pixels.len > 0) mem::free(icon.pixels.ptr);
	}
	icons.free();
}

const sz THREAD_POOL = 16 * 1024; // C3 gives only the first thread temporary memory by itself

// ---- Reading the apps

fn bool start_reading(win::Window window)
{
	Thread thread;
	if (catch thread.create(&read_on_thread, window)) return false;
	thread.detach();
	return true;
}

fn int read_on_thread(void* window) @private
{
	co_initialize(null, 2);
	defer co_uninitialize();
	Apps* apps = mem::new(Apps);
	apps.init(mem, 256);
	@pool_init(mem, THREAD_POOL) { read_apps(apps); };
	if (!win32::postMessageW((win::Window)window, win::WM_APPS, 0, (Win32_LPARAM)(uptr)apps))
	{
		free_apps(apps);
		mem::free(apps);
	}
	return 0;
}

fn void read_apps(Apps* apps)
{
	void* folder;
	void* items;
	if (known_item(&&APPS_FOLDER, 0, null, &&ID_ITEM, &folder) < 0) return;
	defer release(folder);
	if (call(folder, 3, Bind, null, &&ENUM_ITEMS, &&ID_ENUM, &items) < 0) return;
	defer release(items);
	while (true)
	{
		void* item;
		if (call(items, 3, NextItem, 1, &item, null) != 0) break;
		@pool()
		{
			String name = name_of(item, 0);
			String id = name_of(item, (int)0x80018001);
			// Uninstallers are in the Start menu, too. Nobody wants to start one by mistake
			String small = name.to_lower_tcopy();
			bool is_wanted = name.len > 0 && id.len > 0 && !small.starts_with("uninstall") && !small.starts_with("desinstalar");
			if (is_wanted)
			{
				App one = { .key = match::prepare(name) };
				files::set_text(&one.name, name);
				files::set_text(&one.id, id);
				apps.push(one);
			}
		};
		release(item);
	}
}

fn String name_of(void* item, int kind) @private // Temporary
{
	Char16* name;
	if (call(item, 5, GetName, kind, &name) < 0) return "";
	defer co_task_free(name);
	return string::tfrom_wstring((WString)name) ?? "";
}

// ---- Icons

struct IconJob @private
{
	win::Window window;
	int size;
	List{String} places;
}

fn bool start_icons(win::Window window, String[] places, int size) // A place is a path, or that of an app. Copies them
{
	IconJob* job = mem::new(IconJob);
	*job = { .window = window, .size = size };
	job.places.init(mem);
	foreach (place : places) job.places.push(place.copy(mem));
	Thread thread;
	if (catch thread.create(&icons_on_thread, job))
	{
		free_job(job);
		return false;
	}
	thread.detach();
	return true;
}

fn void free_job(IconJob* job) @private
{
	foreach (place : job.places) place.free(mem);
	job.places.free();
	mem::free(job);
}

fn int icons_on_thread(void* data) @private
{
	IconJob* job = data;
	defer free_job(job);
	co_initialize(null, 2);
	defer co_uninitialize();
	Icons* icons = mem::new(Icons);
	icons.init(mem);
	@pool_init(mem, THREAD_POOL)
	{
		foreach (place : job.places)
		{
			Icon icon = { .size = job.size };
			files::set_text(&icon.place, place);
			@pool() { icon.pixels = read_icon(place, job.size); };
			icons.push(icon);
		}
	};
	if (!win32::postMessageW(job.window, win::WM_ICONS, 0, (Win32_LPARAM)(uptr)icons))
	{
		free_icons(icons);
		mem::free(icons);
	}
	return 0;
}

fn uint[] read_icon(String path, int size) // Owned by the caller. Empty if there is none
{
	void* images;
	void* bitmap;
	WString? wide = path.to_temp_wstring();
	if (catch wide) return {};
	if (item_from_name(wide, null, &&ID_IMAGES, &images) < 0) return {};
	defer release(images);
	const int ONLY_ICON = 4;
	if (call(images, 3, GetImage, (Size) { size, size }, ONLY_ICON, &bitmap) < 0) return {};
	defer win32::deleteObject((Win32_HGDIOBJ)bitmap);
	int width;
	int height;
	uint[] pixels = pixels_of(bitmap, &width, &height);
	if (width == size && height == size) return pixels;
	if (pixels.len > 0) mem::free(pixels.ptr);
	return {};
}

// What a file looks like: its first page, a frame of a video, or its icon. Owned by the caller
fn uint[] read_thumbnail(String path, int* width, int* height)
{
	void* images;
	void* bitmap;
	WString? wide = path.to_temp_wstring();
	if (catch wide) return {};
	if (item_from_name(wide, null, &&ID_IMAGES, &images) < 0) return {};
	defer release(images);
	if (call(images, 3, GetImage, (Size) { *width, *height }, 0, &bitmap) < 0) return {};
	defer win32::deleteObject((Win32_HGDIOBJ)bitmap);
	return pixels_of(bitmap, width, height);
}

fn uint[] pixels_of(void* bitmap, int* width, int* height) @private
{
	Bitmap found;
	if (get_object(bitmap, Bitmap::size, &found) == 0 || found.width <= 0 || found.height <= 0) return {};
	*width = found.width;
	*height = found.height;
	uint[] pixels = mem::new_array(uint, (sz)found.width * found.height);
	BitmapInfo info = { .size = 40, .width = found.width, .height = -found.height, .planes = 1, .bits = 32 };
	Win32_HDC dc = win32::getDC(null);
	int rows = get_pixels(dc, bitmap, 0, (uint)found.height, pixels.ptr, &info, 0);
	win32::releaseDC(null, dc);
	if (rows == found.height)
	{
		multiply(pixels);
		return pixels;
	}
	mem::free(pixels.ptr);
	return {};
}

fn void multiply(uint[] pixels) // Unless it was done already. That shows when no color is brighter than its opacity
{
	bool is_done = true;
	bool is_empty = true;
	foreach (p : pixels)
	{
		uint a = p >> 24;
		if (a > 0) is_empty = false;
		if ((p & 0xFF) > a || (p >> 8 & 0xFF) > a || (p >> 16 & 0xFF) > a) is_done = false;
	}
	if (is_done) return;
	foreach (&p : pixels)
	{
		uint a = is_empty ? 255 : *p >> 24;
		uint r = ((*p >> 16 & 0xFF) * a + 127) / 255;
		uint g = ((*p >> 8 & 0xFF) * a + 127) / 255;
		uint b = ((*p & 0xFF) * a + 127) / 255;
		*p = a << 24 | r << 16 | g << 8 | b;
	}
}

// ---- Starting

const String APPS = `shell:AppsFolder\`;

fn String place_of_app(String id) => string::tformat("%s%s", APPS, id); // Temporary

fn bool start_app(String id) => @pool()
{
	return start(place_of_app(id), "");
}

fn bool open_file(String path) => @pool() // With the program that Windows has for it. A folder in the Explorer
{
	return start(path, query::folder_of(path, path.len));
}

fn bool open_url(String url) => @pool() // In the browser that the user has chosen in Windows
{
	return start(url, "");
}

fn bool show_in_explorer(String path) => @pool() // Its folder, with it chosen
{
	return start(string::tformat(`%s\explorer.exe`, win::windows_folder()), "", string::tformat(`/select,"%s"`, path)); // A path has no quotes
}

fn bool start(String place, String folder, String parameters = "") @private
{
	const uint ANY_PROCESS = 0xFFFFFFFF;
	WString? wide = place.to_temp_wstring();
	WString? wide_folder = folder.to_temp_wstring();
	WString? wide_parameters = parameters.to_temp_wstring();
	if (catch wide) return false;
	if (catch wide_folder) return false;
	if (catch wide_parameters) return false;
	allow_front(ANY_PROCESS); // The new window comes to the front
	return (uptr)shell_execute(null, null, wide, parameters.len > 0 ? wide_parameters : (WString)null, folder.len > 0 ? wide_folder : (WString)null, 1) > 32;
}

// ---- As administrator

extern fn Win32_BOOL shell_execute_more(Execution* what) @cname("ShellExecuteExW") @private;
extern fn uint last_problem() @cname("GetLastError") @private;

struct Execution @private
{
	uint size;
	uint flags;
	win::Window window;
	WString verb;
	WString file;
	WString parameters;
	WString folder;
	int show;
	void* instance;
	void* list;
	WString type;
	void* key;
	uint hot_key;
	void* icon;
	void* process;
}

$assert(Execution::size == 112);

enum Elevation { STARTED, DECLINED, NOT_STARTED }

struct ElevateJob @private { win::Window window; String id; }

fn bool start_elevated(win::Window window, String id) // Comes back as WM_ELEVATED. Windows asks the user first, and that takes as long as they want
{
	ElevateJob* job = mem::new(ElevateJob);
	job.window = window;
	files::set_text(&job.id, id);
	Thread thread;
	if (catch thread.create(&elevate_on_thread, job))
	{
		free_elevate_job(job);
		return false;
	}
	thread.detach();
	return true;
}

fn void free_elevate_job(ElevateJob* job) @private
{
	files::set_text(&job.id, "");
	mem::free(job);
}

fn int elevate_on_thread(void* data) @private
{
	ElevateJob* job = data;
	defer free_elevate_job(job);
	co_initialize(null, 2);
	defer co_uninitialize();
	@pool_init(mem, THREAD_POOL)
	{
		Elevation result = elevate(job.window, job.id);
		win32::postMessageW(job.window, win::WM_ELEVATED, (Win32_WPARAM)result.ordinal, 0);
	};
	return 0;
}

fn Elevation elevate(win::Window window, String id) @private
{
	const uint ANY_PROCESS = 0xFFFFFFFF;
	const uint WAITS = 0x100; // Until it was started, as this thread ends then
	const uint SAYS_NOTHING = 0x400;
	const uint CANCELLED = 1223;
	WString? place = place_of_app(id).to_temp_wstring();
	if (catch place) return NOT_STARTED;
	allow_front(ANY_PROCESS);
	// With our window, or the question would only blink in the taskbar
	Execution what = { .size = Execution::size, .flags = WAITS | SAYS_NOTHING, .window = window, .verb = "runas".to_temp_wstring()!!, .file = place, .show = 1 };
	if (shell_execute_more(&what)) return STARTED;
	return last_problem() == CANCELLED ? DECLINED : NOT_STARTED;
}

fn bool exists(String path) => @pool()
{
	WString? wide = path.to_temp_wstring();
	if (catch wide) return false;
	return attributes_of(wide) != 0xFFFFFFFF;
}

// ---- The Recycle Bin

extern fn int create_instance(Win32_GUID* type, void* outer, uint context, Win32_GUID* id, void** out) @cname("CoCreateInstance") @private;
const Win32_GUID FILE_OPERATION @private = { 0x3ad05575, 0x8857, 0x4850, x"927711b85bdb8e09" };
const Win32_GUID ID_OPERATION @private = { 0x947aab5f, 0x0a5c, 0x4c13, x"b4d64bf7836fc9f8" };
alias SetFlags @private = fn int(void*, uint);
alias DeleteItem @private = fn int(void*, void*, void*);
alias Perform @private = fn int(void*);
alias WasAborted @private = fn int(void*, Win32_BOOL*);

enum Recycling { DONE, STOPPED, FAILED }

struct Recycled
{
	String path; // Owned
	Recycling result;
}

struct RecycleJob @private { win::Window window; Recycled* answer; }

fn void free_recycled(Recycled* one)
{
	files::set_text(&one.path, "");
	mem::free(one);
}

fn bool start_recycling(win::Window window, String path) // Comes back as WM_RECYCLED. A large folder takes a while
{
	RecycleJob* job = mem::new(RecycleJob);
	*job = { window, mem::new(Recycled) };
	files::set_text(&job.answer.path, path);
	Thread thread;
	if (catch thread.create(&recycle_on_thread, job))
	{
		free_recycled(job.answer);
		mem::free(job);
		return false;
	}
	thread.detach();
	return true;
}

fn int recycle_on_thread(void* data) @private
{
	RecycleJob* job = data;
	defer mem::free(job);
	co_initialize(null, 2);
	defer co_uninitialize();
	@pool_init(mem, THREAD_POOL) { job.answer.result = recycle(job.answer.path); };
	if (!win32::postMessageW(job.window, win::WM_RECYCLED, 0, (Win32_LPARAM)(uptr)job.answer)) free_recycled(job.answer);
	return 0;
}

fn Recycling recycle(String path) // Windows asks before it deletes what does not fit into the bin, or if the user wants to be asked always
{
	const uint IN_PROCESS = 1;
	const uint UNDO = 0x40;
	const uint WARNS_IF_LOST = 0x4000;
	const uint RECYCLES = 0x80000;
	void* item;
	void* operation;
	WString? wide = path.to_temp_wstring();
	if (catch wide) return FAILED;
	if (item_from_name(wide, null, &&ID_ITEM, &item) < 0) return FAILED;
	defer release(item);
	if (create_instance(&&FILE_OPERATION, null, IN_PROCESS, &&ID_OPERATION, &operation) < 0) return FAILED;
	defer release(operation);
	if (call(operation, 5, SetFlags, UNDO | WARNS_IF_LOST | RECYCLES) < 0) return FAILED; // Never without them
	if (call(operation, 18, DeleteItem, item, null) < 0) return FAILED;
	int result = call(operation, 21, Perform);
	Win32_BOOL is_stopped;
	call(operation, 22, WasAborted, &is_stopped);
	if (is_stopped) return STOPPED;
	return result >= 0 && !exists(path) ? DONE : FAILED;
}

// ---- Dragging

// Until the mouse button is released. Returns whether something took the file. Only as a copy or a link: nobody expects
// that a launcher moves the file away
fn bool drag(win::Window window, String path) => @pool()
{
	void* item;
	void* data;
	WString? wide = path.to_temp_wstring();
	if (catch wide) return false;
	if (item_from_name(wide, null, &&ID_ITEM, &item) < 0) return false;
	defer release(item);
	if (call(item, 3, Bind, null, &&DATA_OF_ITEM, &&ID_DATA, &data) < 0) return false;
	defer release(data);
	const uint COPY_OR_LINK = 1 | 4;
	const int DROPPED = 0x40100;
	uint effect;
	return do_drag_drop(window, data, null, COPY_OR_LINK, &effect) == DROPPED && effect != 0;
}
