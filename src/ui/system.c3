// Windows itself among the apps: what it can do and the pages of its settings.
module sextant::app;
import sextant::files, sextant::match, sextant::picks, sextant::power, sextant::shell, sextant::system, sextant::ui, sextant::win;

fn bool is_ours(String id) => id.starts_with(OWN) || id.starts_with(system::PREFIX); // No app of Windows, so it has no icon and no file

fn void add_system(Apps* apps)
{
	bool can_hibernate = power::can_hibernate();
	foreach (&command : system::COMMANDS)
	{
		if (command.act == HIBERNATE && !can_hibernate) continue;
		App one = { .key = match::prepare(command.name), .words = match::prepare(command.words), .is_system = true };
		files::set_text(&one.name, command.name);
		files::set_text(&one.id, command.id);
		apps.push(one);
	}
}

fn int score_of(App* one, Name* typed)
{
	int score = match::score(&one.key, typed);
	return one.is_system ? system::score(score, &one.words, typed) : score;
}

fn Command* command_at(sz row)
{
	App* one = app_at(row);
	return one && one.is_system ? system::find(one.id) : null;
}

fn IconKind icon_of_command(Command* command)
{
	switch (command.act)
	{
		case PAGE: return SLIDERS;
		case LOCK: return LOCK;
		case SLEEP:
		case SCREEN_OFF: return SLEEP;
		case HIBERNATE: return HIBERNATE;
		case SIGN_OUT: return SIGN_OUT;
		case RESTART: return RESTART;
		case SHUT_DOWN: return POWER;
		case EMPTY_BIN: return BIN;
		case MUTE: return MUTED;
		case LOUDER:
		case QUIETER: return VOLUME;
		case PLAY: return PLAY;
		case NEXT: return FORWARD;
		case PREVIOUS: return BACKWARD;
	}
}

fn void want_command(String id) // A message box waits for the user, and a message of Windows must not
{
	files::set_text(&app.command, id);
}

fn void obey(Command* command) => @pool()
{
	if (app.is_apart && !command.is_harmless())
	{
		report(string::tformat("Only pretended: %s", command.name));
		return;
	}
	bool is_done = command.act == PAGE ? shell::open_url(string::tformat("ms-settings:%s", command.page())) : power::start(app.window, command.act);
	if (!is_done) on_not_done(command.act);
}

fn void on_not_done(Act act) => @pool()
{
	String name = "It";
	foreach (&one : system::COMMANDS) if (one.act == act && act != PAGE) name = one.name;
	win::notify(app.window, act == EMPTY_BIN ? "The Recycle Bin is empty already" : act == PAGE ? "Windows could not open its settings" : string::tformat("“%s” did not work. Windows does not allow it now", name));
}