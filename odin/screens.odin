package poker_solitaire

import "core:fmt"

// The screens as a view model: `make_view` lists what the page shows, `line_label` what is at the
// end of each line, and `click` runs an action. All wording is here, a first draft for the user
// to approve.

TITLE :: "Poker Solitaire of SPLORR!!"

HOW_TO_PLAY := [?]string {
	"Ye get 25 cards, one at a time, and put each one somewhere on the grid. Once it's down, it's down. Ye don't get to see what's coming, and it's never what ye wanted.",
	"When the grid's full, ye've got twelve poker hands: five rows, five columns, and the two diagonals. The order of the cards in a hand doesn't matter.",
	"The numbers round the edge are what each hand is worth so far. An ace can be high or low in a straight.",
	"The points aren't in the usual poker order. They go by how hard a hand is to make on a grid, so a straight beats a flush here.",
}

HAND_NAME := [Hand]string {
	.Nothing        = "Nothing",
	.Pair           = "Pair",
	.Two_Pair       = "Two pair",
	.Flush          = "Flush",
	.Three          = "Three of a kind",
	.Full_House     = "Full house",
	.Straight       = "Straight",
	.Four           = "Four of a kind",
	.Straight_Flush = "Straight flush",
}

// At the end of a line, where there is little room.
HAND_LABEL := [Hand]string {
	.Nothing        = "",
	.Pair           = "pair",
	.Two_Pair       = "2 pair",
	.Flush          = "flush",
	.Three          = "3 same",
	.Full_House     = "full house",
	.Straight       = "straight",
	.Four           = "4 same",
	.Straight_Flush = "straight flush",
}

RANK_NAME := [RANKS]string{"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"}

Screen :: enum u8 {
	Title,
	How_To_Play,
	Give_Up, // are ye sure?
	Play,
}

// web/index.html has these in the same order.
Elem_Kind :: enum u8 {
	Title,
	Text,
	Stat,
	Good,
	Button,
	Points, // a row of the table: a name, a tab, and a number
}

// web/index.html names some of these by number for its keys; a test pins them.
Action :: enum u8 {
	None,
	Play,
	How_To_Play,
	Menu,
	Deal,
	Place, // the next card, on a spot
	Give_Up,
}

Elem :: struct {
	kind:   Elem_Kind,
	action: Action,
	text:   string,
}

View :: struct {
	elems: [24]Elem,
	count: int,
}

App :: struct {
	game:     Game,
	screen:   Screen,
	seed:     u64,
	new_best: bool, // the game that just ended
}

@(private = "file")
add :: proc(v: ^View, kind: Elem_Kind, text: string, action := Action.None) {
	v.elems[v.count] = {kind, action, text}
	v.count += 1
}

@(private = "file")
add_points :: proc(v: ^View) {
	#reverse for points, hand in POINTS {
		if points > 0 {add(v, .Points, fmt.tprintf("%s\t%d", HAND_NAME[hand], points))}
	}
}

@(private = "file")
add_record :: proc(v: ^View, g: ^Game) {
	if g.games == 0 {return}
	tenths := (int(g.total) * 10 + int(g.games) / 2) / int(g.games)
	add(v, .Stat, fmt.tprintf("Best: %d · Average: %d.%d · Games: %d", g.best, tenths / 10, tenths % 10, g.games))
}

make_view :: proc(a: ^App) -> (v: View) {
	g := &a.game
	add(&v, .Title, TITLE)
	switch a.screen {
	case .Title:
		add(&v, .Text, "Twenty-five cards, twelve poker hands, and nobody to bluff but yerself.")
		add_record(&v, g)
		add(&v, .Button, bool(g.dealt) && !finished(g) ? "Carry on" : "Deal", .Play)
		add(&v, .Button, "How to Play", .How_To_Play)
	case .How_To_Play:
		for line in HOW_TO_PLAY {add(&v, .Text, line)}
		add_points(&v)
		add(&v, .Button, "Back", .Menu)
	case .Give_Up:
		add(&v, .Text, fmt.tprintf("Ye've put down %d of 25 cards. Deal again and this one doesn't count, but ye'll know.", g.placed))
		add(&v, .Button, "Deal again", .Deal)
		add(&v, .Button, "Go back to it", .Play)
	case .Play:
		if finished(g) {
			add(&v, .Good, fmt.tprintf("%s. %s", points_text(score(g)), a.new_best ? "That's the best ye've done." : "It would've been more if the cards had been better."))
			add_record(&v, g)
			add(&v, .Button, "Deal again (N)", .Deal)
		} else {
			add(&v, .Stat, fmt.tprintf("Card %d of 25 · %s so far", g.placed + 1, points_text(score(g))))
			if g.placed == 0 {add(&v, .Text, "Click a spot to put the card there.")}
			if g.placed > 0 {add(&v, .Button, "Give up on this one", .Give_Up)}
		}
		add(&v, .Button, "Menu", .Menu)
		add_points(&v)
	}
	return
}

@(private = "file")
points_text :: proc(n: int) -> string {
	return fmt.tprintf("%d %s", n, n == 1 ? "point" : "points")
}

// --- The grid

show_grid :: proc(a: ^App) -> bool {return a.screen == .Play}

// What stands at the end of a line: its hand so far, and how many cards are in it.
line_label :: proc(a: ^App, line: int) -> (label: string, points, cards: int) {
	hand: Hand
	hand, cards = line_hand(&a.game, line)
	return HAND_LABEL[hand], POINTS[hand], cards
}

// --- Clicks

click :: proc(a: ^App, action: Action, arg := 0) {
	g := &a.game
	#partial switch action {
	case .How_To_Play:
		a.screen = .How_To_Play
	case .Menu:
		a.screen = .Title
	case .Play:
		if !g.dealt || finished(g) {deal(g, &a.seed)}
		a.screen = .Play
	case .Give_Up:
		if a.screen == .Play && g.placed > 0 && !finished(g) {a.screen = .Give_Up}
	case .Deal:
		// A game under way is only thrown away from the screen that asks.
		if a.screen == .Give_Up || a.screen == .Play && finished(g) {
			deal(g, &a.seed)
			a.screen = .Play
		}
	case .Place:
		if a.screen != .Play {return}
		best, games := g.best, g.games
		if place(g, arg) && finished(g) {a.new_best = games == 0 || g.best > best}
	}
}
