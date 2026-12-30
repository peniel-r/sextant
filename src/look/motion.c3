// Motion as in AppDesign (motion.md), from its reference/appdesign.h. Lengths are in device-independent pixels.
module sextant::look;
import std::math;

struct Box
{
	float x;
	float y;
	float width;
	float height;
}

fn float Box.right(self) => self.x + self.width;
fn float Box.bottom(self) => self.y + self.height;
fn bool Box.has(self, float x, float y) => x >= self.x && x < self.right() && y >= self.y && y < self.bottom();
fn Box Box.inset(self, float x, float y) => { self.x + x, self.y + y, self.width - 2 * x, self.height - 2 * y };
fn Box Box.moved(self, float x, float y) => { self.x + x, self.y + y, self.width, self.height };

// Critically damped: it never overshoots. To change direction midway, set only `target` and `rate`
struct Spring
{
	float value;
	float velocity;
	float target;
	float rate;
}

const float SPRING_99 = 6.6384; // rate * time at which 99% of the way is done
const float WAY_BACK = 2.0f / 3; // What closes takes this part of the time
const float ARC_LEAD = 0.6;      // The leading axis takes this part of the time

fn void Spring.step(&self, float dt)
{
	float away = self.value - self.target;
	float push = self.velocity + self.rate * away;
	float decay = math::exp(-self.rate * dt);
	self.value = self.target + (away + push * dt) * decay;
	self.velocity = (self.velocity - self.rate * push * dt) * decay;
}

fn bool Spring.is_done(&self, float pixels = 1) // `pixels` is what one unit of the value moves on the screen
{
	return math::abs(self.value - self.target) * pixels < 0.5f && math::abs(self.velocity) * pixels < 10;
}

fn void Spring.set(&self, float value) => *self = { .value = value, .target = value, .rate = 1 };

fn void Spring.aim(&self, float target, float seconds)
{
	self.target = target;
	if (seconds <= 0)
	{
		self.set(target);
		return;
	}
	self.rate = SPRING_99 / seconds;
}

fn float seconds_for(float distance, bool is_animated) // V4. 0 means: at once
{
	if (!is_animated) return 0;
	return math::clamp(0.130f + 0.007f * math::sqrt(math::abs(distance)), 0.140f, 0.400f);
}

struct Grown // Draw the content at x, y with both scales, clipped to `box`
{
	Box box;
	float x;
	float y;
	float scale_x;
	float scale_y;
	float opacity;
}

// One frame of a surface that grows out of what opened it (V6). The progress of each axis goes from 0 to 1
fn Grown grow_from(Box origin, Box target, float progress_x, float progress_y)
{
	float middle_x = origin.x + origin.width / 2;
	float middle_y = origin.y + origin.height / 2;
	float width = math::min(origin.width, target.width);
	float height = width * target.height / target.width;
	float x = math::clamp(middle_x - width / 2, target.x, target.right() - width);
	float y = math::clamp(middle_y - height / 2, target.y, math::max(target.y, target.bottom() - height));
	Box box = {
		x + (target.x - x) * progress_x, y + (target.y - y) * progress_y,
		width + (target.width - width) * progress_x, height + (target.height - height) * progress_y
	};
	// The axis that is behind would need a smaller scale. Half of the difference is squeezed, the other half cut off
	float scale = math::max(box.width / target.width, box.height / target.height);
	float scale_x = scale * math::sqrt(box.width / (target.width * scale));
	float scale_y = scale * math::sqrt(box.height / (target.height * scale));
	float side_x = math::clamp((middle_x - target.x) / target.width, 0.0f, 1.0f);
	float side_y = math::clamp((middle_y - target.y) / target.height, 0.0f, 1.0f);
	return {
		.box = box,
		.x = box.x + (box.width - target.width * scale_x) * side_x,
		.y = box.y + (box.height - target.height * scale_y) * side_y,
		.scale_x = scale_x,
		.scale_y = scale_y,
		.opacity = math::clamp(progress_y * 2, 0.0f, 1.0f)
	};
}
