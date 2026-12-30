// Finds files: with Everything if it is running, otherwise with Windows Search, over OLE DB. A thread does it and ends
// afterwards; the answer goes to the window, which owns it from then on.
module sextant::index;
import sextant::files, sextant::query, sextant::shell, sextant::win, std::os::win32, std::collections::list, std::thread;

struct Hit
{
	String path; // Owned
	bool is_folder;
}

struct Answer
{
	String text; // What was asked for. Owned
	List{Hit} hits; // The newest first
	bool has_failed;
}

fn void free_answer(Answer* answer)
{
	foreach (&hit : answer.hits) files::set_text(&hit.path, "");
	answer.hits.free();
	files::set_text(&answer.text, "");
	mem::free(answer);
}

struct Job @private { win::Window window; Answer* answer; }

fn bool start(win::Window window, String text) // The answer comes as WM_FILES
{
	Answer* answer = mem::new(Answer);
	answer.hits.init(mem);
	files::set_text(&answer.text, text);
	Job* job = mem::new(Job);
	*job = { window, answer };
	Thread thread;
	if (catch thread.create(&ask_on_thread, job))
	{
		free_answer(answer);
		mem::free(job);
		return false;
	}
	thread.detach();
	return true;
}

fn int ask_on_thread(void* data) @private
{
	Job* job = data;
	defer mem::free(job);
	shell::co_initialize(null, 2);
	defer shell::co_uninitialize();
	@pool_init(mem, shell::THREAD_POOL)
	{
		if (!ask_everything(job.answer))
		{
			String sql = query::sql(job.answer.text);
			job.answer.has_failed = sql.len == 0 || !ask(sql, job.answer);
		}
		keep_best(job.answer);
	};
	if (!win32::postMessageW(job.window, win::WM_FILES, 0, (Win32_LPARAM)(uptr)job.answer)) free_answer(job.answer);
	return 0;
}

fn void keep_best(Answer* answer) @private // The newest, but first those that are not buried
{
	List{Hit} best;
	best.init(mem);
	foreach (is_buried : (bool[]) { false, true })
	{
		foreach (&hit : answer.hits)
		{
			if (hit.path.len == 0 || best.len() >= query::MOST || query::is_buried(hit.path) != is_buried) continue;
			best.push(*hit);
			hit.path = ""; // It has moved
		}
	}
	foreach (&hit : answer.hits) files::set_text(&hit.path, "");
	answer.hits.free();
	answer.hits = best;
}

// ---- OLE DB. Its interfaces are called by their slots, as everywhere

struct Binding @private // DBBINDING
{
	usz ordinal; usz value; usz length; usz status; void* type_info; void* object; void* more;
	uint parts; uint owner; uint direction; usz most; uint flags; ushort type; char precision; char scale;
}
struct Row @private { uint path_status; Char16[1024] path; uint type_status; Char16[32] type; }
$assert(Binding::size == 88);
const usz TYPE_STATUS @private = 4 + 2048;
$assert(Row::size == TYPE_STATUS + 4 + 64);

extern fn int co_create(Win32_GUID* type, void* outer, uint context, Win32_GUID* id, void** out) @cname("CoCreateInstance") @private;

const Win32_GUID COLLATOR @private = { 0x9E175B8B, 0xF52A, 0x11D8, x"B9A5505054503030" };
const Win32_GUID ID_INITIALIZE @private = { 0x0c733a8b, 0x2a1c, 0x11ce, x"ade500aa0044773d" };
const Win32_GUID ID_CREATE_SESSION @private = { 0x0c733a5d, 0x2a1c, 0x11ce, x"ade500aa0044773d" };
const Win32_GUID ID_CREATE_COMMAND @private = { 0x0c733a1d, 0x2a1c, 0x11ce, x"ade500aa0044773d" };
const Win32_GUID ID_COMMAND_TEXT @private = { 0x0c733a27, 0x2a1c, 0x11ce, x"ade500aa0044773d" };
const Win32_GUID ID_ROWSET @private = { 0x0c733a7c, 0x2a1c, 0x11ce, x"ade500aa0044773d" };
const Win32_GUID ID_ACCESSOR @private = { 0x0c733a8c, 0x2a1c, 0x11ce, x"ade500aa0044773d" };
const Win32_GUID DEFAULT_DIALECT @private = { 0xc8b521fb, 0x5cf3, 0x11ce, x"ade500aa0044773d" };

