## FEN parsing and serialization.
##
## Forsyth-Edwards Notation: a single string fully describing a position.
## Example (start position):
##   rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1

import strutils
import types, bitboard, position

const StartFen* =
  "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

proc pieceFromChar(ch: char): (Color, Piece) =
  case ch
  of 'P': (cWhite, pPawn)
  of 'N': (cWhite, pKnight)
  of 'B': (cWhite, pBishop)
  of 'R': (cWhite, pRook)
  of 'Q': (cWhite, pQueen)
  of 'K': (cWhite, pKing)
  of 'p': (cBlack, pPawn)
  of 'n': (cBlack, pKnight)
  of 'b': (cBlack, pBishop)
  of 'r': (cBlack, pRook)
  of 'q': (cBlack, pQueen)
  of 'k': (cBlack, pKing)
  else:   (cWhite, pNone)

proc charFromPiece(c: Color, pc: Piece): char =
  let base = case pc
    of pPawn:   'p'
    of pKnight: 'n'
    of pBishop: 'b'
    of pRook:   'r'
    of pQueen:  'q'
    of pKing:   'k'
    else:       '?'
  if c == cWhite: char(ord(base) - 32) else: base

proc parseFen*(s: string): Position =
  ## Parse a FEN string. Raises ValueError on malformed input.
  result = Position(epSquare: -1, fullmove: 1)
  let parts = s.splitWhitespace()
  if parts.len < 4:
    raise newException(ValueError, "FEN must have at least 4 fields")

  # Board (rank 8 first).
  var rank = 7
  var file = 0
  for ch in parts[0]:
    if ch == '/':
      dec rank
      file = 0
    elif ch in '1' .. '8':
      file += ord(ch) - ord('0')
    else:
      let (c, pc) = pieceFromChar(ch)
      if pc == pNone:
        raise newException(ValueError, "bad piece char in FEN: " & $ch)
      setPiece(result, c, pc, sq(file, rank))
      inc file

  # Side to move.
  result.stm = if parts[1] == "w": cWhite else: cBlack

  # Castling rights.
  result.castle = {}
  if parts[2] != "-":
    for ch in parts[2]:
      case ch
      of 'K': result.castle.incl crWK
      of 'Q': result.castle.incl crWQ
      of 'k': result.castle.incl crBK
      of 'q': result.castle.incl crBQ
      else: discard

  # En-passant target.
  if parts[3] != "-":
    let f = ord(parts[3][0]) - ord('a')
    let r = ord(parts[3][1]) - ord('1')
    result.epSquare = int8(r * 8 + f)

  # Halfmove and fullmove counters (optional).
  if parts.len >= 5:
    result.halfmove = parseInt(parts[4])
  if parts.len >= 6:
    result.fullmove = parseInt(parts[5])

  rebuildOcc(result)

proc toFen*(p: Position): string =
  ## Serialize the position back to FEN.
  result = ""
  for rank in countdown(7, 0):
    var run = 0
    for file in 0 .. 7:
      let s = sq(file, rank)
      let (c, pc) = p.pieceOn(s)
      if pc == pNone:
        inc run
      else:
        if run > 0: result.add($run); run = 0
        result.add(charFromPiece(c, pc))
    if run > 0: result.add($run)
    if rank > 0: result.add('/')

  result.add(' ')
  result.add(if p.stm == cWhite: 'w' else: 'b')
  result.add(' ')
  var cs = ""
  if crWK in p.castle: cs.add 'K'
  if crWQ in p.castle: cs.add 'Q'
  if crBK in p.castle: cs.add 'k'
  if crBQ in p.castle: cs.add 'q'
  if cs.len == 0: cs = "-"
  result.add(cs)
  result.add(' ')
  if p.epSquare < 0:
    result.add('-')
  else:
    let f = int(p.epSquare) and 7
    let r = int(p.epSquare) shr 3
    result.add(char(ord('a') + f))
    result.add(char(ord('1') + r))
  result.add(' ')
  result.add($p.halfmove)
  result.add(' ')
  result.add($p.fullmove)

proc uciOf*(p: Position, m: Move): string =
  ## Convert a move to its UCI string ("e2e4", "e7e8q").
  let f = m.frm
  let t = m.to
  result = ""
  result.add(char(ord('a') + (int(f) and 7)))
  result.add(char(ord('1') + (int(f) shr 3)))
  result.add(char(ord('a') + (int(t) and 7)))
  result.add(char(ord('1') + (int(t) shr 3)))
  case m.promo
  of pKnight: result.add 'n'
  of pBishop: result.add 'b'
  of pRook:   result.add 'r'
  of pQueen:  result.add 'q'
  else: discard
