## Board state.
##
## A Position holds twelve piece bitboards (one per color/piece pair),
## color occupancy aggregates, side to move, castling rights, the
## en-passant target square (or -1 if none), the halfmove clock used for
## the fifty-move rule, and the fullmove counter.

import types, bitboard

type
  Undo* = object
    move*:        Move
    captured*:    Piece
    castle*:      CastleMask
    epSquare*:    int8         ## previous en-passant target (-1 if none)
    halfmove*:    int
    zobrist*:     uint64

  Position* = object
    pieces*:    array[Color, array[Piece, Bitboard]] ## indexed [color][piece]
    occ*:       array[Color, Bitboard]
    occAll*:    Bitboard
    stm*:       Color           ## side to move
    castle*:    CastleMask
    epSquare*:  int8            ## en-passant target square or -1
    halfmove*:  int             ## halfmove clock (50-move rule)
    fullmove*:  int
    key*:       uint64          ## Zobrist key (maintained incrementally)
    history*:   seq[Undo]

func empty*(p: Position): Bitboard {.inline.} = not p.occAll

func pieceOn*(p: Position, s: Square): (Color, Piece) =
  ## Returns (cWhite, pNone) if the square is empty.
  let b = bit(s)
  for c in Color:
    if (p.occ[c] and b) != 0:
      for pc in pPawn .. pKing:
        if (p.pieces[c][pc] and b) != 0:
          return (c, pc)
  return (cWhite, pNone)

proc rebuildOcc*(p: var Position) =
  for c in Color:
    var bb: Bitboard = 0
    for pc in pPawn .. pKing:
      bb = bb or p.pieces[c][pc]
    p.occ[c] = bb
  p.occAll = p.occ[cWhite] or p.occ[cBlack]

proc setPiece*(p: var Position, c: Color, pc: Piece, s: Square) {.inline.} =
  p.pieces[c][pc] = p.pieces[c][pc] or bit(s)

proc clearSquare*(p: var Position, s: Square) {.inline.} =
  let m = not bit(s)
  for c in Color:
    for pc in pPawn .. pKing:
      p.pieces[c][pc] = p.pieces[c][pc] and m

func kingSquare*(p: Position, c: Color): Square {.inline.} =
  ## Caller is responsible for ensuring the side has a king on the board.
  lsb(p.pieces[c][pKing])
