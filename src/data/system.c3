// What Windows itself can do, and the pages of its settings. They are found like apps, and can have a shortcut like them.
// The ids are saved, so they never change. Knows nothing of windows.
module sextant::system;
import sextant::match;

enum Act { PAGE, LOCK, SLEEP, HIBERNATE, SCREEN_OFF, SIGN_OUT, RESTART, SHUT_DOWN, EMPTY_BIN, MUTE, LOUDER, QUIETER, PLAY, NEXT, PREVIOUS }

const String PREFIX = "windows:";
const String PAGE_PREFIX = "windows:page/"; // Then what Windows calls it behind ms-settings:

struct Command
{
	Act act;
	String id;
	String name;
	String words; // That also find it, if at least three letters of one are typed
}

const Command[*] COMMANDS = {
	{ LOCK, "windows:lock", "Lock", "screen away" },
	{ SLEEP, "windows:sleep", "Sleep", "suspend standby" },
	{ HIBERNATE, "windows:hibernate", "Hibernate", "suspend" },
	{ SCREEN_OFF, "windows:screen-off", "Turn off the screen", "display monitor" },
	{ SIGN_OUT, "windows:sign-out", "Sign out", "log off logout logoff" },
	{ RESTART, "windows:restart", "Restart", "reboot" },
	{ SHUT_DOWN, "windows:shut-down", "Shut down", "shutdown power off" },
	{ EMPTY_BIN, "windows:empty-bin", "Empty the Recycle Bin", "trash delete" },
	{ MUTE, "windows:mute", "Mute or unmute", "sound volume silence" },
	{ LOUDER, "windows:louder", "Volume up", "louder sound" },
	{ QUIETER, "windows:quieter", "Volume down", "quieter sound" },
	{ PLAY, "windows:play", "Play or pause", "media music video stop" },
	{ NEXT, "windows:next", "Next track", "media music song skip" },
	{ PREVIOUS, "windows:previous", "Previous track", "media music song back" },

	{ PAGE, "windows:page/display", "Display", "screen monitor resolution scale brightness hdr" },
	{ PAGE, "windows:page/nightlight", "Night light", "blue warm" },
	{ PAGE, "windows:page/sound", "Sound", "audio speaker microphone output input" },
	{ PAGE, "windows:page/apps-volume", "Volume mixer", "audio" },
	{ PAGE, "windows:page/notifications", "Notifications", "disturb" },
	{ PAGE, "windows:page/quiethours", "Focus", "disturb quiet" },
	{ PAGE, "windows:page/powersleep", "Power and battery", "sleep energy screen" },
	{ PAGE, "windows:page/storagesense", "Storage", "disk drive space cleanup" },
	{ PAGE, "windows:page/multitasking", "Multitasking", "snap desktops alt tab" },
	{ PAGE, "windows:page/clipboard", "Clipboard of Windows", "sync" },
	{ PAGE, "windows:page/remotedesktop", "Remote Desktop", "rdp" },
	{ PAGE, "windows:page/about", "About this PC", "system information version name rename" },
	{ PAGE, "windows:page/bluetooth", "Bluetooth", "devices headphones pair" },
	{ PAGE, "windows:page/printers", "Printers and scanners", "devices" },
	{ PAGE, "windows:page/mousetouchpad", "Mouse", "pointer cursor speed" },
	{ PAGE, "windows:page/devices-touchpad", "Touchpad", "gestures" },
	{ PAGE, "windows:page/typing", "Typing", "keyboard autocorrect spelling" },
	{ PAGE, "windows:page/autoplay", "AutoPlay", "usb drive" },
	{ PAGE, "windows:page/usb", "USB", "devices" },
	{ PAGE, "windows:page/camera", "Cameras", "webcam" },
	{ PAGE, "windows:page/network-status", "Network and internet", "connection" },
	{ PAGE, "windows:page/network-wifi", "Wi-Fi", "wifi wlan wireless network internet" },
	{ PAGE, "windows:page/network-ethernet", "Ethernet", "lan cable network internet dns" },
	{ PAGE, "windows:page/network-vpn", "VPN", "network" },
	{ PAGE, "windows:page/network-mobilehotspot", "Mobile hotspot", "tethering network share" },
	{ PAGE, "windows:page/network-proxy", "Proxy", "network internet" },
	{ PAGE, "windows:page/network-airplanemode", "Airplane mode", "flight wireless" },
	{ PAGE, "windows:page/personalization", "Personalization", "appearance" },
	{ PAGE, "windows:page/personalization-background", "Background", "wallpaper desktop picture" },
	{ PAGE, "windows:page/colors", "Colors", "dark light mode accent transparency" },
	{ PAGE, "windows:page/themes", "Themes", "contrast icons desktop" },
	{ PAGE, "windows:page/lockscreen", "Lock screen", "picture" },
	{ PAGE, "windows:page/personalization-start", "Start menu", "pinned" },
	{ PAGE, "windows:page/taskbar", "Taskbar", "tray icons" },
	{ PAGE, "windows:page/fonts", "Fonts", "typeface" },
	{ PAGE, "windows:page/appsfeatures", "Installed apps", "uninstall remove programs" },
	{ PAGE, "windows:page/defaultapps", "Default apps", "browser open with" },
	{ PAGE, "windows:page/startupapps", "Startup apps", "autostart" },
	{ PAGE, "windows:page/optionalfeatures", "Optional features", "install" },
	{ PAGE, "windows:page/yourinfo", "Your info", "account picture" },
	{ PAGE, "windows:page/emailandaccounts", "Email and accounts", "mail" },
	{ PAGE, "windows:page/signinoptions", "Sign-in options", "password pin hello fingerprint face" },
	{ PAGE, "windows:page/otherusers", "Other users", "family account" },
	{ PAGE, "windows:page/backup", "Windows Backup", "onedrive" },
	{ PAGE, "windows:page/dateandtime", "Date and time", "clock zone" },
	{ PAGE, "windows:page/regionlanguage", "Language and region", "keyboard layout locale format country" },
	{ PAGE, "windows:page/speech", "Speech", "voice" },
	{ PAGE, "windows:page/gaming-gamemode", "Game Mode", "gaming" },
	{ PAGE, "windows:page/gaming-gamebar", "Game Bar", "gaming xbox" },
	{ PAGE, "windows:page/easeofaccess-display", "Text size", "accessibility larger" },
	{ PAGE, "windows:page/easeofaccess-visualeffects", "Visual effects", "accessibility animation transparency scrollbars" },
	{ PAGE, "windows:page/easeofaccess-mousepointer", "Mouse pointer and touch", "accessibility cursor size" },
	{ PAGE, "windows:page/easeofaccess-magnifier", "Magnifier", "accessibility zoom" },
	{ PAGE, "windows:page/easeofaccess-highcontrast", "Contrast themes", "accessibility high" },
	{ PAGE, "windows:page/easeofaccess-narrator", "Narrator", "accessibility screen reader" },
	{ PAGE, "windows:page/easeofaccess-keyboard", "Accessibility keyboard", "sticky keys print" },
	{ PAGE, "windows:page/privacy", "Privacy and security", "permissions" },
	{ PAGE, "windows:page/privacy-webcam", "Camera access", "privacy webcam permissions" },
	{ PAGE, "windows:page/privacy-microphone", "Microphone access", "privacy permissions" },
	{ PAGE, "windows:page/privacy-location", "Location", "privacy gps permissions" },
	{ PAGE, "windows:page/search-permissions", "Search permissions", "privacy history" },
	{ PAGE, "windows:page/cortana-windowssearch", "Searching Windows", "index indexing folders" },
	{ PAGE, "windows:page/windowsupdate", "Windows Update", "upgrade" },
	{ PAGE, "windows:page/windowsdefender", "Windows Security", "defender virus antivirus firewall" },
	{ PAGE, "windows:page/recovery", "Recovery", "reset" },
	{ PAGE, "windows:page/activation", "Activation", "license key" },
	{ PAGE, "windows:page/troubleshoot", "Troubleshoot", "problem repair fix" },
	{ PAGE, "windows:page/developers", "For developers", "advanced terminal sudo" },
};

