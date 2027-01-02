// The history of the clipboard: keeping it, its files, and pasting. Snippets are pasted here, too.
module sextant::app;
import sextant::clipboard, sextant::clips, sextant::files, sextant::look, sextant::match, sextant::pictures, sextant::placeholders, sextant::render, sextant::shell, sextant::snippets, sextant::ui, sextant::win;
import std::collections::list, std::io, std::math;

const float SPLIT = 272; // Width of the list next to a preview

struct Paste // What the window still has to do
{
	bool is_wanted;
	bool is_only_copied; // And not pressed into the other window
	ClipKind kind;
	String text; // Owned, as is the path of the file that has it, if there is one
	String path;
	sz left; // The caret, after it was pasted
}

fn String clip_path(Clip* clip) => string::tformat(`%s\%s`, app.clip_folder, clip.file()); // Temporary
fn String clip_index() => string::tformat(`%s\index.jsonl`, app.clip_folder);

fn bool keeps_clips() => app.settings.clipboard_days > 0 && app.settings.clipboard_mb > 0;

fn bool listen_to_clips() // As the settings want it. False if Windows refuses
{
	bool wants = app.takes_clips && keeps_clips();
	if (wants == app.listens) return true;
	app.listens = wants && clipboard::listen(app.window);
	if (!wants) clipboard::ignore(app.window);
	return app.listens == wants;
}

fn void load_clips(String folder) => @pool()
{
	files::set_text(&app.clip_folder, folder);
	win::make_folder(folder);
	app.clips.read(files::read(clip_index()));
	delete_orphans();
	drop_old_clips();
	if (app.clips.lines <= app.clips.all.len() * 2 + 100) return;
	if (@ok(files::replace(clip_index(), app.clips.write()))) app.clips.lines = app.clips.all.len();
}

fn void delete_orphans() // Files without a clip, if the program ended in between. Only what has a name that we would give
{
	Path? folder = path::new(tmem, app.clip_folder);
	if (catch folder) return;
	PathList? all = path::ls(tmem, folder);
	if (catch all) return;
	foreach (one : all)
	{
		String name = one.basename();
		if (!name.ends_with(".png") && !name.ends_with(".txt")) continue;
		long? id = name[:name.len - 4].to_long();
		if (catch id) continue;
		sz at = app.clips.find(id);
		if (at >= 0 && app.clips.all[at].has_file() && app.clips.all[at].file() == name) continue;
		(void)file::delete(string::tformat(`%s\%s`, app.clip_folder, name));
	}
}

fn void drop_old_clips() => @pool() // All of them, if none should be kept
{
	if (app.clips.all.len() == 0) return;
	if (!keeps_clips())
	{
		foreach (&clip : app.clips.all) if (clip.has_file()) (void)file::delete(clip_path(clip));
		long last = app.clips.last;
		app.clips.free();
		app.clips.last = last;
		if (catch files::replace(clip_index(), "")) report("The clipboard history could not be deleted");
		return;
	}
	DString gone; // They are written at once, as there may be thousands
	gone.tinit();
	long bytes = app.settings.clipboard_mb * 1024 * 1024;
	while (Clip* old = app.clips.too_old(win::now(), app.settings.clipboard_days, bytes))
	{
		if (old.has_file()) (void)file::delete(clip_path(old));
		gone.append_string(clips::gone_line(old.id));
		app.clips.remove(old.id);
	}
	if (gone.len() > 0) write_line(gone.str_view());
}

fn void write_line(String line)
{
	app.clips.lines++;
	if (catch files::append(clip_index(), line)) report("The clipboard history could not be saved");
}

fn void drop_clip(long id) => @pool()
{
	sz at = app.clips.find(id);
	if (at < 0) return;
	Clip* clip = app.clips.all.get_ref(at);
	if (clip.has_file()) (void)file::delete(clip_path(clip));
	app.clips.remove(id);
	write_line(clips::gone_line(id));
}

fn void on_copied() // By another program
{
	if (!keeps_clips() || app.is_reading_clip || !clipboard::has_news(app.window)) return; // One at a time
	app.clips.last++;
	app.is_reading_clip = clipboard::start_reading(app.window, app.clip_folder, app.clips.last);
}

