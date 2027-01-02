// Reads what other programs copy, and pastes into them. Other programs may take their time with the clipboard, so
// threads do both.
module sextant::clipboard;
import sextant::clips, sextant::files, sextant::pictures, sextant::shell, sextant::win;
import std::os::win32, std::thread, std::io;

const uint TEXT_FORMAT @private = 13;
const uint BITMAP_FORMAT @private = 2;
const uint FILES_FORMAT @private = 15;
const usz MOST_TEXT @private = 8 * 1024 * 1024;  // Bytes. More would not fit into our memory, and nobody looks for it
const usz MOST_PNG @private = 16 * 1024 * 1024;  // A larger one is taken as a bitmap

extern fn Win32_BOOL add_listener(win::Window window) @cname("AddClipboardFormatListener") @private;
extern fn Win32_BOOL remove_listener(win::Window window) @cname("RemoveClipboardFormatListener") @private;
extern fn win::Window clipboard_owner() @cname("GetClipboardOwner") @private;
extern fn uint clipboard_number() @cname("GetClipboardSequenceNumber") @private;
extern fn Win32_BOOL has_format(uint format) @cname("IsClipboardFormatAvailable") @private;
extern fn uint named_format(WString name) @cname("RegisterClipboardFormatW") @private;
extern fn usz global_size(void* data) @cname("GlobalSize") @private;
extern fn win::Window front_window() @cname("GetForegroundWindow") @private;

fn bool listen(win::Window window) => add_listener(window) != 0; // It gets WM_CLIPBOARDUPDATE

fn void ignore(win::Window window) => remove_listener(window);

uint last_read; // The number of what was read last. Windows counts all changes

fn bool has_news(win::Window window) => clipboard_number() != last_read && clipboard_owner() != window; // Not of what we have put there

fn bool is_ours(win::Window window) => clipboard_owner() == window; // What is on it now

fn uint format_of(String name) @private => @pool() { return named_format(name.to_temp_wstring()!!); }

// Another program may have it for a moment. Never without a window: if both have none, Windows lets both in, but only one
// gets the data
fn bool open(win::Window window) @private
{
	for (int i = 0; i < 30; i++)
	{
		if (win32::openClipboard(window)) return true;
		win32::sleep(15);
	}
	return false;
}

// ---- Reading

struct ReadJob @private { win::Window window; String folder; long id; long at; }

// Always answers with WM_CLIP, also without a clip if there is none to keep
fn bool start_reading(win::Window window, String folder, long id)
{
	ReadJob* job = mem::new(ReadJob);
	*job = { window, folder.copy(mem), id, win::now() };
	Thread thread;
	if (catch thread.create(&read_on_thread, job))
	{
		job.folder.free(mem);
		mem::free(job);
		return false;
	}
	thread.detach();
	return true;
}

fn int read_on_thread(void* data) @private
{
	ReadJob* job = data;
	defer { job.folder.free(mem); mem::free(job); }
	shell::co_initialize(null, 2);
	defer shell::co_uninitialize();
	uint number = wait_until_quiet();
	@pool_init(mem, shell::THREAD_POOL)
	{
		Clip clip = { .id = job.id, .at = job.at };
		Clip* made;
		if (open(job.window) && read(&clip, job.folder))
		{
			made = mem::new(Clip);
			*made = clip;
		}
		if (win32::postMessageW(job.window, win::WM_CLIP, number, (Win32_LPARAM)(uptr)made) || !made) return 0;
		if (clip.has_file()) (void)file::delete(string::tformat(`%s\%s`, job.folder, clip.file()));
		files::set_text(&made.text, "");
		mem::free(made);
	};
	return 0;
}

// Many programs change the clipboard several times for one copy, and some have not drawn an image yet when they announce it
fn uint wait_until_quiet() @private
{
	uint number = clipboard_number();
	for (int i = 0; i < 10; i++)
	{
		win32::sleep(100);
		uint now = clipboard_number();
		if (now == number) break;
		number = now;
	}
	return number;
}

fn bool is_private() @private // Password managers say so in one of these ways
{
	if (has_format(format_of("ExcludeClipboardContentFromMonitorProcessing")) || has_format(format_of("Clipboard Viewer Ignore"))) return true;
	uint format = format_of("CanIncludeInClipboardHistory");
	if (!has_format(format)) return false;
	void* data = win32::getClipboardData(format);
	uint* number = data && global_size(data) >= 4 ? win32::globalLock(data) : null;
	if (!number) return true; // It says something that we cannot read
	defer win32::globalUnlock(data);
	return *number == 0;
}

