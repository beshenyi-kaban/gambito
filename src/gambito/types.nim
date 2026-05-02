## Core type definitions shared across the engine.
##
## Squares use little-endian rank-file mapping: a1 = 0, h1 = 7, a8 = 56,
## h8 = 63. Files are 0..7 (a..h), ranks are 0..7 (1..8).

type
  Color* = enum
    cWhite = 0, cBlack = 1

  Piece* = enum
    pNone   = 0
    pPawn   = 1
    pKnight = 2
    pBishop = 3
    pRook   = 4
    pQueen  = 5
    pKing   = 6

  Square* = range[0 .. 63]
  Bitboard* = uint64

  CastleRight* = enum
    crWK, crWQ, crBK, crBQ
  CastleMask* = set[CastleRight]

  ## A move is packed into 16 bits:
  ##   bits  0..5  : from square
  ##   bits  6..11 : to square
  ##   bits 12..14 : promotion piece - 1 (0 = none, 1..4 = N..Q)
  ##   bit  15     : special flag (en passant / castle)
  Move* = distinct uint16

const
  NoMove* = Move(0)
  AllSquares* = 0.Square .. 63.Square

func `==`*(a, b: Move): bool {.borrow.}

func mkMove*(frm, to: Square, promo: Piece = pNone, special: bool = false): Move =
  var v = uint16(frm) or (uint16(to) shl 6)
  if promo != pNone:
    # promo encoded as (piece - 1), so knight=1 .. queen=4
    v = v or (uint16(ord(promo) - 1) shl 12)
  if special:
    v = v or 0x8000'u16
  result = Move(v)

func frm*(m: Move): Square    = Square(uint16(m) and 0x3F'u16)
func to*(m: Move):  Square    = Square((uint16(m) shr 6) and 0x3F'u16)
func promo*(m: Move): Piece =
  let p = (uint16(m) shr 12) and 0x7'u16
  if p == 0: pNone else: Piece(p + 1)
func special*(m: Move): bool  = (uint16(m) and 0x8000'u16) != 0

func opp*(c: Color): Color =
  if c == cWhite: cBlack else: cWhite
