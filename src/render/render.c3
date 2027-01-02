// The only module that knows Direct2D, DirectWrite and DirectComposition. It draws one window, from one thread. Lengths
// are in device-independent pixels, colors 0xAARRGGBB.
//
// C3 has no headers for these interfaces. A method is called by its place in the table of its object: SLOT_... count from
// IUnknown on, as in the headers of the Windows SDK (d2d1.h, d2d1_1.h, dwrite.h, dcomp.h, dxgi1_2.h).
module sextant::render;
import sextant::look, std::os::win32, std::math;

excuse { NO_DEVICE }

struct Style
{
	float size;       // 13 if not given
	bool is_strong;
	bool is_struck;
	bool wraps;       // Starts at the top, otherwise it is one line in the middle
	bool is_centered;
}

struct Point
{
	float x;
	float y;
}

struct Caret
{
	float x;
	float y;
	float height;
}

macro call(void* object, int $slot, $Method, ...) @private => (($Method)(*(void***)object)[$slot])(object, ...$vaarg);

alias Release @private = fn uint(void*);
alias Query @private = fn int(void*, Win32_GUID*, void**);

fn void release(void** object) @private
{
	if (*object) call(*object, 2, Release);
	*object = null;
}

fn void? must(int result) @private
{
	if (result < 0) return NO_DEVICE~;
}

struct Rect @private { float left; float top; float right; float bottom; }
struct Rounded @private { Rect rect; float x; float y; }
struct Color @private { float r; float g; float b; float a; }
struct Matrix @private { float a; float b; float c; float d; float x; float y; }
struct Layer @private
{
	Rect bounds;
	void* mask;
	int mask_mode;
	Matrix mask_transform;
	float opacity;
	void* opacity_brush;
	int options;
}
struct BitmapOptions @private { int format; int alpha; float dpi_x; float dpi_y; int options; void* context; }
struct ChainOptions @private
{
	uint width; uint height; int format; int stereo; uint samples; uint quality; uint usage; uint buffers; int scaling;
	int swap_effect; int alpha; uint flags;
}
struct StrokeOptions @private { int start_cap; int end_cap; int dash_cap; int join; float miter; int dash; float offset; }
struct TextRange @private { uint start; uint length; }
struct TextMetrics @private
{
	float left; float top; float width; float width_with_space; float height; float layout_width; float layout_height;
	uint depth; uint lines;
}
struct HitMetrics @private
{
	uint position; uint length; float left; float top; float width; float height; uint depth; int is_text; int is_trimmed;
}
struct Trimming @private { int granularity; uint delimiter; uint count; }

const int BGRA @private = 87;         // DXGI_FORMAT_B8G8R8A8_UNORM
const int PREMULTIPLIED @private = 1;

extern fn int d3d11_create_device(void* adapter, int driver, void* software, uint flags, void* levels, uint count, uint sdk, void** device, void* level, void* context) @cname("D3D11CreateDevice") @private;
extern fn int d2d1_create_factory(int type, Win32_GUID* id, void* options, void** factory) @cname("D2D1CreateFactory") @private;
extern fn int dwrite_create_factory(int type, Win32_GUID* id, void** factory) @cname("DWriteCreateFactory") @private;
extern fn int dcomposition_create_device(void* dxgi, Win32_GUID* id, void** device) @cname("DCompositionCreateDevice") @private;

const Win32_GUID ID_DXGI_DEVICE @private = { 0x54ec77fa, 0x1377, 0x44e6, x"8c3288fd5f44c84c" };
const Win32_GUID ID_DXGI_FACTORY2 @private = { 0x50c83a1c, 0xe072, 0x4c48, x"87b03630fa36a6d0" };
const Win32_GUID ID_DXGI_SURFACE @private = { 0xcafcb56c, 0x6ac3, 0x4889, x"bf479e23bbd260ec" };
const Win32_GUID ID_D2D_FACTORY1 @private = { 0xbb12d362, 0xdaee, 0x4b9a, x"aa1d14ba401cfa1f" };
const Win32_GUID ID_DWRITE_FACTORY @private = { 0xb859ee5a, 0xd838, 0x4b5b, x"a2e81adc7d93db48" };
const Win32_GUID ID_DCOMP_DEVICE @private = { 0xc37ea93a, 0xe7aa, 0x450d, x"b16f9746cb0407f3" };