fn bool read(Clip* clip, String folder) @private // The clipboard is open. Closes it as soon as possible
{
	bool is_open = true;
	defer if (is_open) win32::closeClipboard();
	if (is_private()) return false;
	String text;
	defer text.free(mem);
	uint png = format_of("PNG");
	if (has_format(FILES_FORMAT))
	{
		text = read_paths();
		clip.kind = FILES;
	}
	else if (has_format(TEXT_FORMAT))
	{
		text = read_text();
	}
	else if (has_format(png) || has_format(BITMAP_FORMAT))
	{
		clip.kind = IMAGE;
		String path = string::tformat(`%s\%s`, folder, clip.file());
		if (has_format(png) && read_png(png, clip, path)) return true;
		void* theirs = win32::getClipboardData(BITMAP_FORMAT);
		void* bitmap = theirs ? pictures::copy_of(theirs) : null; // Writing the file takes longer than others want to wait
		is_open = false;
		win32::closeClipboard();
		if (!bitmap) return false;
		defer win32::deleteObject((Win32_HGDIOBJ)bitmap);
		bool is_saved = pictures::save(bitmap, path, &clip.hash) && pictures::size_of(bitmap, &clip.width, &clip.height);
		clip.bytes = file::get_size(path) ?? 0;
		if (is_saved && clip.bytes > 0) return true;
		(void)file::delete(path);
		return false;
	}
	is_open = false;
	win32::closeClipboard();
	if (text.trim().len == 0) return false;
	clip.bytes = text.len;
	clip.hash = clips::hash(text);
	String shown = clips::beginning(text);
	if (shown.len < text.len && !@ok(files::replace(string::tformat(`%s\%d.txt`, folder, clip.id), text))) return false;
	files::set_text(&clip.text, shown);
	return true;
}

fn String read_text() @private // Owned, or empty
{
	void* data = win32::getClipboardData(TEXT_FORMAT);
	if (!data) return {};
	usz size = global_size(data);
	Char16* letters = size > 0 && size <= MOST_TEXT ? win32::globalLock(data) : null;
	if (!letters) return {};
	defer win32::globalUnlock(data);
	sz length;
	while (length < (sz)(size / 2) && letters[length] != 0) length++;
	if (length == 0) return {};
	return string::from_utf16(mem, letters[:length]) ?? (String){};
}

fn String read_paths() @private // Owned. A line for each
{
	Win32_HDROP drop = (Win32_HDROP)win32::getClipboardData(FILES_FORMAT);
	if (!drop) return {};
	DString out;
	out.init(mem);
	uint count = win32::dragQueryFileW(drop, 0xFFFFFFFF, null, 0);
	Char16[1024] path;
	for (uint i = 0; i < count; i++)
	{
		if (win32::dragQueryFileW(drop, i, (Win32_LPWSTR)&path, path.len) == 0) continue;
		@pool()
		{
			String one = string::tfrom_wstring((WString)&path) ?? "";
			if (one.len > 0 && out.len() > 0) out.append_char('\n');
			out.append_string(one);
		};
	}
	defer out.free();
	return out.copy_str(mem);
}

fn bool read_png(uint format, Clip* clip, String path) @private // As it is, so what is transparent stays transparent
{
	void* data = win32::getClipboardData(format);
	usz size = data ? global_size(data) : 0;
	if (size < 33 || size > MOST_PNG) return false;
	char* bytes = win32::globalLock(data);
	if (!bytes) return false;
	defer win32::globalUnlock(data);
	if (bytes[:8] != x"89504E470D0A1A0A") return false;
	uint width = (uint)bytes[16] << 24 | (uint)bytes[17] << 16 | (uint)bytes[18] << 8 | bytes[19];
	uint height = (uint)bytes[20] << 24 | (uint)bytes[21] << 16 | (uint)bytes[22] << 8 | bytes[23];
	if (width == 0 || height == 0 || width > 100000 || height > 100000) return false;
	if (catch files::replace(path, (String)bytes[:size])) return false;
	clip.width = (int)width;
	clip.height = (int)height;
	clip.bytes = (long)size;
	clip.hash = clips::hash(bytes[:size]);
	return true;
}

// ---- What a clip looks like

struct Preview
{
	long id; // Of the clip
	Picture picture;
}

struct PreviewJob @private { win::Window window; Preview* preview; String path; bool is_ours; }

fn void free_preview(Preview* preview)
{
	if (preview.picture.pixels.len > 0) mem::free(preview.picture.pixels.ptr);
	mem::free(preview);
}

// Comes as WM_PREVIEW, not larger than this. Our own images do not go through the shell: it would keep copies of them
fn bool start_preview(win::Window window, long id, String path, bool is_ours, int width, int height)
{
	PreviewJob* job = mem::new(PreviewJob);
	Preview* preview = mem::new(Preview);
	*preview = { id, { .width = width, .height = height } };
	*job = { window, preview, path.copy(mem), is_ours };
	Thread thread;
	if (catch thread.create(&preview_on_thread, job))
	{
		free_preview(preview);
		job.path.free(mem);
		mem::free(job);
		return false;
	}
	thread.detach();
	return true;
}

