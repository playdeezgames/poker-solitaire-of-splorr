#+build !js
package poker_solitaire

import "core:fmt"
import "core:strings"
import "core:testing"

PAGE :: #load("../web/index.html", string)

expect :: testing.expect
expect_value :: testing.expect_value

// "10h" and so on; suits in the page's order, s h d c.
@(private = "file")
card :: proc(name: string) -> int {
	suit := strings.index_byte("shdc", name[len(name) - 1])
	for r, i in RANK_NAME {
		if r == name[:len(name) - 1] {return suit * RANKS + i}
	}
	return -1
}

@(private = "file")
hand :: proc(names: string) -> Hand {
	cards: [SIDE]int
	n := 0
	rest := names
	for name in strings.split_iterator(&rest, " ") {
		cards[n] = card(name)
		n += 1
	}
	return best_hand(cards[:n])
}

@(test)
hands_are_what_they_look_like :: proc(t: ^testing.T) {
	expect_value(t, hand("2h 5s 9d Jc Ks"), Hand.Nothing)
	expect_value(t, hand("2h 2s 9d Jc Ks"), Hand.Pair)
	expect_value(t, hand("2h 2s 9d 9c Ks"), Hand.Two_Pair)
	expect_value(t, hand("2h 5h 9h Jh Kh"), Hand.Flush)
	expect_value(t, hand("2h 2s 2d Jc Ks"), Hand.Three)
	expect_value(t, hand("2h 2s 2d Kc Ks"), Hand.Full_House)
	expect_value(t, hand("6h 4s 5d 8c 7s"), Hand.Straight)
	expect_value(t, hand("Ah 4s 5d 2c 3s"), Hand.Straight)
	expect_value(t, hand("Ah Ks Jd Qc 10s"), Hand.Straight)
	expect_value(t, hand("Qh Ks Ad 2c 3s"), Hand.Nothing) // not round the corner
	expect_value(t, hand("2h 2s 2d 2c Ks"), Hand.Four)
	expect_value(t, hand("6h 4h 5h 8h 7h"), Hand.Straight_Flush)
	expect_value(t, hand("Ah Kh Jh Qh 10h"), Hand.Straight_Flush)
	expect_value(t, hand("Ac 2c 3c 4c 5c"), Hand.Straight_Flush)
	// Not five cards yet.
	expect_value(t, hand("6h 4h 5h 8h"), Hand.Nothing)
	expect_value(t, hand("2h 2s 2d"), Hand.Three)
	expect_value(t, hand("2h 2s 9d 9c"), Hand.Two_Pair)
	expect_value(t, best_hand(nil), Hand.Nothing)
}

// The well-known counts for every five-card hand there is.
@(test)
every_hand_in_the_pack_is_counted_right :: proc(t: ^testing.T) {
	n: [Hand]int
	for a in 0 ..< CARDS {
		for b in a + 1 ..< CARDS {
			for c in b + 1 ..< CARDS {
				for d in c + 1 ..< CARDS {
					for e in d + 1 ..< CARDS {n[best_hand({a, b, c, d, e})] += 1}
				}
			}
		}
	}
	expect_value(t, n, [Hand]int{
		.Nothing = 1302540, .Pair = 1098240, .Two_Pair = 123552, .Flush = 5108, .Three = 54912,
		.Full_House = 3744, .Straight = 10200, .Four = 624, .Straight_Flush = 40,
	})
}

@(test)
twelve_lines_of_five :: proc(t: ^testing.T) {
	expect_value(t, LINES, 12)
	times: [SPOTS]int
	for l in 0 ..< LINES {
		seen: [SPOTS]bool
		for i in 0 ..< SIDE {
			s := line_spot(l, i)
			expect(t, s >= 0 && s < SPOTS && !seen[s])
			seen[s] = true
			times[s] += 1
		}
	}
	for n, s in times {
		x, y := s % SIDE, s / SIDE
		expect_value(t, n, 2 + int(x == y) + int(x + y == SIDE - 1)) // the middle is in four
	}
}

