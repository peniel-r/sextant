// Images as PNG files, with the codecs of Windows. An image of the clipboard may be larger than all the memory we want to
// have, so the whole of it is only ever in a bitmap of Windows, and passes through here in bands of some rows.
module sextant::pictures;
import sextant::clips, sextant::shell, std::os::win32, std::io, std::math;

struct Picture
{
	uint[] pixels; // BGRA, multiplied, from the top. Owned
	int width;
	int height;
}

struct Info @private { uint size; int width; int height; ushort planes; ushort bits; uint[6] more; }
struct Bitmap @private { int type; int width; int height; int row; ushort planes; ushort bits; void* data; }
struct Area @private { int x; int y; int width; int height; }

extern fn int co_create(Win32_GUID* type, void* outer, uint context, Win32_GUID* id, void** out) @cname("CoCreateInstance") @private;
extern fn int get_object(void* object, int size, void* out) @cname("GetObjectW") @private;
extern fn void* compatible_bitmap(Win32_HDC dc, int width, int height) @cname("CreateCompatibleBitmap") @private;
extern fn Win32_BOOL finish_drawing() @cname("GdiFlush") @private;

const Win32_GUID FACTORY @private = { 0xcacaf262, 0x9370, 0x4615, x"a13b9f5539da4c0a" };
const Win32_GUID ID_FACTORY @private = { 0xec5ec8a9, 0xc395, 0x4314, x"9c7754d7a935ff70" };
const Win32_GUID PNG @private = { 0x1b7cfaf4, 0x713f, 0x473c, x"bbcd6137425faeaf" };
const Win32_GUID BGR @private = { 0x6fddc324, 0x4e03, 0x4bfe, x"b1853d77768dc90c" };
const Win32_GUID MULTIPLIED_BGRA @private = { 0x6fddc324, 0x4e03, 0x4bfe, x"b1853d77768dc910" };

alias Make @private = fn int(void*, void**);
alias OpenFile @private = fn int(void*, WString, uint);
alias CreateEncoder @private = fn int(void*, Win32_GUID*, void*, void**);
alias StartEncoder @private = fn int(void*, void*, int);
alias NewFrame @private = fn int(void*, void**, void*);
alias Simple @private = fn int(void*);
alias StartFrame @private = fn int(void*, void*);
alias SetSize @private = fn int(void*, uint, uint);
alias SetFormat @private = fn int(void*, Win32_GUID*);
alias WritePixels @private = fn int(void*, uint, uint, uint, char*);
alias CreateDecoder @private = fn int(void*, WString, void*, uint, int, void**);
alias GetFrame @private = fn int(void*, uint, void**);
alias GetSize @private = fn int(void*, uint*, uint*);
alias StartScaler @private = fn int(void*, void*, uint, uint, int);
alias StartConverter @private = fn int(void*, void*, Win32_GUID*, int, void*, double, int);
alias CopyPixels @private = fn int(void*, Area*, uint, uint, void*);

const int BAND @private = 64; // Rows

struct Band @private // Some rows of an image, as Windows and we see them
{
	Win32_HDC dc;
	void* bitmap;
	void* before;
	char* pixels;
	uint row; // Bytes
}

fn bool Band.open(&self, int width)
{
	Info info = { .size = 40, .width = width, .height = -BAND, .planes = 1, .bits = 24 };
	self.dc = win32::createCompatibleDC(null);
	self.bitmap = win32::createDIBSection(self.dc, &info, 0, (void**)&self.pixels, null, 0);
	self.row = ((uint)width * 3 + 3) & ~3u;
	if (!self.bitmap) return false;
	self.before = win32::selectObject(self.dc, (Win32_HGDIOBJ)self.bitmap);
	return true;
}

fn void Band.close(&self)
{
	if (self.before) win32::selectObject(self.dc, (Win32_HGDIOBJ)self.before);
	if (self.bitmap) win32::deleteObject((Win32_HGDIOBJ)self.bitmap);
	win32::deleteDC(self.dc);
}