fn int preview_on_thread(void* data) @private
{
	PreviewJob* job = data;
	defer { job.path.free(mem); mem::free(job); }
	shell::co_initialize(null, 2);
	defer shell::co_uninitialize();
	@pool_init(mem, shell::THREAD_POOL)
	{
		Picture* picture = &job.preview.picture;
		if (job.is_ours)
		{
			*picture = pictures::load(job.path, picture.width, picture.height);
		}
		else
		{
			picture.pixels = shell::read_thumbnail(job.path, &picture.width, &picture.height);
		}
	};
	if (!win32::postMessageW(job.window, win::WM_PREVIEW, 0, (Win32_LPARAM)(uptr)job.preview)) free_preview(job.preview);
	return 0;
}

// ---- Pasting

const sz FARTHEST @private = 2000; // Steps of the caret. More would take too long to watch

struct PasteJob @private { win::Window window; win::Window into; ClipKind kind; String text; String path; sz left; }

// Puts it on the clipboard. As soon as the other window is in front, presses Ctrl+V there. `text` is what to paste, or
// `path` the file with it. Then the caret goes `left` so many times
fn bool start_pasting(win::Window window, win::Window into, ClipKind kind, String text, String path, sz left = 0)
{
	PasteJob* job = mem::new(PasteJob);
	*job = { window, into, kind, text.copy(mem), path.copy(mem), left };
	Thread thread;
	if (catch thread.create(&paste_on_thread, job))
	{
		free_paste(job);
		return false;
	}
	thread.detach();
	return true;
}

fn void free_paste(PasteJob* job) @private
{
	job.text.free(mem);
	job.path.free(mem);
	mem::free(job);
}

fn int paste_on_thread(void* data) @private
{
	PasteJob* job = data;
	defer free_paste(job);
	shell::co_initialize(null, 2);
	defer shell::co_uninitialize();
	bool is_there;
	@pool_init(mem, shell::THREAD_POOL) { is_there = put(job); };
	if (!is_there)
	{
		win32::postMessageW(job.window, win::WM_NOT_PASTED, 0, 0);
		return 0;
	}
	for (int i = 0; i < 40 && front_window() != job.into; i++) win32::sleep(10);
	if (!job.into || front_window() != job.into) return 0; // Better nothing than into the wrong window
	win32::sleep(30); // Its focus goes to the right place after it is in front
	win::press_paste();
	if (job.left == 0 || job.left > FARTHEST) return 0;
	win32::sleep(100); // Some programs paste a moment after the key
	if (front_window() == job.into) win::go_left(job.left);
	return 0;
}

fn bool put(PasteJob* job) @private
{
	// What takes time comes before the clipboard is open
	void* bitmap;
	String content = job.text;
	if (job.path.len > 0)
	{
		char[]? bytes = file::load_temp(job.path);
		if (catch bytes) return false;
		content = (String)bytes;
		if (job.kind == IMAGE) bitmap = pictures::load_bitmap(job.path);
	}
	if (content.len == 0) return false;
	defer if (bitmap) win32::deleteObject((Win32_HGDIOBJ)bitmap);
	void* data;
	switch (job.kind)
	{
		case TEXT: data = global_of_text(content);
		case FILES: data = global_of_paths(content);
		case IMAGE: data = global_of(content);
	}
	if (!data) return false;
	if (!open(job.window))
	{
		win32::globalFree(data);
		return false;
	}
	defer win32::closeClipboard();
	win32::emptyClipboard();
	uint format = job.kind == TEXT ? TEXT_FORMAT : job.kind == FILES ? FILES_FORMAT : format_of("PNG");
	bool is_there = win32::setClipboardData(format, data) != null;
	if (!is_there) win32::globalFree(data);
	if (bitmap && win32::setClipboardData(BITMAP_FORMAT, bitmap)) // Now it belongs to Windows
	{
		bitmap = null;
		is_there = true;
	}
	return is_there;
}

fn void* global_of(char[] bytes, usz before = 0, usz after = 0) @private // Room before and after it is zero
{
	const uint MOVABLE_AND_ZERO = 0x42;
	void* data = win32::globalAlloc(MOVABLE_AND_ZERO, before + bytes.len + after);
	if (!data) return null;
	char* to = win32::globalLock(data);
	mem::copy(to + before, bytes.ptr, bytes.len);
	win32::globalUnlock(data);
	return data;
}

fn void* global_of_text(String text) @private // Lines end as other programs expect it
{
	DString out;
	out.tinit();
	foreach (i, c : text)
	{
		if (c == '\n' && (i == 0 || text[i - 1] != '\r')) out.append_char('\r');
		out.append_char(c);
	}
	Char16[]? wide = out.str_view().to_temp_utf16();
	if (catch wide) return null;
	return global_of(((char*)wide.ptr)[:wide.len * 2], 0, 2);
}

fn void* global_of_paths(String text) @private
{
	const usz HEADER = 20; // DROPFILES
	Char16[]? wide = text.to_temp_utf16();
	if (catch wide) return null;
	foreach (&c : wide) if (*c == '\n') *c = 0;
	void* data = global_of(((char*)wide.ptr)[:wide.len * 2], HEADER, 4);
	if (!data) return null;
	uint* header = win32::globalLock(data);
	header[0] = (uint)HEADER;
	header[4] = 1; // UTF-16
	win32::globalUnlock(data);
	return data;
}