@(test)
a_whole_game :: proc(t: ^testing.T) {
	a := App{seed = 3}
	click(&a, .Play)
	g := &a.game
	expect(t, sound(g))
	for i in 0 ..< SPOTS {
		expect_value(t, next_card(g), int(g.deck[i]))
		before := score(g)
		click(&a, .Place, i)
		expect(t, score(g) >= before, "cards never spoil a hand")
		click(&a, .Place, i) // taken
		expect_value(t, g.placed, i32(i + 1))
	}
	expect(t, finished(g) && sound(g) && a.new_best)
	expect_value(t, next_card(g), -1)
	expect_value(t, g.games, 1)
	expect_value(t, int(g.best), score(g))
	first := g.deck
	click(&a, .Deal)
	expect_value(t, g.placed, 0)
	expect(t, g.deck != first)
	expect_value(t, g.games, 1)
}

@(test)
giving_up_asks_first :: proc(t: ^testing.T) {
	a := App{seed = 3}
	click(&a, .Play)
	click(&a, .Give_Up)
	expect_value(t, a.screen, Screen.Play) // nothing to give up
	click(&a, .Place, 12)
	deck := a.game.deck
	click(&a, .Deal)
	expect_value(t, a.game.deck, deck)
	click(&a, .Give_Up)
	click(&a, .Place, 1)
	expect_value(t, a.game.placed, 1)
	click(&a, .Play)
	expect_value(t, a.game.deck, deck)
	click(&a, .Menu)
	click(&a, .Play) // carry on
	expect_value(t, a.game.placed, 1)
	click(&a, .Give_Up)
	click(&a, .Deal)
	expect_value(t, a.game.placed, 0)
	expect_value(t, a.game.games, 0)
}

@(test)
broken_saves_are_refused :: proc(t: ^testing.T) {
	g: Game
	expect(t, sound(&g))
	seed: u64 = 1
	deal(&g, &seed)
	expect(t, sound(&g))
	g.deck[0] = g.deck[1]
	expect(t, !sound(&g))
	deal(&g, &seed)
	g.placed = 2 // both on spot 0
	expect(t, !sound(&g))
	g.placed = 40
	expect(t, !sound(&g))
}

// Not a rule, a yardstick: what no thought and a little thought score.
@(test)
thinking_pays :: proc(t: ^testing.T) {
	GAMES :: 400
	sums: [2]int
	seed: u64 = 99
	for thinks in 0 ..< 2 {
		g: Game
		for _ in 0 ..< GAMES {
			deal(&g, &seed)
			for !finished(&g) {
				best, most := -1, -1
				for s in 0 ..< SPOTS {
					if card_at(&g, s) >= 0 {continue}
					worth := 0
					if thinks == 1 {
						h := g
						h.spot[h.placed] = u8(s)
						h.placed += 1
						worth = score(&h) * 4
						// The same rank or suit in line, a little.
						for l in 0 ..< LINES {
							on := false
							for i in 0 ..< SIDE {on |= line_spot(l, i) == s}
							if !on {continue}
							for i in 0 ..< SIDE {
								c := card_at(&g, line_spot(l, i))
								if c >= 0 && abs(rank_of(c) - rank_of(next_card(&g))) < SIDE {worth += 1}
							}
						}
					}
					if worth > most {best, most = s, worth}
				}
				place(&g, best)
			}
		}
		sums[thinks] = int(g.total)
		fmt.eprintfln("%s: average %d, best %d", thinks == 1 ? "a little thought" : "no thought", g.total / GAMES, g.best)
	}
	expect(t, sums[1] * 2 > sums[0] * 3)
}

@(test)
the_page_tables_match :: proc(t: ^testing.T) {
	expect(t, strings.contains(PAGE, `const KIND = ["h1", "text", "stat", "good", "button", "points"];`))
	expect(t, strings.contains(PAGE, `const RANK = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"];`))
	expect_value(t, [?]int{int(Action.Deal), int(Action.Place)}, [?]int{4, 5})
	expect(t, strings.contains(PAGE, `const DEAL = 4, PLACE = 5;`))
}
