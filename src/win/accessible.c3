// UI Automation: tells screen readers and other tools about the parts of the window, and does what they ask for. Windows
// calls all of this on the thread of the window, so it can read the list of parts.
//
// C3 has no COM, so an object is a struct that begins with one pointer to a table of functions for each of its interfaces.
module sextant::accessible;
import sextant::edit, sextant::app, sextant::look, sextant::ui, sextant::render, sextant::win, std::os::win32;

const int OK @private = 0;
const int NO_INTERFACE @private = (int)0x80004002;
const int NOT_THERE @private = (int)0x80040201; // UIA_E_ELEMENTNOTAVAILABLE

struct Element @private
{
	void** simple;
	void** fragment;
	void** root;      // Only of the window
	void** invoke;
	void** toggle;
	void** selection;
	void** value;
	uint references;
	ulong id;         // Of the part. 0 is the window
}

struct Variant @private { ushort type; ushort[3] reserved; ulong value; ulong more; }
struct UiaRect @private { double left; double top; double width; double height; }

const Win32_GUID ID_UNKNOWN @private = { 0x00000000, 0x0000, 0x0000, x"c000000000000046" };
const Win32_GUID ID_SIMPLE @private = { 0xd6dd68d1, 0x86fd, 0x4332, x"86669abedea2d24c" };
const Win32_GUID ID_FRAGMENT @private = { 0xf7063da8, 0x8359, 0x439c, x"9297bbc5299a7d87" };
const Win32_GUID ID_ROOT @private = { 0x620ce2a5, 0xab8f, 0x40a9, x"86cbde3c75599b58" };
const Win32_GUID ID_INVOKE @private = { 0x54fcb24b, 0xe18e, 0x47a2, x"b4d3eccbe77599a2" };
const Win32_GUID ID_TOGGLE @private = { 0x56d00bd0, 0xc4f4, 0x433c, x"a8361a52a57e0892" };
const Win32_GUID ID_SELECTION @private = { 0x2acad808, 0xb2d4, 0x452d, x"a40791ff1ad167b2" };
const Win32_GUID ID_VALUE @private = { 0xc7935180, 0x6fb3, 0x4201, x"b1747df73adbf64a" };

extern fn Win32_HMODULE load_library(WString name) @cname("LoadLibraryW") @private;
extern fn void* get_address(Win32_HMODULE library, ZString name) @cname("GetProcAddress") @private;
extern fn void* make_string(Char16* text, uint length) @cname("SysAllocStringLen") @private;
extern fn void* make_array(ushort type, int first, uint count) @cname("SafeArrayCreateVector") @private;
extern fn int put_element(void* array, int* index, void* value) @cname("SafeArrayPutElement") @private;

alias Answer @private = fn Win32_LRESULT(win::Window, Win32_WPARAM, Win32_LPARAM, void*);
alias Host @private = fn int(win::Window, void**);
alias Raise @private = fn int(void*, int);
alias IsListening @private = fn Win32_BOOL();

Answer answer_with @private; // Loaded when the first tool asks: the library would take memory from everyone else
Host host_of @private;
Raise raise @private;
IsListening is_listening @private;
ulong told @private;         // The part that was announced last

fn Win32_LRESULT? answer(win::Window window, Win32_WPARAM w, Win32_LPARAM l)
{
	if ((int)l != -25) return NOT_FOUND~;
	if (!answer_with) @pool()
	{
		Win32_HMODULE library = load_library("uiautomationcore.dll".to_temp_wstring()!!);
		if (!library) return NOT_FOUND~;
		answer_with = (Answer)get_address(library, "UiaReturnRawElementProvider");
		host_of = (Host)get_address(library, "UiaHostProviderFromHwnd");
		raise = (Raise)get_address(library, "UiaRaiseAutomationEvent");
		is_listening = (IsListening)get_address(library, "UiaClientsAreListening");
	};
	if (!answer_with || !host_of || !raise || !is_listening) return NOT_FOUND~;
	Element* root = create(0);
	defer release_element(root);
	return answer_with(window, w, l, &root.simple);
}