void* d3d @private;
void* work @private;        // What D3D has been told to do
void* is_finished @private; // Asks whether it is done
void* dxgi @private;
void* factory @private;
void* d2d @private;
void* device @private;
void* context @private;
void* brush @private;
void* stroke @private;
void* composition @private;
void* target @private;
void* visual @private;
void* chain @private;
void* bitmap @private;
void* write @private;
void* format @private;
void* ellipsis @private;
float scale_now @private = 1;

alias GetAdapter @private = fn int(void*, void**);
alias GetParent @private = fn int(void*, Win32_GUID*, void**);
alias CreateChain @private = fn int(void*, void*, ChainOptions*, void*, void**);
alias Present @private = fn int(void*, uint, uint);
alias GetBuffer @private = fn int(void*, uint, Win32_GUID*, void**);
alias ResizeBuffers @private = fn int(void*, uint, uint, uint, int, uint);
alias CreateDevice @private = fn int(void*, void*, void**);
alias CreateContext @private = fn int(void*, int, void**);
alias CreateBrush @private = fn int(void*, Color*, void*, void**);
alias CreateStroke @private = fn int(void*, StrokeOptions*, float*, uint, void**);
alias CreateFromSurface @private = fn int(void*, void*, BitmapOptions*, void**);
alias CreateTarget @private = fn int(void*, void*, int, void**);
alias CreateObject @private = fn int(void*, void**);
alias SetObject @private = fn int(void*, void*);
alias SetTarget @private = fn void(void*, void*);
alias Commit @private = fn int(void*);
alias CreateQuery @private = fn int(void*, int[2]*, void**);
alias GetData @private = fn int(void*, void*, void*, uint, uint);
alias SetColor @private = fn void(void*, Color*);
alias SetDpi @private = fn void(void*, float, float);
alias SetMode @private = fn void(void*, int);
alias SetTransform @private = fn void(void*, Matrix*);
alias Simple @private = fn void(void*);
alias EndDraw @private = fn int(void*, ulong*, ulong*);
alias DrawRounded @private = fn void(void*, Rounded*, void*, float, void*);
alias FillRounded @private = fn void(void*, Rounded*, void*);
alias DrawLine @private = fn void(void*, Point, Point, void*, float, void*);
alias DrawLayout @private = fn void(void*, Point, void*, void*, int);
alias PushClip @private = fn void(void*, Rect*, int);
alias PushLayer @private = fn void(void*, Layer*, void*);
alias CreateFormat @private = fn int(void*, WString, void*, int, int, int, float, WString, void**);
alias CreateLayout @private = fn int(void*, Char16*, uint, void*, float, float, void**);
alias SetFloat @private = fn int(void*, float);
alias SetInt @private = fn int(void*, int);
alias SetIntRange @private = fn int(void*, int, TextRange);
alias SetFloatRange @private = fn int(void*, float, TextRange);
alias SetTrimming @private = fn int(void*, Trimming*, void*);
alias GetMetrics @private = fn int(void*, TextMetrics*);
alias HitPoint @private = fn int(void*, float, float, int*, int*, HitMetrics*);
alias HitPosition @private = fn int(void*, uint, int, float*, float*, HitMetrics*);
alias HitRange @private = fn int(void*, uint, uint, float, float, HitMetrics*, uint, uint*);

