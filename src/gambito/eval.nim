## Static evaluation.
##
## Returns a score in centipawns from the side-to-move's perspective:
## positive means the side to move is better.
##
## The evaluation combines material balance with simple piece-square
## tables. It is intentionally compact; tuning is the user's
## responsibility.

import types, bitboard, position

const
  PawnVal*   = 100
  KnightVal* = 320
  BishopVal* = 330
  RookVal*   = 500
  QueenVal*  = 900
  KingVal*   = 20000

# Piece-square tables are written from White's perspective with a1 at
# index 0. Black mirrors via vertical flip when looked up.
const PawnPST: array[64, int] = [
   0,  0,  0,  0,  0,  0,  0,  0,
   5, 10, 10,-20,-20, 10, 10,  5,
   5, -5,-10,  0,  0,-10, -5,  5,
   0,  0,  0, 20, 20,  0,  0,  0,
   5,  5, 10, 25, 25, 10,  5,  5,
  10, 10, 20, 30, 30, 20, 10, 10,
  50, 50, 50, 50, 50, 50, 50, 50,
   0,  0,  0,  0,  0,  0,  0,  0,
]

const KnightPST: array[64, int] = [
  -50,-40,-30,-30,-30,-30,-40,-50,
  -40,-20,  0,  5,  5,  0,-20,-40,
  -30,  5, 10, 15, 15, 10,  5,-30,
  -30,  0, 15, 20, 20, 15,  0,-30,
  -30,  5, 15, 20, 20, 15,  5,-30,
  -30,  0, 10, 15, 15, 10,  0,-30,
  -40,-20,  0,  0,  0,  0,-20,-40,
  -50,-40,-30,-30,-30,-30,-40,-50,
]

const BishopPST: array[64, int] = [
  -20,-10,-10,-10,-10,-10,-10,-20,
  -10,  5,  0,  0,  0,  0,  5,-10,
  -10, 10, 10, 10, 10, 10, 10,-10,
  -10,  0, 10, 10, 10, 10,  0,-10,
  -10,  5,  5, 10, 10,  5,  5,-10,
  -10,  0,  5, 10, 10,  5,  0,-10,
  -10,  0,  0,  0,  0,  0,  0,-10,
  -20,-10,-10,-10,-10,-10,-10,-20,
]

const RookPST: array[64, int] = [
   0,  0,  5, 10, 10,  5,  0,  0,
  -5,  0,  0,  0,  0,  0,  0, -5,
  -5,  0,  0,  0,  0,  0,  0, -5,
  -5,  0,  0,  0,  0,  0,  0, -5,
  -5,  0,  0,  0,  0,  0,  0, -5,
  -5,  0,  0,  0,  0,  0,  0, -5,
   5, 10, 10, 10, 10, 10, 10,  5,
   0,  0,  0,  0,  0,  0,  0,  0,
]

const QueenPST: array[64, int] = [
  -20,-10,-10, -5, -5,-10,-10,-20,
  -10,  0,  5,  0,  0,  0,  0,-10,
  -10,  5,  5,  5,  5,  5,  0,-10,
    0,  0,  5,  5,  5,  5,  0, -5,
   -5,  0,  5,  5,  5,  5,  0, -5,
  -10,  0,  5,  5,  5,  5,  0,-10,
  -10,  0,  0,  0,  0,  0,  0,-10,
  -20,-10,-10, -5, -5,-10,-10,-20,
]

const KingPST: array[64, int] = [
   20, 30, 10,  0,  0, 10, 30, 20,
   20, 20,  0,  0,  0,  0, 20, 20,
  -10,-20,-20,-20,-20,-20,-20,-10,
  -20,-30,-30,-40,-40,-30,-30,-20,
  -30,-40,-40,-50,-50,-40,-40,-30,
  -30,-40,-40,-50,-50,-40,-40,-30,
  -30,-40,-40,-50,-50,-40,-40,-30,
  -30,-40,-40,-50,-50,-40,-40,-30,
]

func value*(pc: Piece): int =
  case pc
  of pPawn:   PawnVal
  of pKnight: KnightVal
  of pBishop: BishopVal
  of pRook:   RookVal
  of pQueen:  QueenVal
  of pKing:   KingVal
  else:       0

func pstFor(pc: Piece): ptr array[64, int] =
  case pc
  of pPawn:   addr PawnPST
  of pKnight: addr KnightPST
  of pBishop: addr BishopPST
  of pRook:   addr RookPST
  of pQueen:  addr QueenPST
  of pKing:   addr KingPST
  else:       nil

proc evaluate*(p: Position): int =
  ## Side-to-move-relative score.
  var white = 0
  var black = 0
  for pc in pPawn .. pKing:
    let tab = pstFor(pc)
    for s in squares(p.pieces[cWhite][pc]):
      white += value(pc) + tab[int(s)]
    for s in squares(p.pieces[cBlack][pc]):
      # mirror vertically for black
      black += value(pc) + tab[int(s) xor 56]
  let score = white - black
  if p.stm == cWhite: score else: -score