fn bool size_of(void* bitmap, int* width, int* height)
{
	Bitmap found;
	if (get_object(bitmap, Bitmap::size, &found) == 0) return false;
	*width = found.width;
	*height = found.height;
	return found.width > 0 && found.height > 0;
}

fn void* copy_of(void* bitmap) // Of our own, or null. Delete it with win32::deleteObject
{
	int width;
	int height;
	if (!size_of(bitmap, &width, &height)) return null;
	Win32_HDC screen = win32::getDC(null);
	defer win32::releaseDC(null, screen);
	Win32_HDC from = win32::createCompatibleDC(screen);
	Win32_HDC to = win32::createCompatibleDC(screen);
	defer { win32::deleteDC(from); win32::deleteDC(to); }
	void* copy = compatible_bitmap(screen, width, height);
	if (!copy) return null;
	Win32_HGDIOBJ before_from = win32::selectObject(from, (Win32_HGDIOBJ)bitmap);
	Win32_HGDIOBJ before_to = win32::selectObject(to, (Win32_HGDIOBJ)copy);
	bool is_copied = win32::bitBlt(to, 0, 0, width, height, from, 0, 0, COPY) != 0;
	win32::selectObject(from, before_from);
	win32::selectObject(to, before_to);
	if (is_copied) return copy;
	win32::deleteObject((Win32_HGDIOBJ)copy);
	return null;
}

const uint COPY @private = 0x00CC0020;

fn void* open_factory() @private
{
	void* factory;
	return co_create(&&FACTORY, null, 1, &&ID_FACTORY, &factory) < 0 ? null : factory;
}

fn bool save(void* bitmap, String path, ulong* hash) => @pool() // As a PNG file. The hash is that of the pixels
{
	int width;
	int height;
	void* factory = open_factory();
	void* stream;
	void* encoder;
	void* frame;
	defer foreach (object : (void*[]) { frame, encoder, stream, factory }) shell::release(object);
	WString? wide = path.to_temp_wstring();
	if (catch wide) return false;
	if (!factory || !size_of(bitmap, &width, &height)) return false;
	const uint WRITE = 0x40000000;
	const int NO_CACHE = 2;
	if (shell::call(factory, 14, Make, &stream) < 0 || shell::call(stream, 15, OpenFile, wide, WRITE) < 0) return false;
	if (shell::call(factory, 8, CreateEncoder, &&PNG, null, &encoder) < 0 || shell::call(encoder, 3, StartEncoder, stream, NO_CACHE) < 0) return false;
	if (shell::call(encoder, 10, NewFrame, &frame, null) < 0 || shell::call(frame, 3, StartFrame, null) < 0) return false;
	Win32_GUID format = BGR;
	if (shell::call(frame, 4, SetSize, (uint)width, (uint)height) < 0 || shell::call(frame, 6, SetFormat, &format) < 0) return false;
	if (*(char[16]*)&format != *(char[16]*)&&BGR) return false;

	Band band;
	defer band.close();
	if (!band.open(width)) return false;
	Win32_HDC from = win32::createCompatibleDC(null);
	Win32_HGDIOBJ before = win32::selectObject(from, (Win32_HGDIOBJ)bitmap);
	defer { win32::selectObject(from, before); win32::deleteDC(from); }
	*hash = clips::hash({});
	for (int y = 0; y < height; y += BAND)
	{
		int rows = math::min(BAND, height - y);
		if (!win32::bitBlt(band.dc, 0, 0, width, rows, from, 0, y, COPY)) return false;
		finish_drawing();
		uint bytes = band.row * (uint)rows;
		*hash = clips::hash(band.pixels[:bytes], *hash);
		if (shell::call(frame, 10, WritePixels, (uint)rows, band.row, bytes, band.pixels) < 0) return false;
	}
	return shell::call(frame, 12, Simple) >= 0 && shell::call(encoder, 11, Simple) >= 0;
}