fn void? open(Win32_HWND window, uint width, uint height, float scale)
{
	defer catch close();
	// WARP draws with the processor. That is enough for a window that rarely changes, and saves the memory of a driver
	const int WARP = 5;
	const uint FLAGS = 0x20 | 1; // BGRA, one thread
	must(d3d11_create_device(null, WARP, null, FLAGS, null, 0, 7, &d3d, null, &work))!;
	must(call(d3d, 24, CreateQuery, &&(int[2]) { 0, 0 }, &is_finished))!;
	must(call(d3d, 0, Query, &&ID_DXGI_DEVICE, &dxgi))!;
	void* adapter;
	must(call(dxgi, 7, GetAdapter, &adapter))!;
	defer release(&adapter);
	must(call(adapter, 6, GetParent, &&ID_DXGI_FACTORY2, &factory))!;
	must(d2d1_create_factory(0, &&ID_D2D_FACTORY1, null, &d2d))!;
	must(call(d2d, 17, CreateDevice, dxgi, &device))!;
	must(call(device, 4, CreateContext, 0, &context))!;
	must(call(context, 8, CreateBrush, &&(Color) { 0, 0, 0, 1 }, null, &brush))!;
	must(call(d2d, 11, CreateStroke, &&(StrokeOptions) { .start_cap = 2, .end_cap = 2, .join = 2, .miter = 10 }, null, 0, &stroke))!;

	must(dwrite_create_factory(0, &&ID_DWRITE_FACTORY, &write))!;
	must(call(write, 15, CreateFormat, "Segoe UI".to_temp_wstring()!!, null, 400, 0, 5, 13, "".to_temp_wstring()!!, &format))!;
	must(call(write, 20, CreateTrimSign, format, &ellipsis))!;

	must(dcomposition_create_device(dxgi, &&ID_DCOMP_DEVICE, &composition))!;
	ChainOptions options = {
		.width = width, .height = height, .format = BGRA, .samples = 1, .usage = 0x20, .buffers = 2, .swap_effect = 3,
		.alpha = PREMULTIPLIED
	};
	must(call(factory, 24, CreateChain, d3d, &options, null, &chain))!;
	scale_now = scale;
	create_bitmap()!;
	must(call(composition, 6, CreateTarget, window, 1, &target))!;
	must(call(composition, 7, CreateObject, &visual))!;
	must(call(visual, 15, SetObject, chain))!;
	must(call(target, 3, SetObject, visual))!;
	must(call(composition, 3, Commit))!;
}

alias CreateTrimSign @private = fn int(void*, void*, void**);

fn void? create_bitmap() @private
{
	void* surface;
	must(call(chain, 9, GetBuffer, 0, &&ID_DXGI_SURFACE, &surface))!;
	defer release(&surface);
	BitmapOptions options = { .format = BGRA, .alpha = PREMULTIPLIED, .dpi_x = 96 * scale_now, .dpi_y = 96 * scale_now, .options = 3 };
	must(call(context, 62, CreateFromSurface, surface, &options, &bitmap))!;
}

fn void? resize(uint width, uint height, float scale)
{
	call(context, 74, SetTarget, null);
	release(&bitmap);
	scale_now = scale;
	must(call(chain, 13, ResizeBuffers, 0, width, height, 0, 0))!;
	create_bitmap()!;
}

fn void close()
{
	foreach (&cached : cache) release(&cached.layout);
	cache = {};
	foreach (object : (void**[]) { &bitmap, &visual, &target, &chain, &composition, &ellipsis, &format, &write, &stroke, &brush,
	                               &context, &device, &d2d, &factory, &dxgi, &is_finished, &work, &d3d }) release(object);
}

fn float scale() => scale_now; // Physical pixels for each of ours

fn float snap(float value) => math::round(value * scale_now) / scale_now; // To whole physical pixels (W6)

fn void begin(uint background)
{
	frame++;
	call(context, 74, SetTarget, bitmap);
	call(context, 51, SetDpi, 96 * scale_now, 96 * scale_now);
	call(context, 34, SetMode, 2); // ClearType needs an opaque background
	call(context, 48, Simple);
	call(context, 47, SetColor, &&color_of(background));
}

