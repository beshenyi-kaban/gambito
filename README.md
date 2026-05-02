# gambito

A compact chess engine library in [Nim](https://nim-lang.org/), aimed at
embedding into analysis tools, puzzle generators and tournament adjudicators.

## Features

- Bitboard board representation (little-endian rank-file mapping)
- Pseudo-legal and legal move generation, including castling and en passant
- FEN parser / serializer
- Zobrist hashing with incremental update
- Perft (move-path enumeration) for correctness testing
- Alpha-beta search with iterative deepening, transposition table, killer
  moves and a simple piece-square evaluation
- UCI-like text protocol helpers (no I/O loop)

## Building

```
nimble build
```

Requires Nim >= 1.6.

## Usage

```nim
import gambito

var pos = parseFen("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
let mv  = pos.findBestMove(depth = 6)
echo pos.uciOf(mv)
pos.make(mv)
```

## Status

The library is used in several analysis pipelines and passes a perft-5
suite from the standard test positions. Search is single-threaded.

## Layout

- `src/gambito/bitboard.nim` — bit twiddling primitives
- `src/gambito/position.nim` — board state, make/unmake
- `src/gambito/movegen.nim`  — move generation
- `src/gambito/zobrist.nim`  — Zobrist keys
- `src/gambito/eval.nim`     — static evaluation
- `src/gambito/search.nim`   — alpha-beta + TT
- `src/gambito/fen.nim`      — FEN I/O
- `src/gambito.nim`          — public facade

## License

MIT.