fn void on_clip(uint number, Clip* fresh) => @pool() // Takes it over. null if there was nothing to keep
{
	app.is_reading_clip = false;
	clipboard::last_read = number;
	defer on_copied(); // Something else may be there by now
	if (!fresh) return;
	defer mem::free(fresh);
	String place = place_at(app.current);
	Clip* same = app.clips.same_as(fresh);
	if (same)
	{
		fresh.pinned = same.pinned;
		drop_clip(same.id);
	}
	app.clips.add(*fresh);
	write_line(fresh.line());
	drop_old_clips();
	if (app.view == CLIPBOARD) search_again(place); // Also while it fades out
}

// ---- Among the results

fn void add_found_clips(Name* typed)
{
	foreach (i, &clip : app.clips.all)
	{
		if (!clip.is_in(app.filter) || !clip.fits(typed)) continue;
		// Those that are pinned, in their order, and then the newest first
		app.found.push({ .kind = CLIP, .at = i, .group = clip.pinned ? 0 : 1, .picked = clip.pinned ? -clip.pinned : i + 1 });
	}
}

fn void add_found_snippets(Name* typed)
{
	foreach (i, &one : app.snippets.all)
	{
		int score = typed.length > 0 ? one.score(typed) : 1;
		if (score > 0) app.found.push({ .kind = SNIPPET, .at = i, .score = score });
	}
}

fn Clip* clip_at(sz row)
{
	return row >= 0 && row < app.found.len() && app.found[row].kind == CLIP ? app.clips.all.get_ref(app.found[row].at) : null;
}

fn Snippet* snippet_at(sz row)
{
	return row >= 0 && row < app.found.len() && app.found[row].kind == SNIPPET ? app.snippets.all.get_ref(app.found[row].at) : null;
}

fn void paste(sz row, bool is_only_copied = false) => @pool()
{
	Paste* p = &app.paste;
	if (Snippet* one = snippet_at(row))
	{
		if (placeholders::asked(one.text).len == 0)
		{
			paste_text(fill_in(one.text, {}), is_only_copied);
			return;
		}
		begin_asking(one, is_only_copied);
		show_view(ASK);
		return;
	}
	else if (Clip* clip = clip_at(row))
	{
		p.kind = clip.kind;
		files::set_text(&p.text, clip.text);
		files::set_text(&p.path, clip.has_file() ? clip_path(clip) : "");
		if (p.path.len > 0 && !shell::exists(p.path))
		{
			report("Its file is not there any more");
			return;
		}
		Clip again = *clip; // Now it is the newest
		clip.text = "";
		app.clips.remove(again.id);
		again.at = win::now();
		app.clips.add(again);
		write_line(again.line());
	}
	else if (is_sum_at(row))
	{
		p.kind = TEXT;
		files::set_text(&p.text, app.sum.plain);
		files::set_text(&p.path, "");
	}
	else
	{
		return;
	}
	p.left = 0;
	p.is_wanted = true;
	p.is_only_copied = is_only_copied;
	app.has_put_snippet = false;
}

fn void open_clip(Clip* clip) => @pool() // A video does not play here: that alone would need all of our memory
{
	if (shell::open_file(clip.text))
	{
		report("");
		close();
		return;
	}
	report(string::tformat(shell::exists(clip.text) ? "%s could not be opened" : "%s is not there any more", clip.title()));
}

fn void pin(sz row) => @pool() // Or not any more
{
	Clip* clip = clip_at(row);
	if (!clip) return;
	String place = place_at(row);
	app.clips.pin(clip, !clip.pinned);
	write_line(clip.line());
	search();
	choose_place(place);
	app.is_moved = true;
}

fn void choose_filter() => @pool() // With a menu of Windows (W8)
{
	app.wants_filter = false;
	if (!app.is_open || app.view != CLIPBOARD) return;
	Part* button = app.parts.find(ui::id_of(FILTER));
	if (!button) return;
	float scale = render::scale();
	String[(int)Filter::len] names = clips::FILTER_NAMES;
	sz chosen = win::choose(app.window, &names, app.filter.ordinal, (int)(button.box.right() * scale), (int)((button.box.bottom() + 2) * scale));
	app.is_dirty = true;
	if (chosen < 0 || !app.is_open || app.view != CLIPBOARD) return;
	app.filter = (Filter)(int)chosen;
	search();
}

