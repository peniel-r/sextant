module sextant::look_test @test;
import sextant::look, std::core::test, std::math;

fn void springs_do_not_overshoot()
{
	Spring s = { .value = 0 };
	s.aim(100, 0.3f);
	float last;
	for (int i = 0; i < 100; i++)
	{
		s.step(0.01f);
		assert(s.value >= last && s.value <= 100.001f);
		last = s.value;
		if (i == 29) assert(math::abs(s.value - 99) < 0.1f, "%s", s.value);
	}
	assert(s.is_done());
}

fn void springs_do_not_depend_on_frames()
{
	Spring coarse = { .value = 0 };
	coarse.aim(100, 0.3f);
	Spring fine = coarse;
	coarse.step(0.1f);
	for (int i = 0; i < 100; i++) fine.step(0.001f);
	assert(math::abs(coarse.value - fine.value) < 0.05f);
	float speed = coarse.velocity;
	coarse.aim(0, 0.3f); // Turning around keeps the speed (V3)
	coarse.step(0.0001f);
	assert(coarse.velocity > speed * 0.9f);
}

fn void takes_as_long_as_in_AppDesign()
{
	float[2][*] expected = { { 0, 0.140f }, { 72, 0.19f }, { -250, 0.24f }, { 600, 0.30f }, { 1e6f, 0.400f } };
	foreach (e : expected) assert(math::abs(look::seconds_for(e[0], true) - e[1]) < 0.005f, "%s", e[0]);
	test::eq(look::seconds_for(600, false), 0.0f);
}

fn void grows_out_of_its_origin()
{
	Box origin = { 100, 100, 40, 20 };
	Box target = { 90, 130, 300, 400 };
	Grown end = look::grow_from(origin, target, 1, 1);
	assert(math::abs(end.scale_x - 1) < 0.001f && math::abs(end.x - 90) < 0.01f && math::abs(end.y - 130) < 0.01f);
	test::eq(end.opacity, 1.0f);
	Grown begin = look::grow_from(origin, target, 0, 0);
	test::eq(begin.box.width, 40.0f);
	test::eq(begin.opacity, 0.0f);
}

fn void everything_can_be_read()
{
	for (int i = 0; i < 1000; i++)
	{
		uint accent = look::from_hsl((float)(i % 36) * 10, (float)(i % 5) / 4, 0.05f + (float)(i % 10) / 10);
		foreach (is_dark : (bool[]) { false, true })
		{
			Palette p = look::palette_create(accent, is_dark);
			foreach (surface : (uint[]) { p.pastel, p.well, p.field, p.frost })
			{
				assert(look::contrast(p.text, surface) >= 4.5f && look::contrast(p.muted, surface) >= 4.5f);
				assert(look::contrast(p.negative, surface) >= 4.5f);
			}
			assert(look::contrast(p.on_accent, p.accent) >= 4.5f);
			assert(look::contrast(p.accent, p.pastel) >= 3);
		}
	}
}

fn void same_palette() // Or every message of Windows about any setting would draw the window again
{
	Palette dark = look::palette_create(0xFF3F7E9C, true);
	Palette again = look::palette_create(0xFF3F7E9C, true);
	Palette light = look::palette_create(0xFF3F7E9C, false);
	Palette other = look::palette_create(0xFFFFE600, true);
	test::eq(dark.is_same(&again), true);
	test::eq(dark.is_same(&light), false);
	test::eq(dark.is_same(&other), false);
}

fn void icons_that_cannot_be_seen()
{
	uint[300] pixels; // The first third is empty
	for (int i = 100; i < 300; i++) pixels[i] = 0xFFFFFFFF;
	Tone white = look::tone_of(&pixels);
	assert(white.is_pale && !white.is_dark);
	assert(white.is_lost_on(0xFFF5F9FC) && white.is_lost_on(0xFFFFE600) && !white.is_lost_on(0xFF1C2024) && !white.is_lost_on(0xFF3F7E9C));
	for (int i = 100; i < 300; i++) pixels[i] = 0x80808080; // White again, half of it to be seen through
	white = look::tone_of(&pixels);
	assert(white.is_pale && !white.is_dark);
	for (int i = 100; i < 300; i++) pixels[i] = 0xFF000000;
	Tone black = look::tone_of(&pixels);
	assert(!black.is_pale && black.is_dark && black.is_lost_on(0xFF1C2024) && !black.is_lost_on(0xFFF5F9FC));
	for (int i = 100; i < 160; i++) pixels[i] = 0xFFFFFFFF; // Enough of both
	Tone both = look::tone_of(&pixels);
	assert(!both.is_pale && !both.is_dark);
	Tone none = look::tone_of(pixels[:100]);
	assert(!none.is_pale && !none.is_dark);
}
