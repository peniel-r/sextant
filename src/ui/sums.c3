// What the calculator says to what was typed.
module sextant::app;
import sextant::calculator, sextant::files, sextant::win;

struct Sum
{
	String shown; // Owned, as is the other
	String plain; // To copy. Without marks between thousands, as other programs may not read them
}

fn bool solve(String typed) => @pool() // False if it is no calculation
{
	files::set_text(&app.sum.shown, "");
	files::set_text(&app.sum.plain, "");
	Marks marks = { win::mark_of_numbers(true), win::mark_of_numbers(false) };
	Solution? solution = calculator::solve(typed, marks.decimal == "," ? ',' : '.', win::today());
	if (catch solution) return false;
	files::set_text(&app.sum.shown, solution.is_date ? win::date_of(solution.day, true) : calculator::write(&solution, marks, true));
	files::set_text(&app.sum.plain, solution.is_date ? win::date_of(solution.day, false) : calculator::write(&solution, marks, false));
	return app.sum.shown.len > 0;
}