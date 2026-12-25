package poker_solitaire

// The pure game: 25 cards, one at a time, onto a 5 by 5 grid. The rows, the columns and both
// diagonals are twelve poker hands. No text, no drawing.

SIDE :: 5
SPOTS :: SIDE * SIDE
CARDS :: 52
RANKS :: 13
LINES :: SIDE * 2 + 2 // rows from the top, columns from the left, then the diagonals

DOWN :: SIDE * 2 // the diagonal from the top left
UP :: DOWN + 1 // the diagonal from the bottom left

// Saved as plain bytes, so every size is spelled out.
Game :: struct {
	deck:   [SPOTS]u8, // the cards in the order they are dealt
	spot:   [SPOTS]u8, // where each went
	placed: i32,
	dealt:  b32, // false before the first deal
	games:  i32, // finished
	total:  i32, // points in all of those
	best:   i32,
}

rank_of :: proc(card: int) -> int {return card % RANKS} // 0 is a two, 12 an ace
suit_of :: proc(card: int) -> int {return card / RANKS}

// Worst first.
Hand :: enum u8 {
	Nothing,
	Pair,
	Two_Pair,
	Flush,
	Three,
	Full_House,
	Straight,
	Four,
	Straight_Flush,
}

// The English table: by how hard a hand is to make on a grid.
POINTS := [Hand]int {
	.Nothing        = 0,
	.Pair           = 1,
	.Two_Pair       = 3,
	.Flush          = 5,
	.Three          = 6,
	.Full_House     = 10,
	.Straight       = 12,
	.Four           = 16,
	.Straight_Flush = 30,
}

@(private = "file")
rand :: proc(seed: ^u64, n: int) -> int {
	seed^ += 0x9E3779B97F4A7C15
	z := seed^
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	return int((z ~ (z >> 31)) % u64(n))
}

deal :: proc(g: ^Game, seed: ^u64) {
	pack: [CARDS]u8
	for &c, i in pack {c = u8(i)}
	for i in 0 ..< SPOTS {
		j := i + rand(seed, CARDS - i)
		pack[i], pack[j] = pack[j], pack[i]
		g.deck[i] = pack[i]
	}
	g.placed = 0
	g.dealt = true
}

finished :: proc(g: ^Game) -> bool {return bool(g.dealt) && g.placed == SPOTS}

// The card at a spot, or -1.
card_at :: proc(g: ^Game, spot: int) -> int {
	for s, i in g.spot[:g.placed] {
		if int(s) == spot {return int(g.deck[i])}
	}
	return -1
}

// The card to place next, or -1.
next_card :: proc(g: ^Game) -> int {
	return bool(g.dealt) && g.placed < SPOTS ? int(g.deck[g.placed]) : -1
}

place :: proc(g: ^Game, spot: int) -> bool {
	if next_card(g) < 0 || spot < 0 || spot >= SPOTS || card_at(g, spot) >= 0 {return false}
	g.spot[g.placed] = u8(spot)
	g.placed += 1
	if finished(g) {
		points := i32(score(g))
		g.games += 1
		g.total += points
		g.best = max(g.best, points)
	}
	return true
}

line_spot :: proc(line, i: int) -> int {
	switch line {
	case 0 ..< SIDE:
		return line * SIDE + i
	case SIDE ..< DOWN:
		return i * SIDE + line - SIDE
	case DOWN:
		return i * (SIDE + 1)
	}
	return (SIDE - 1 - i) * SIDE + i
}

// What some cards are worth already. With fewer than five, only what more cards can't spoil.
best_hand :: proc(cards: []int) -> Hand {
	counts: [RANKS]int
	flush := len(cards) == SIDE
	low, high := RANKS, -1
	for c in cards {
		counts[rank_of(c)] += 1
		low, high = min(low, rank_of(c)), max(high, rank_of(c))
		if suit_of(c) != suit_of(cards[0]) {flush = false}
	}
	pairs, most := 0, 0
	for n in counts {
		pairs += int(n == 2)
		most = max(most, n)
	}
	// An ace is high or low, and doesn't go round the corner.
	ace_low := counts[12] == 1 && counts[0] == 1 && counts[1] == 1 && counts[2] == 1 && counts[3] == 1
	straight := len(cards) == SIDE && most == 1 && (high - low == SIDE - 1 || ace_low)
	switch {
	case straight && flush:
		return .Straight_Flush
	case most == 4:
		return .Four
	case straight:
		return .Straight
	case most == 3 && pairs == 1:
		return .Full_House
	case most == 3:
		return .Three
	case flush:
		return .Flush
	case pairs == 2:
		return .Two_Pair
	case pairs == 1:
		return .Pair
	}
	return .Nothing
}

line_hand :: proc(g: ^Game, line: int) -> (hand: Hand, cards: int) {
	held: [SIDE]int
	for i in 0 ..< SIDE {
		if c := card_at(g, line_spot(line, i)); c >= 0 {
			held[cards] = c
			cards += 1
		}
	}
	return best_hand(held[:cards]), cards
}

score :: proc(g: ^Game) -> (n: int) {
	for line in 0 ..< LINES {
		hand, _ := line_hand(g, line)
		n += POINTS[hand]
	}
	return
}

// Whether kept bytes make a real game.
sound :: proc(g: ^Game) -> bool {
	if g.placed < 0 || g.placed > SPOTS || g.games < 0 || g.best < 0 || g.total < 0 {return false}
	if !g.dealt {return g.placed == 0}
	seen: [CARDS]bool
	for c in g.deck {
		if c >= CARDS || seen[c] {return false}
		seen[c] = true
	}
	used: [SPOTS]bool
	for s in g.spot[:g.placed] {
		if s >= SPOTS || used[s] {return false}
		used[s] = true
	}
	return true
}