fn void* open_image(void* factory, String path, uint* width, uint* height) @private // Its first frame, or null
{
	void* decoder;
	void* frame;
	defer shell::release(decoder);
	WString? wide = path.to_temp_wstring();
	if (catch wide) return null;
	const uint READ = 0x80000000;
	if (shell::call(factory, 3, CreateDecoder, wide, null, READ, 0, &decoder) < 0) return null;
	if (shell::call(decoder, 13, GetFrame, 0, &frame) < 0) return null;
	if (shell::call(frame, 3, GetSize, width, height) >= 0 && *width > 0 && *height > 0) return frame;
	shell::release(frame);
	return null;
}

fn Picture load(String path, int most_width, int most_height) => @pool() // Made smaller to fit, never larger
{
	void* factory = open_factory();
	void* frame;
	void* scaler;
	void* converter;
	defer foreach (object : (void*[]) { converter, scaler, frame, factory }) shell::release(object);
	uint width;
	uint height;
	if (!factory) return {};
	frame = open_image(factory, path, &width, &height);
	if (!frame) return {};
	double scale = math::min(1.0, (double)most_width / width, (double)most_height / height);
	uint to_width = (uint)math::max(1.0, math::round(width * scale));
	uint to_height = (uint)math::max(1.0, math::round(height * scale));
	const int AVERAGE = 3;
	if (shell::call(factory, 11, Make, &scaler) < 0 || shell::call(scaler, 8, StartScaler, frame, to_width, to_height, AVERAGE) < 0) return {};
	if (shell::call(factory, 10, Make, &converter) < 0) return {};
	if (shell::call(converter, 8, StartConverter, scaler, &&MULTIPLIED_BGRA, 0, null, 0.0, 0) < 0) return {};
	uint[] pixels = mem::new_array(uint, (sz)to_width * (sz)to_height);
	if (shell::call(converter, 7, CopyPixels, null, to_width * 4, to_width * to_height * 4, pixels.ptr) >= 0) return { pixels, (int)to_width, (int)to_height };
	mem::free(pixels.ptr);
	return {};
}

fn void* load_bitmap(String path) => @pool() // All of it, or null
{
	void* factory = open_factory();
	void* frame;
	void* converter;
	defer foreach (object : (void*[]) { converter, frame, factory }) shell::release(object);
	uint width;
	uint height;
	if (!factory) return null;
	frame = open_image(factory, path, &width, &height);
	if (!frame) return null;
	if (shell::call(factory, 10, Make, &converter) < 0 || shell::call(converter, 8, StartConverter, frame, &&BGR, 0, null, 0.0, 0) < 0) return null;
	Band band;
	defer band.close();
	if (!band.open((int)width)) return null;
	Win32_HDC screen = win32::getDC(null);
	defer win32::releaseDC(null, screen);
	void* bitmap = compatible_bitmap(screen, (int)width, (int)height);
	if (!bitmap) return null;
	Win32_HDC to = win32::createCompatibleDC(screen);
	Win32_HGDIOBJ before = win32::selectObject(to, (Win32_HGDIOBJ)bitmap);
	bool is_whole = true;
	for (int y = 0; is_whole && y < (int)height; y += BAND)
	{
		int rows = math::min(BAND, (int)height - y);
		is_whole = shell::call(converter, 7, CopyPixels, &&(Area) { 0, y, (int)width, rows }, band.row, band.row * (uint)rows, band.pixels) >= 0
			&& win32::bitBlt(to, 0, y, (int)width, rows, band.dc, 0, 0, COPY) != 0;
		finish_drawing();
	}
	win32::selectObject(to, before);
	win32::deleteDC(to);
	if (is_whole) return bitmap;
	win32::deleteObject((Win32_HGDIOBJ)bitmap);
	return null;
}