fn Command* find(String id) // null: an older or newer Sextant may have known it
{
	foreach (&one : COMMANDS) if (one.id == id) return one;
	return null;
}

fn String Command.page(&self) => self.act == PAGE ? self.id[PAGE_PREFIX.len..] : "";

fn String Command.question(&self) // What costs unsaved work by mistake asks first. Windows itself asks about its bin
{
	switch (self.act)
	{
		case SIGN_OUT: return "Sign out?\n\nAll your programs will be closed.";
		case RESTART: return "Restart this PC?\n\nAll your programs will be closed.";
		case SHUT_DOWN: return "Shut down this PC?\n\nAll your programs will be closed.";
		default: return "";
	}
}

fn bool Command.stays(&self) => self.act == MUTE || self.act == LOUDER || self.act == QUIETER; // The window, as one press is rarely enough
fn bool Command.is_harmless(&self) => self.act == PAGE || self.stays(); // A test may really do it

// Of two that fit alike the app comes first, and letters that are only somewhere in the name are not enough: there are
// many of these, and nobody has installed them
fn int score(int by_name, Name* words, Name* typed)
{
	const int LEAST = 300;
	const int LESS = 100;
	const int BY_WORD = 500;
	int score = by_name < LEAST ? 0 : by_name - LESS;
	return score < BY_WORD && match::begins_words(words, typed) ? BY_WORD : score;
}