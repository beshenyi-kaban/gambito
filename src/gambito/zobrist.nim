## Zobrist hashing.
##
## Keys are derived from a deterministic xorshift64* PRNG so that hashes
## are reproducible across runs. The set of random words covers:
##   - 12 piece kinds * 64 squares
##   - 4 castling rights
##   - 8 en-passant files
##   - 1 side-to-move (XORed when it is Black's turn)

import types, bitboard

const Seed = 0x9E3779B97F4A7C15'u64

type ZKeys = object
  piece:  array[Color, array[Piece, array[64, uint64]]]
  castle: array[CastleRight, uint64]
  ep:     array[8, uint64]
  stm:    uint64

var Z*: ZKeys

proc xorshift64s(state: var uint64): uint64 =
  state = state xor (state shr 12)
  state = state xor (state shl 25)
  state = state xor (state shr 27)
  result = state * 0x2545F4914F6CDD1D'u64

proc initZobrist*() =
  var s = Seed
  for c in Color:
    for pc in pPawn .. pKing:
      for sq in 0 .. 63:
        Z.piece[c][pc][sq] = xorshift64s(s)
  for cr in CastleRight:
    Z.castle[cr] = xorshift64s(s)
  for f in 0 .. 7:
    Z.ep[f] = xorshift64s(s)
  Z.stm = xorshift64s(s)

proc pieceKey*(c: Color, pc: Piece, s: Square): uint64 {.inline.} =
  Z.piece[c][pc][int(s)]

proc castleKey*(cr: CastleRight): uint64 {.inline.} = Z.castle[cr]
proc epKey*(file: int): uint64 {.inline.} = Z.ep[file]
proc stmKey*(): uint64 {.inline.} = Z.stm