fn void tell() // After a frame: the focus may be somewhere else
{
	if (!raise || !is_listening()) return;
	ulong focus = app::focus();
	if (told == focus) return;
	told = focus;
	if (!app::app.parts.find(told)) return;
	Element* element = create(told);
	const int FOCUS_CHANGED = 20005;
	raise(&element.simple, FOCUS_CHANGED);
	release_element(element);
}

fn Element* create(ulong id) @private
{
	Element* element = mem::new(Element);
	*element = { .simple = &simple_table, .fragment = &fragment_table, .root = &root_table, .invoke = &invoke_table,
	             .toggle = &toggle_table, .selection = &selection_table, .value = &value_table, .references = 1, .id = id };
	return element;
}

fn uint release_element(Element* e) @private
{
	if (--e.references > 0) return e.references;
	mem::free(e);
	return 0;
}

fn ui::Part* part_of(Element* e) @private => app::app.parts.find(e.id);

// Each interface gets its own three first functions, as it is at another place in the object

macro Element* owner(void* self, usz $offset) @private => (Element*)(self - $offset);

fn bool is_same(Win32_GUID* a, Win32_GUID* b) @private => *(char[16]*)a == *(char[16]*)b;

fn int query(Element* e, Win32_GUID* id, void** out) @private
{
	*out = null;
	ui::Part* part = part_of(e);
	switch
	{
		case is_same(id, &&ID_UNKNOWN) || is_same(id, &&ID_SIMPLE): *out = &e.simple;
		case is_same(id, &&ID_FRAGMENT): *out = &e.fragment;
		case is_same(id, &&ID_ROOT) && e.id == 0: *out = &e.root;
		case part == null: return NO_INTERFACE;
		case is_same(id, &&ID_INVOKE) && (part.role == BUTTON || part.role == ITEM): *out = &e.invoke;
		case is_same(id, &&ID_TOGGLE) && part.role == CHECK: *out = &e.toggle;
		case is_same(id, &&ID_SELECTION) && (part.role == RADIO || part.role == TAB): *out = &e.selection;
		case is_same(id, &&ID_VALUE) && part.role == FIELD: *out = &e.value;
		default: return NO_INTERFACE;
	}
	e.references++;
	return OK;
}

fn int query_simple(void* self, Win32_GUID* id, void** out) @private => query(owner(self, 0), id, out);
fn uint add_simple(void* self) @private => ++owner(self, 0).references;
fn uint release_simple(void* self) @private => release_element(owner(self, 0));
fn int query_fragment(void* self, Win32_GUID* id, void** out) @private => query(owner(self, 8), id, out);
fn uint add_fragment(void* self) @private => ++owner(self, 8).references;
fn uint release_fragment(void* self) @private => release_element(owner(self, 8));
fn int query_root(void* self, Win32_GUID* id, void** out) @private => query(owner(self, 16), id, out);
fn uint add_root(void* self) @private => ++owner(self, 16).references;
fn uint release_root(void* self) @private => release_element(owner(self, 16));
fn int query_invoke(void* self, Win32_GUID* id, void** out) @private => query(owner(self, 24), id, out);
fn uint add_invoke(void* self) @private => ++owner(self, 24).references;
fn uint release_invoke(void* self) @private => release_element(owner(self, 24));
fn int query_toggle(void* self, Win32_GUID* id, void** out) @private => query(owner(self, 32), id, out);
fn uint add_toggle(void* self) @private => ++owner(self, 32).references;
fn uint release_toggle(void* self) @private => release_element(owner(self, 32));
fn int query_selection(void* self, Win32_GUID* id, void** out) @private => query(owner(self, 40), id, out);
fn uint add_selection(void* self) @private => ++owner(self, 40).references;
fn uint release_selection(void* self) @private => release_element(owner(self, 40));
fn int query_value(void* self, Win32_GUID* id, void** out) @private => query(owner(self, 48), id, out);
fn uint add_value(void* self) @private => ++owner(self, 48).references;
fn uint release_value(void* self) @private => release_element(owner(self, 48));

// ---- What an element is

fn int get_options(void* self, int* options) @private
{
	*options = 0x2 | 0x20; // On the side of the program, on the thread of the window
	return OK;
}

