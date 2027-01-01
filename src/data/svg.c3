// The icons of Oxygen are SVG files beside the program: which drawing to take, and its color. Knows nothing of windows.
module sextant::svg;

const int[*] DRAWINGS = { 16, 22, 24, 32 }; // Each has lines of 1 px at its own size
const String ANY_COLOR @private = "currentColor";

struct Size
{
	int drawing;
	int times; // Pixels for each of the drawing, and so the width of its lines
}

// The nearest first, as not every icon has all of them. Only whole multiples, or the lines would be blurred (I2)
fn Size[DRAWINGS.len] sizes_for(int size, float scale)
{
	int times = (int)(scale + 0.49f);
	if (times < 1) times = 1;
	float wanted = (float)size * scale;
	Size[DRAWINGS.len] all;
	foreach (i, drawing : DRAWINGS)
	{
		sz at = i;
		while (at > 0 && distance(drawing * times, wanted) < distance(all[at - 1].drawing * times, wanted))
		{
			all[at] = all[at - 1];
			at--;
		}
		all[at] = { drawing, times };
	}
	return all;
}

fn float distance(int pixels, float wanted) @private => (float)pixels > wanted ? (float)pixels - wanted : wanted - (float)pixels;

fn String colored(String text, uint color) // Temporary. Direct2D does not know currentColor
{
	DString out;
	out.tinit();
	sz from;
	sz i;
	while (i < text.len)
	{
		if (!text[i..].starts_with(ANY_COLOR))
		{
			i++;
			continue;
		}
		out.append_string(text[from:i - from]);
		out.appendf("#%06x", color & 0xFFFFFF);
		i += ANY_COLOR.len;
		from = i;
	}
	out.append_string(text[from..]);
	return out.str_view();
}
