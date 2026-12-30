// Reading and writing our own files as a whole, and texts that belong to a struct.
module sextant::files;
import std::os::win32, std::io;

excuse { CANNOT_WRITE }

extern fn Win32_BOOL flush_file(Win32_HANDLE file) @cname("FlushFileBuffers") @local;
extern fn Win32_BOOL write_file(Win32_HANDLE file, void* data, uint size, uint* written, void* overlapped) @cname("WriteFile") @local;
extern fn Win32_BOOL move_file(WString from, WString to, uint flags) @cname("MoveFileExW") @local;
const uint CREATE_ALWAYS @local = 2;
const uint REPLACE_EXISTING @local = 1;
const uint WRITE_THROUGH @local = 8;

fn void set_text(String* field, String text) // Owned by the struct. The new text may be part of the old one
{
	String fresh = text.len > 0 ? text.copy(mem) : "";
	if (field.len > 0) field.free(mem);
	*field = fresh;
}

fn String read(String path) => (String)file::load_temp(path) ?? ""; // Temporary

fn void? append(String path, String text) => @pool() // At the end. The file is made if it is not there
{
	const uint ONLY_APPEND = 4;
	const uint OTHERS_READ = 1;
	const uint OPEN_ALWAYS = 4;
	Win32_HANDLE file = win32::createFileW(path.to_temp_wstring()!, ONLY_APPEND, OTHERS_READ, null, OPEN_ALWAYS, 0, null);
	if (file == win32::INVALID_HANDLE_VALUE) return CANNOT_WRITE~;
	defer win32::closeHandle(file);
	uint written;
	if (!write_file(file, text.ptr, (uint)text.len, &written, null) || written != text.len) return CANNOT_WRITE~;
}

// The new file is complete and on the disk before it takes the place of the old one
fn void? replace(String path, String text) => @pool()
{
	WString target = path.to_temp_wstring()!;
	WString fresh = path.tconcat(".new").to_temp_wstring()!;
	Win32_HANDLE file = win32::createFileW(fresh, win32::GENERIC_WRITE, 0, null, CREATE_ALWAYS, 0, null);
	if (file == win32::INVALID_HANDLE_VALUE) return CANNOT_WRITE~;
	uint written;
	bool is_written = write_file(file, text.ptr, (uint)text.len, &written, null) != 0 && written == text.len;
	is_written = flush_file(file) != 0 && is_written;
	win32::closeHandle(file);
	// Another program, such as a virus scanner, may have the old one open for a moment
	for (int i = 0; is_written && i < 20; i++)
	{
		if (move_file(fresh, target, REPLACE_EXISTING | WRITE_THROUGH)) return;
		win32::sleep(10);
	}
	win32::deleteFileW(fresh);
	return CANNOT_WRITE~;
}