fn void? end() // Fails when the device is lost: then close, and open again
{
	int drawn = call(context, 49, EndDraw, null, null);
	call(context, 74, SetTarget, null);
	must(drawn)!;
	// WARP draws on threads of its own. Without waiting for them, Windows sometimes shows a picture that is half done
	call(work, 28, SetTarget, is_finished);
	int state = 1;
	for (int i = 0; state == 1; i++)
	{
		state = call(work, 29, GetData, is_finished, null, 0, 0);
		if (state == 1 && i > 10) win32::sleep(i > 1000 ? 1 : 0);
	}
	must(state)!;
	must(call(chain, 8, Present, 0, 0))!;
}

fn Color color_of(uint argb) @private => {
	(float)(argb >> 16 & 0xFF) / 255, (float)(argb >> 8 & 0xFF) / 255, (float)(argb & 0xFF) / 255, (float)(argb >> 24) / 255 };

fn void use(uint color) @private => call(brush, 8, SetColor, &&color_of(color));

fn Rounded rounded(Box box, float radius) @private // Beyond half of the size, Direct2D would stretch the corners
{
	radius = math::max(0.0f, math::min(radius, box.width / 2, box.height / 2));
	return { { box.x, box.y, box.right(), box.bottom() }, radius, radius };
}

fn void fill(Box box, uint color, float radius = 0)
{
	if (color >> 24 == 0 || box.width <= 0 || box.height <= 0) return;
	use(color);
	call(context, 19, FillRounded, &&rounded(box, radius), brush);
}

fn void outline(Box box, uint color, float radius = 0, float thickness = 1) // Inside of the box
{
	if (color >> 24 == 0 || box.width <= 0 || box.height <= 0) return;
	use(color);
	float half = thickness / 2;
	call(context, 18, DrawRounded, &&rounded(box.inset(half, half), radius - half), brush, thickness, null);
}

fn void line(float x1, float y1, float x2, float y2, uint color, float thickness = 1)
{
	use(color);
	call(context, 15, DrawLine, (Point) { x1, y1 }, (Point) { x2, y2 }, brush, thickness, stroke);
}

fn void clip(Box box) => call(context, 45, PushClip, &&(Rect) { box.x, box.y, box.right(), box.bottom() }, 1);
fn void unclip() => call(context, 46, Simple);

// What is drawn until unlayer is one picture with this opacity
fn void layer(Box box, float opacity)
{
	Layer options = {
		.bounds = { box.x, box.y, box.right(), box.bottom() }, .mask_transform = { 1, 0, 0, 1, 0, 0 }, .opacity = opacity };
	call(context, 40, PushLayer, &options, null);
}
fn void unlayer() => call(context, 41, Simple);

fn void transform(float x, float y, float scale_x, float scale_y) => call(context, 30, SetTransform, &&(Matrix) { scale_x, 0, 0, scale_y, x, y });
fn void untransform() => transform(0, 0, 1, 1);

// ---- Pictures. They belong to the device: after close they are gone

struct BitmapSize @private { uint width; uint height; }
struct SimpleOptions @private { int format; int alpha; float dpi_x; float dpi_y; }
alias CreateBitmap @private = fn int(void*, BitmapSize, void*, uint, SimpleOptions*, void**);
alias DrawBitmap @private = fn void(void*, void*, Rect*, float, int, Rect*);

fn void* picture(uint[] pixels, int width, int height) // BGRA, multiplied, from the top. Copied. null if it cannot be made
{
	void* made;
	if (!context || pixels.len < (sz)width * height || width <= 0 || height <= 0) return null;
	SimpleOptions options = { BGRA, PREMULTIPLIED, 96, 96 };
	if (call(context, 4, CreateBitmap, (BitmapSize) { (uint)width, (uint)height }, pixels.ptr, (uint)width * 4, &options, &made) < 0) return null;
	return made;
}