alias Query @private = fn int(void*, Win32_GUID*, void**);
alias Initialize @private = fn int(void*);
alias Create @private = fn int(void*, void*, Win32_GUID*, void**);
alias SetCommand @private = fn int(void*, Win32_GUID*, WString);
alias Execute @private = fn int(void*, void*, Win32_GUID*, void*, sz*, void**);
alias CreateAccessor @private = fn int(void*, uint, usz, Binding*, usz, usz*, uint*);
alias NextRows @private = fn int(void*, usz, sz, sz, usz*, usz**);
alias GetData @private = fn int(void*, usz, usz, void*);
alias ReleaseRows @private = fn int(void*, usz, usz*, uint*, uint*, uint*);

fn bool ask(String sql, Answer* answer) @private // False if Windows Search does not answer
{
	void* source;
	void* sessions;
	void* commands;
	void* command;
	void* rows;
	void* accessors;
	defer foreach (object : (void*[]) { accessors, rows, command, commands, sessions, source }) shell::release(object);
	WString? wide = sql.to_temp_wstring();
	if (catch wide) return false;
	const uint IN_PROCESS = 1;
	if (co_create(&&COLLATOR, null, IN_PROCESS, &&ID_INITIALIZE, &source) < 0) return false;
	if (shell::call(source, 3, Initialize) < 0) return false;
	if (shell::call(source, 0, Query, &&ID_CREATE_SESSION, &sessions) < 0) return false;
	if (shell::call(sessions, 3, Create, null, &&ID_CREATE_COMMAND, &commands) < 0) return false;
	if (shell::call(commands, 3, Create, null, &&ID_COMMAND_TEXT, &command) < 0) return false;
	if (shell::call(command, 7, SetCommand, &&DEFAULT_DIALECT, wide) < 0) return false;
	sz changed;
	if (shell::call(command, 4, Execute, null, &&ID_ROWSET, null, &changed, &rows) < 0 || !rows) return false;
	if (shell::call(rows, 0, Query, &&ID_ACCESSOR, &accessors) < 0) return false;

	const uint VALUE_AND_STATUS = 1 | 4;
	const ushort TEXT = 130;
	Binding[2] bindings = {
		{ .ordinal = 1, .value = 4, .status = 0, .parts = VALUE_AND_STATUS, .most = 2048, .type = TEXT },
		{ .ordinal = 2, .value = TYPE_STATUS + 4, .status = TYPE_STATUS, .parts = VALUE_AND_STATUS, .most = 64, .type = TEXT },
	};
	usz accessor;
	const uint ROW_DATA = 2;
	if (shell::call(accessors, 4, CreateAccessor, ROW_DATA, 2, &bindings, 0, &accessor, null) < 0) return false;
	while (true)
	{
		usz count;
		usz* handles;
		if (shell::call(rows, 5, NextRows, 0, 0, query::MOST_ASKED, &count, &handles) < 0 || count == 0) break;
		for (usz i = 0; i < count; i++)
		{
			Row row;
			if (shell::call(rows, 4, GetData, handles[i], accessor, &row) >= 0) add(answer, &row);
		}
		shell::call(rows, 6, ReleaseRows, count, handles, null, null, null);
		shell::co_task_free(handles);
	}
	return true;
}

fn void add(Answer* answer, Row* row) @private => @pool()
{
	if (row.path_status != 0) return; // Longer than we can take
	String url = string::tfrom_wstring((WString)&row.path) ?? "";
	String type = row.type_status == 0 ? (string::tfrom_wstring((WString)&row.type) ?? "") : "";
	Hit hit = { .is_folder = type == "Directory" };
	files::set_text(&hit.path, query::path_of_url(url));
	if (hit.path.len > 0) answer.hits.push(hit);
}