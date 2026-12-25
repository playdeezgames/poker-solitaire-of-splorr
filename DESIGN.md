# Design

Poker Solitaire: 25 cards from one pack, one at a time, onto a 5 by 5 grid.

## The user's (December 25, 2026)

- The game, from the agent's pick off the 50 Games list.
- **Both diagonals count: "there are two diagonals, so its 12 hands, not 10."** The middle spot is in four hands, the corners and the rest of the diagonals in three, the others in two.

## The agent's, told to the user and open to change

- **The English table:** straight flush 30, four 16, straight 12, full house 10, three 6, flush 5, two pair 3, pair 1. The American one follows the usual poker order.
- No taking back, because the next card is the whole game. The save after every card keeps a reload from being one.
- Every line shows what it is worth so far. Cards added later never make that less.
- Best, average and games played are kept. A game given up doesn't count.
- The name, and all wording.

## Yardstick

Over 400 games each, cards put down in order average 9 points; a simple bot that likes near ranks averages 24, with a best of 58. The traditional good score of 70 is for the ten-hand game played well.
