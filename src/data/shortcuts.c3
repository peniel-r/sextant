// Which shortcut starts which app: shortcuts.jsonl. Knows nothing of windows.
module sextant::shortcuts;
import sextant::files, sextant::json, sextant::keys, std::collections::list;

const sz MOST = 100;

struct Binding
{
	Shortcut keys;
	String app;  // Its id. Owned, as is the name
	String name; // To speak of it while the apps are not read yet
}

struct Shortcuts
{
	List{Binding} all;
}

fn void Binding.free(&self)
{
	files::set_text(&self.app, "");
	files::set_text(&self.name, "");
}

fn void Shortcuts.free(&self)
{
	foreach (&one : self.all) one.free();
	self.all.free();
	*self = {};
}

fn Binding* Shortcuts.of_keys(&self, Shortcut keys)
{
	foreach (&one : self.all) if (one.keys.is_same(keys)) return one;
	return null;
}

fn Binding* Shortcuts.of_app(&self, String app)
{
	foreach (&one : self.all) if (one.app == app) return one;
	return null;
}

fn void Shortcuts.set(&self, String app, String name, Shortcut keys) // An app has one, and a shortcut one app
{
	Binding fresh = { .keys = keys };
	files::set_text(&fresh.app, app);
	files::set_text(&fresh.name, name);
	if (Binding* old = self.of_keys(keys)) self.remove(old.app);
	self.remove(fresh.app);
	if (!self.all.is_initialized()) self.all.init(mem);
	self.all.push(fresh);
}

fn void Shortcuts.remove(&self, String app)
{
	foreach (i, &one : self.all)
	{
		if (one.app != app) continue;
		one.free();
		self.all.remove_at(i);
		return;
	}
}

fn void Shortcuts.read(&self, String text) => @pool() // A line that cannot be used is left out
{
	foreach (line : text.tsplit("\n"))
	{
		if (self.all.len() >= MOST) return;
		self.read_line(line)!!;
	}
}

fn void? Shortcuts.read_line(&self, String line)
{
	json::Reader reader = { .text = line };
	if (catch reader.expect('{')) return;
	Shortcut keys;
	String app;
	String name;
	bool first = true;
	while (true)
	{
		json::Member? member = reader.next(first);
		if (catch err = member)
		{
			if (err != NOT_FOUND) return;
			break;
		}
		first = false;
		String? value = json::read_string(tmem, member.value);
		if (catch value) continue;
		switch (member.key)
		{
			case "keys":
				Shortcut? read = keys::parse(value);
				if (try read) keys = read;
			case "app": app = value;
			case "name": name = value;
		}
	}
	if (keys.key != 0 && app.len > 0) self.set(app, name, keys);
}

fn String Shortcuts.write(&self) // Temporary
{
	DString out;
	out.tinit();
	foreach (&one : self.all)
	{
		out.appendf(`{"keys":"%s","name":`, one.keys.text());
		json::write_string(&out, one.name);
		out.append_string(`,"app":`);
		json::write_string(&out, one.app);
		out.append_string("}\n");
	}
	return out.str_view();
}

// Whether a window belongs to an app. Windows knows an app by its id, but many programs do not say theirs
fn bool is_window_of(String app, String app_path, String window_app, String window_path) => @pool()
{
	if (window_app.len > 0 && window_app.to_lower_tcopy() == app.to_lower_tcopy()) return true;
	if (app_path.len == 0 || app_path.to_lower_tcopy() != window_path.to_lower_tcopy()) return false;
	// The same program. If it does say another id, the window may be another app, such as a web app of the browser.
	// An id that is a path was only made up by Windows, so it cannot contradict
	return window_app.len == 0 || app.contains(`\`);
}