fn int get_pattern(void* self, int pattern, void** out) @private
{
	Element* e = owner(self, 0);
	*out = null;
	switch (pattern)
	{
		case 10000: query(e, &&ID_INVOKE, out);
		case 10002: query(e, &&ID_VALUE, out);
		case 10010: query(e, &&ID_SELECTION, out);
		case 10015: query(e, &&ID_TOGGLE, out);
	}
	return OK;
}

fn void* string_of(String text) @private => @pool()
{
	Char16[]? wide = text.to_temp_utf16();
	if (catch wide) return make_string(null, 0);
	return make_string(wide.ptr, (uint)wide.len);
}

fn void put_bool(Variant* out, bool value) @private => *out = { .type = 11, .value = value ? 0xFFFF : 0 };
fn void put_int(Variant* out, int value) @private => *out = { .type = 3, .value = (ulong)value };

fn int get_property(void* self, int property, Variant* out) @private
{
	Element* e = owner(self, 0);
	*out = {};
	ui::Part* part = part_of(e);
	if (e.id != 0 && !part) return NOT_THERE;
	switch (property)
	{
		case 30003: // The type
			int type = 50032;
			if (part) switch (part.role)
			{
				case TEXT: type = 50020;
				case BUTTON: type = 50000;
				case TAB: type = 50019;
				case CHECK: type = 50002;
				case RADIO: type = 50013;
				case FIELD: type = 50004;
				case ITEM: type = 50007;
			}
			put_int(out, type);
		case 30005: *out = { .type = 8, .value = (ulong)(uptr)string_of(part ? part.name() : "Sextant") };
		case 30008: put_bool(out, part && part.id == app::focus());
		case 30009: put_bool(out, part && part.takes_focus);
		case 30010:
		case 30016:
		case 30017: put_bool(out, true);
	}
	return OK;
}

fn int get_host(void* self, void** out) @private
{
	*out = null;
	return owner(self, 0).id == 0 ? host_of(app::app.window, out) : OK;
}

// ---- Where it is among the others

fn bool is_told(ui::Part* part) @private // Without what is only there for the mouse. A name says it is for everyone
{
	return part.length > 0 && part - app::app.parts.all.get_ref(0) >= app::app.parts.top;
}

fn ui::Part* neighbor(sz at, int step) @private
{
	for (at += step; at >= 0 && at < app::app.parts.all.len(); at += step)
	{
		ui::Part* part = app::app.parts.all.get_ref(at);
		if (is_told(part)) return part;
	}
	return null;
}

fn int navigate(void* self, int direction, void** out) @private
{
	Element* e = owner(self, 8);
	*out = null;
	ui::Part* part = part_of(e);
	if (e.id == 0)
	{
		if (direction == 3) part = neighbor(-1, 1);
		if (direction == 4) part = neighbor(app::app.parts.all.len(), -1);
		if (part) *out = &create(part.id).fragment;
		return OK;
	}
	if (!part) return NOT_THERE;
	if (direction == 0)
	{
		*out = &create(0).fragment;
		return OK;
	}
	if (direction > 2) return OK;
	ui::Part* next = neighbor(part - app::app.parts.all.get_ref(0), direction == 1 ? 1 : -1);
	if (next) *out = &create(next.id).fragment;
	return OK;
}

fn int get_runtime_id(void* self, void** out) @private
{
	Element* e = owner(self, 8);
	*out = null;
	if (e.id == 0) return OK;
	*out = make_array(3, 0, 3);
	foreach (int i, int number : (int[]) { 3, (int)(uint)(e.id & 0xFFFFFFFF), (int)(uint)(e.id >> 32) }) put_element(*out, &i, &number);
	return OK;
}

fn int get_place(void* self, UiaRect* out) @private
{
	Element* e = owner(self, 8);
	*out = {};
	if (e.id == 0) return OK;
	ui::Part* part = part_of(e);
	if (!part) return NOT_THERE;
	Win32_POINT corner;
	win32::clientToScreen(app::app.window, &corner);
	float scale = render::scale();
	Box box = part.visible;
	*out = { (double)corner.x + (double)(box.x * scale), (double)corner.y + (double)(box.y * scale), (double)(box.width * scale), (double)(box.height * scale) };
	return OK;
}

