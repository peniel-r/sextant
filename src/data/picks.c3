// What was picked for which letters, so that it comes first the next time: picks.jsonl. Knows nothing of windows.
module sextant::picks;
import sextant::files, sextant::json, std::collections::list, std::io;

const sz MOST = 400;

struct Pick
{
	String typed; // Small letters. Owned, as is the id
	String id;
	int count;
	long at;      // Counts all picks, so the order is known without a clock
}

struct Picks
{
	List{Pick} all;
	long last;
}

fn void Picks.free(&self)
{
	foreach (&pick : self.all) pick.free();
	self.all.free();
	*self = {};
}

fn void Pick.free(&self)
{
	files::set_text(&self.typed, "");
	files::set_text(&self.id, "");
}

fn void Picks.add(&self, String typed, String id) => @pool()
{
	if (!self.all.is_initialized()) self.all.init(mem);
	typed = typed.trim().to_lower_tcopy();
	self.last++;
	foreach (&pick : self.all)
	{
		if (pick.typed != typed || pick.id != id) continue;
		pick.count++;
		pick.at = self.last;
		return;
	}
	if (self.all.len() >= MOST)
	{
		sz oldest;
		foreach (i, &pick : self.all) if (pick.at < self.all[oldest].at) oldest = i;
		self.all[oldest].free();
		self.all.remove_at(oldest);
	}
	Pick pick = { .count = 1, .at = self.last };
	files::set_text(&pick.typed, typed);
	files::set_text(&pick.id, id);
	self.all.push(pick);
}

// What is added to the score of a match. The last pick for the same letters wins over everything else
fn int Picks.bonus(&self, String typed, String id)
{
	int bonus;
	long newest = -1;
	bool is_newest;
	foreach (&pick : self.all)
	{
		bool is_same = pick.typed == typed;
		if (is_same && pick.at > newest)
		{
			newest = pick.at;
			is_newest = pick.id == id;
		}
		if (pick.id != id) continue;
		int count = pick.count < 10 ? pick.count : 10;
		bonus += is_same ? 100 + 10 * count : pick.typed.starts_with(typed) ? 5 * count : count;
	}
	if (bonus > 350) bonus = 350;
	return is_newest ? bonus + 2000 : bonus;
}

fn void Picks.remove(&self, String id) // It does not exist any more
{
	for (sz i = self.all.len(); i > 0; i--)
	{
		Pick* pick = self.all.get_ref(i - 1);
		if (pick.id != id) continue;
		pick.free();
		self.all.remove_at(i - 1);
	}
}

fn long Picks.last_of(&self, String id) // When it was picked last. 0: never
{
	long at;
	foreach (&pick : self.all) if (pick.id == id && pick.at > at) at = pick.at;
	return at;
}

fn void Picks.read(&self, String text) => @pool() // A damaged line is left out: nothing depends on it
{
	if (!self.all.is_initialized()) self.all.init(mem);
	foreach (line : text.tsplit("\n"))
	{
		if (self.all.len() >= MOST) return;
		Pick? pick = read_pick(line);
		if (catch pick) continue;
		if (pick.at > self.last) self.last = pick.at;
		self.all.push(pick);
	}
}

fn Pick? read_pick(String line) @private
{
	json::Reader reader = { .text = line };
	reader.expect('{')!;
	Pick pick = { .count = 1 };
	defer catch pick.free();
	bool first = true;
	while (true)
	{
		json::Member? member = reader.next(first);
		if (catch err = member)
		{
			if (err != NOT_FOUND) return err~;
			break;
		}
		first = false;
		switch (member.key)
		{
			case "typed": files::set_text(&pick.typed, json::read_string(tmem, member.value)!);
			case "id": files::set_text(&pick.id, json::read_string(tmem, member.value)!);
			case "count": pick.count = member.value.to_int()!;
			case "at": pick.at = member.value.to_long()!;
		}
	}
	if (pick.id.len == 0 || pick.count < 1 || pick.at < 0) return json::DAMAGED~;
	return pick;
}

fn String Picks.write(&self) // Temporary
{
	DString out;
	out.tinit();
	foreach (&pick : self.all)
	{
		out.append_string(`{"typed":`);
		json::write_string(&out, pick.typed);
		out.append_string(`,"id":`);
		json::write_string(&out, pick.id);
		out.appendf(`,"count":%d,"at":%d}`, pick.count, pick.at);
		out.append_char('\n');
	}
	return out.str_view();
}