fn void delete_one(sz row)
{
	if (Clip* clip = clip_at(row)) drop_clip(clip.id);
	if (snippet_at(row))
	{
		app.snippets.remove(app.found[row].at);
		app.must_save = true;
		expand_changed();
	}
	sz count = app.found.len();
	float scrolled = app.scroll.target;
	search();
	if (row >= count - 1) row = count - 2;
	app.is_moved = true;
	app.scroll.set(scrolled);
	scroll_to(scrolled);
	choose(math::max(row, (sz)0));
}

// ---- What the chosen one looks like

fn bool has_picture(Clip* clip) => clip.kind == IMAGE || (clip.kind == FILES && !clip.has_file() && !clip.text.contains("\n"));

fn void ask_for_preview() => @pool()
{
	Clip* clip = clip_at(app.current);
	long id = app.view == CLIPBOARD && clip && has_picture(clip) ? clip.id : 0;
	if (id == app.preview_id) return;
	drop_preview();
	if (id == 0 || app.waits_for_preview) return; // When that one comes, this function is called again
	app.preview_id = id;
	bool is_ours = clip.kind == IMAGE;
	int width = (int)((WIDTH - SPLIT - 28) * render::scale());
	int height = (int)((LIST - 60) * render::scale());
	app.waits_for_preview = clipboard::start_preview(app.window, id, is_ours ? clip_path(clip) : clip.text, is_ours, width, height);
}

fn void drop_preview()
{
	if (app.preview) render::free_picture(&app.preview);
	app.preview_id = 0;
}

fn void on_preview(Preview* fresh) // Takes it over
{
	app.waits_for_preview = false;
	app.is_dirty = true;
	if (fresh.id == app.preview_id && app.is_open)
	{
		Picture* p = &fresh.picture;
		app.preview = render::picture(p.pixels, p.width, p.height);
		app.preview_size = { (float)p.width / render::scale(), (float)p.height / render::scale() };
	}
	clipboard::free_preview(fresh);
}

fn void draw_preview(Box box) => @pool()
{
	Palette* p = &app.look.palette;
	render::fill({ box.x, box.y, hair(), box.height }, p.hairline);
	Box inside = { box.x + 14, box.y + 12, box.width - 28, box.height - 48 };
	String about = "";
	String text = "";
	if (Snippet* one = snippet_at(app.current))
	{
		text = one.text;
		about = one.keyword.len > 0 ? string::tformat("Keyword %s", one.keyword) : "No keyword";
	}
	if (Clip* clip = clip_at(app.current))
	{
		String when = win::when(clip.at);
		about = string::tformat("Copied %s", when);
		if (clip.kind == IMAGE) about = string::tformat("%d × %d, copied %s", clip.width, clip.height, when);
		if (clip.has_file() && clip.kind != IMAGE) about = string::tformat("The beginning of %d KB, copied %s", clip.bytes / 1024 + 1, when);
		if (clip.kind != IMAGE) text = clip.text;
		if (has_picture(clip) && app.preview && app.preview_id == clip.id)
		{
			Point size = app.preview_size;
			float room = clip.kind == IMAGE ? inside.height : inside.height - 56; // The path is below
			float scale = math::min(1.0f, inside.width / size.x, room / size.y);
			Box place = { inside.x + (inside.width - size.x * scale) / 2, inside.y, size.x * scale, size.y * scale };
			render::draw_picture(app.preview, place);
			inside.y += place.height + 12;
			inside.height -= place.height + 12;
		}
	}
	if (text.len > 0) render::text(text, inside, p.text, { .wraps = true });
	Box line = { box.x + 14, box.bottom() - 30, box.width - 28, 20 };
	if (about.len > 0) add_part({ .role = TEXT, .box = line }, about);
	render::text(about, line, p.muted, { .size = 12 });
}