const Win32_GUID ID_CONTEXT5 @private = { 0x7836d248, 0x68cc, 0x4df6, x"b9e8de991bf62eb7" };
extern fn int create_stream(void* memory, int deletes, void** stream) @cname("CreateStreamOnHGlobal") @private;
alias WriteStream @private = fn int(void*, void*, uint, uint*);
alias SeekStream @private = fn int(void*, long, uint, ulong*);
alias CreateTargetBitmap @private = fn int(void*, BitmapSize, void*, uint, BitmapOptions*, void**);
alias CreateSvg @private = fn int(void*, void*, Point, void**);

// An SVG with this width and height, as a picture that is some times as large. In a context of its own, so also in the
// middle of a frame. null if Direct2D cannot draw it
fn void* svg(String text, int drawing, int times)
{
	void* plain;
	void* pen;
	void* stream;
	void* document;
	void* made;
	if (!device || text.len == 0) return null;
	defer foreach (object : (void**[]) { &document, &stream, &pen, &plain }) release(object);
	if (call(device, 4, CreateContext, 0, &plain) < 0 || call(plain, 0, Query, &&ID_CONTEXT5, &pen) < 0) return null;
	if (create_stream(null, 1, &stream) < 0) return null;
	if (call(stream, 4, WriteStream, text.ptr, (uint)text.len, null) < 0 || call(stream, 5, SeekStream, 0, 0, null) < 0) return null;
	if (call(pen, 115, CreateSvg, stream, (Point) { drawing, drawing }, &document) < 0) return null;
	uint side = (uint)(drawing * times);
	BitmapOptions options = { .format = BGRA, .alpha = PREMULTIPLIED, .dpi_x = 96, .dpi_y = 96, .options = 1 };
	if (call(pen, 57, CreateTargetBitmap, (BitmapSize) { side, side }, null, 0, &options, &made) < 0) return null;
	call(pen, 74, SetTarget, made);
	call(pen, 48, Simple);
	call(pen, 47, SetColor, &&(Color) {});
	call(pen, 30, SetTransform, &&(Matrix) { times, 0, 0, times, 0, 0 });
	call(pen, 116, SetTarget, document); // DrawSvgDocument
	if (call(pen, 49, EndDraw, null, null) < 0) release(&made);
	return made;
}

fn void free_picture(void** picture) => release(picture);

fn void draw_picture(void* picture, Box box)
{
	const int LINEAR = 1;
	Rect rect = { snap(box.x), snap(box.y), snap(box.x) + box.width, snap(box.y) + box.height };
	call(context, 26, DrawBitmap, picture, &rect, 1, LINEAR, null);
}

// ---- Text. Laying it out costs more than drawing it, so what was drawn lately is kept

struct Cached @private
{
	ulong key;
	void* layout;
	ulong frame;
	float width;
	float height;
}

Cached[2048] cache @private;
ulong frame @private;

const float ANY @private = 100000;

fn ulong key_of(String text, Style style, float width) @private
{
	ulong hash = 14695981039346656037;
	foreach (c : text) hash = (hash ^ c) * 1099511628211;
	uint flags = (style.is_strong ? 1 : 0) | (style.is_struck ? 2 : 0) | (style.wraps ? 4 : 0) | (style.is_centered ? 8 : 0);
	hash = (hash ^ (ulong)(style.size * 16)) * 1099511628211;
	hash = (hash ^ flags) * 1099511628211;
	hash = (hash ^ (ulong)(width * 8)) * 1099511628211;
	return hash ^ hash >> 31;
}