fn int get_embedded(void* self, void** out) @private
{
	*out = null;
	return OK;
}

fn int set_focus(void* self) @private
{
	ui::Part* part = part_of(owner(self, 8));
	if (!part) return NOT_THERE;
	if (part.action == RESULT)
	{
		app::app.is_moved = true;
		app::choose((sz)part.value);
	}
	if (part.action == SETTING)
	{
		app::app.is_moved = true;
		app::app.setting = (Setting)(int)part.value;
		app::app.is_dirty = true;
	}
	wake();
	return OK;
}

fn int get_root(void* self, void** out) @private
{
	*out = &create(0).root;
	return OK;
}

fn int from_point(void* self, double x, double y, void** out) @private
{
	Win32_POINT corner;
	win32::clientToScreen(app::app.window, &corner);
	float scale = render::scale();
	ui::Part* part = app::app.parts.at((float)(x - corner.x) / scale, (float)(y - corner.y) / scale);
	*out = &create(part && is_told(part) ? part.id : 0).fragment;
	return OK;
}

fn int get_focus(void* self, void** out) @private
{
	*out = app::app.parts.find(app::focus()) ? &create(app::focus()).fragment : null;
	return OK;
}

// ---- What it can do

fn void wake() @private => (void)win32::postMessageW(app::app.window, 0, 0, 0); // The program may be asleep

fn int act(Element* e) @private
{
	ui::Part* part = part_of(e);
	if (!part) return NOT_THERE;
	@pool()
	{
		app::act(part, false);
	};
	wake();
	return OK;
}

fn int invoke(void* self) @private => act(owner(self, 24));
fn int toggle(void* self) @private => act(owner(self, 32));

fn int get_toggled(void* self, int* out) @private
{
	ui::Part* part = part_of(owner(self, 32));
	if (!part) return NOT_THERE;
	*out = part.is_on ? 1 : 0;
	return OK;
}

fn int select(void* self) @private => act(owner(self, 40));
fn int refuse(void* self) @private => (int)0x80131509; // Not possible: exactly one is chosen

fn int get_selected(void* self, int* out) @private
{
	ui::Part* part = part_of(owner(self, 40));
	if (!part) return NOT_THERE;
	*out = part.is_on ? 1 : 0;
	return OK;
}

fn int get_container(void* self, void** out) @private
{
	*out = null;
	return OK;
}

fn int set_text(void* self, WString text) @private => @pool()
{
	ui::Part* part = part_of(owner(self, 48));
	String? new_text = string::tfrom_wstring(text);
	if (!part || !@ok(new_text)) return NOT_THERE;
	Edit* edit = app::edit_of(part.value);
	edit.select_all();
	edit.insert(new_text!!);
	app::on_edited(edit);
	wake();
	return OK;
}

fn int get_text(void* self, void** out) @private
{
	ui::Part* part = part_of(owner(self, 48));
	*out = null;
	if (!part) return NOT_THERE;
	*out = string_of(app::edit_of(part.value).str());
	return OK;
}

fn int get_read_only(void* self, int* out) @private
{
	*out = 0;
	return OK;
}

// ---- The tables, in the order of UIAutomationCore.h

void*[7] simple_table @private = { &query_simple, &add_simple, &release_simple, &get_options, &get_pattern, &get_property, &get_host };
void*[9] fragment_table @private = {
	&query_fragment, &add_fragment, &release_fragment, &navigate, &get_runtime_id, &get_place, &get_embedded, &set_focus, &get_root };
void*[5] root_table @private = { &query_root, &add_root, &release_root, &from_point, &get_focus };
void*[4] invoke_table @private = { &query_invoke, &add_invoke, &release_invoke, &invoke };
void*[5] toggle_table @private = { &query_toggle, &add_toggle, &release_toggle, &toggle, &get_toggled };
void*[8] selection_table @private = {
	&query_selection, &add_selection, &release_selection, &select, &refuse, &refuse, &get_selected, &get_container };
void*[6] value_table @private = { &query_value, &add_value, &release_value, &set_text, &get_text, &get_read_only };