fn Cached* layout_of(String text, Style style, float width) @private // nullptr for no text
{
	if (text.len == 0 || !write) return null;
	if (style.size == 0) style.size = 13;
	width = math::clamp(width, 1.0f, ANY);
	ulong key = key_of(text, style, width);
	Cached* oldest;
	for (int i = 0; i < 8; i++)
	{
		Cached* c = &cache[(sz)((key + (ulong)i) % (ulong)cache.len)];
		if (c.layout && c.key == key)
		{
			c.frame = frame;
			return c;
		}
		if (!oldest || !c.layout || (oldest.layout && c.frame < oldest.frame)) oldest = c;
	}
	void* layout;
	@pool()
	{
		layout = create_layout(text, style, width);
	};
	if (!layout) return null;
	release(&oldest.layout);
	TextMetrics metrics;
	call(layout, 60, GetMetrics, &metrics);
	*oldest = { .key = key, .layout = layout, .frame = frame, .width = metrics.width_with_space, .height = metrics.height };
	return oldest;
}

fn void* create_layout(String text, Style style, float width) @private
{
	Char16[]? wide = text.to_temp_utf16();
	if (catch wide) return null;
	void* layout;
	if (call(write, 18, CreateLayout, wide.ptr, (uint)wide.len, format, width, ANY, &layout) < 0) return null;
	TextRange all = { 0, (uint)wide.len };
	call(layout, 35, SetFloatRange, style.size, all);
	if (style.is_strong) call(layout, 32, SetIntRange, 600, all);
	if (style.is_struck) call(layout, 37, SetIntRange, 1, all);
	if (style.is_centered) call(layout, 3, SetInt, 2);
	call(layout, 5, SetInt, style.wraps ? 0 : 1);
	if (!style.wraps) call(layout, 9, SetTrimming, &&(Trimming) { .granularity = 1 }, ellipsis);
	return layout;
}

fn void text(String text, Box box, uint color, Style style = {})
{
	Cached* c = layout_of(text, style, box.width);
	if (!c) return;
	use(color);
	float y = style.wraps ? box.y : box.y + (box.height - c.height) / 2;
	const int CLIP_AND_COLOR = 2 | 4;
	if (style.wraps) clip(box);
	call(context, 28, DrawLayout, (Point) { box.x, snap(y) }, c.layout, brush, 4);
	if (style.wraps) unclip();
}

fn Point text_size(String text, Style style = {}, float width = ANY)
{
	Cached* c = layout_of(text, style, width);
	return c ? { c.width, c.height } : { 0, 0 };
}

// For a text that is edited. Positions are in units of UTF-16, places relative to the start of the text

fn Caret caret_at(String text, Style style, float width, sz position)
{
	float size = style.size == 0 ? 13 : style.size;
	Cached* c = layout_of(text, style, width);
	Caret caret = { 0, 0, size * 1.33f };
	HitMetrics hit;
	if (c && call(c.layout, 65, HitPosition, (uint)position, 0, &caret.x, &caret.y, &hit) >= 0) caret.height = hit.height;
	return caret;
}

fn sz position_at(String text, Style style, float width, float x, float y)
{
	Cached* c = layout_of(text, style, width);
	int is_trailing;
	int is_inside;
	HitMetrics hit;
	if (!c || call(c.layout, 64, HitPoint, x, y, &is_trailing, &is_inside, &hit) < 0) return 0;
	return (sz)hit.position + (is_trailing ? hit.length : 0);
}

// Behind a text. With a color for the letters, too, it is drawn over the text instead
fn void selection(String text, Style style, Box box, sz from, sz to, uint color, uint letters = 0)
{
	Cached* c = layout_of(text, style, box.width);
	if (!c || from >= to) return;
	HitMetrics[64] parts;
	uint count;
	if (call(c.layout, 66, HitRange, (uint)from, (uint)(to - from), box.x, box.y, &parts, parts.len, &count) < 0) return;
	foreach (part : parts[:count])
	{
		Box marked = { part.left, part.top, part.width, part.height };
		fill(marked, color);
		if (letters == 0) continue;
		clip(marked);
		render::text(text, box, letters, style);
		unclip();
	}
}
