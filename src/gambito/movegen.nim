## Move generation.
##
## We generate pseudo-legal moves first and filter for legality (king not
## left in check) inside `make`/`unmake`. Sliding piece attacks use
## simple ray walks; this is fast enough for the search depths used in
## practice and avoids the magic-bitboard table generation step.

import types, bitboard, position

# ---------------------------------------------------------------------------
#  Attack tables (knight, king) and ray attack helpers.
# ---------------------------------------------------------------------------

var KnightAtk: array[64, Bitboard]
var KingAtk:   array[64, Bitboard]

proc initAttackTables*() =
  for s in 0 .. 63:
    let b = 1'u64 shl s
    var n: Bitboard = 0
    # 8 knight offsets, masked to avoid file wrap-around
    n = n or ((b and not FileA) shl 15)            # +2 rank, -1 file
    n = n or ((b and not FileH) shl 17)            # +2 rank, +1 file
    n = n or ((b and not (FileA or (FileA shl 1))) shl  6)  # +1 rank, -2 file
    n = n or ((b and not (FileH or (FileH shr 1))) shl 10)  # +1 rank, +2 file
    n = n or ((b and not (FileA or (FileA shl 1))) shr 10)  # -1 rank, -2 file
    n = n or ((b and not (FileH or (FileH shr 1))) shr  6)  # -1 rank, +2 file
    n = n or ((b and not FileA) shr 17)            # -2 rank, -1 file
    n = n or ((b and not FileH) shr 15)            # -2 rank, +1 file
    KnightAtk[s] = n

    var k: Bitboard = 0
    k = k or north(b) or south(b) or east(b) or west(b)
    k = k or ne(b) or nw(b) or se(b) or sw(b)
    KingAtk[s] = k

proc rayAttacks(occ: Bitboard, frm: Square,
                shifter: proc(b: Bitboard): Bitboard {.noSideEffect.}): Bitboard =
  var b = bit(frm)
  result = 0
  while true:
    b = shifter(b)
    if b == 0: break
    result = result or b
    if (b and occ) != 0: break

proc bishopAttacks*(s: Square, occ: Bitboard): Bitboard =
  result = rayAttacks(occ, s, ne) or rayAttacks(occ, s, nw) or
           rayAttacks(occ, s, se) or rayAttacks(occ, s, sw)

proc rookAttacks*(s: Square, occ: Bitboard): Bitboard =
  result = rayAttacks(occ, s, north) or rayAttacks(occ, s, south) or
           rayAttacks(occ, s, east)  or rayAttacks(occ, s, west)

proc queenAttacks*(s: Square, occ: Bitboard): Bitboard =
  bishopAttacks(s, occ) or rookAttacks(s, occ)

proc knightAttacks*(s: Square): Bitboard {.inline.} = KnightAtk[int(s)]
proc kingAttacks*(s: Square):   Bitboard {.inline.} = KingAtk[int(s)]

# ---------------------------------------------------------------------------
#  Square-attacked-by helper. Returns true iff `c` attacks `s` in pos.
# ---------------------------------------------------------------------------

proc isAttackedBy*(pos: Position, s: Square, c: Color): bool =
  ## True if side `c` attacks square `s`. Used for legality checks and
  ## castling-through-check detection.
  let occ = pos.occAll
  # pawns: a white pawn on x attacks x+7 / x+9, a black pawn on x attacks x-7/x-9
  let pawns = pos.pieces[c][pPawn]
  if c == cWhite:
    if (ne(pawns) and bit(s)) != 0: return true
    if (nw(pawns) and bit(s)) != 0: return true
  else:
    if (se(pawns) and bit(s)) != 0: return true
    if (sw(pawns) and bit(s)) != 0: return true
  if (knightAttacks(s) and pos.pieces[c][pKnight]) != 0: return true
  if (kingAttacks(s)   and pos.pieces[c][pKing])   != 0: return true
  let bq = pos.pieces[c][pBishop] or pos.pieces[c][pQueen]
  if (bishopAttacks(s, occ) and bq) != 0: return true
  let rq = pos.pieces[c][pRook] or pos.pieces[c][pQueen]
  if (rookAttacks(s, occ) and rq) != 0: return true
  return false

proc inCheck*(pos: Position, c: Color): bool =
  isAttackedBy(pos, pos.kingSquare(c), opp(c))

# ---------------------------------------------------------------------------
#  Pseudo-legal generation
# ---------------------------------------------------------------------------

proc addPawnMoves(pos: Position, moves: var seq[Move]) =
  let us = pos.stm
  let them = opp(us)
  let pawns = pos.pieces[us][pPawn]
  let empty = pos.empty
  let theirOcc = pos.occ[them]

  if us == cWhite:
    # single push, then double push from rank 2 through empty rank 3
    var single = north(pawns) and empty
    var dbl    = north(north(pawns and Rank2) and empty) and empty
    dbl = dbl and Rank4
    var promo  = single and Rank8
    single = single and not Rank8
    for to in squares(single):
      moves.add mkMove(Square(int(to) - 8), to)
    for to in squares(dbl):
      moves.add mkMove(Square(int(to) - 16), to)
    for to in squares(promo):
      let f = Square(int(to) - 8)
      for pp in [pKnight, pBishop, pRook, pQueen]:
        moves.add mkMove(f, to, pp)

    var capE = ne(pawns) and theirOcc
    var capW = nw(pawns) and theirOcc
    var capEPromo = capE and Rank8
    var capWPromo = capW and Rank8
    capE = capE and not Rank8
    capW = capW and not Rank8
    for to in squares(capE):
      moves.add mkMove(Square(int(to) - 9), to)
    for to in squares(capW):
      moves.add mkMove(Square(int(to) - 7), to)
    for to in squares(capEPromo):
      let f = Square(int(to) - 9)
      for pp in [pKnight, pBishop, pRook, pQueen]:
        moves.add mkMove(f, to, pp)
    for to in squares(capWPromo):
      let f = Square(int(to) - 7)
      for pp in [pKnight, pBishop, pRook, pQueen]:
        moves.add mkMove(f, to, pp)

    if pos.epSquare >= 0:
      let epBB = bit(Square(pos.epSquare))
      if (ne(pawns) and epBB) != 0:
        moves.add mkMove(Square(pos.epSquare - 9), Square(pos.epSquare), pNone, true)
      if (nw(pawns) and epBB) != 0:
        moves.add mkMove(Square(pos.epSquare - 7), Square(pos.epSquare), pNone, true)
  else:
    var single = south(pawns) and empty
    var dbl    = south(south(pawns and Rank7) and empty) and empty
    dbl = dbl and Rank5
    var promo  = single and Rank1
    single = single and not Rank1
    for to in squares(single):
      moves.add mkMove(Square(int(to) + 8), to)
    for to in squares(dbl):
      moves.add mkMove(Square(int(to) + 16), to)
    for to in squares(promo):
      let f = Square(int(to) + 8)
      for pp in [pKnight, pBishop, pRook, pQueen]:
        moves.add mkMove(f, to, pp)

    var capE = se(pawns) and theirOcc
    var capW = sw(pawns) and theirOcc
    var capEPromo = capE and Rank1
    var capWPromo = capW and Rank1
    capE = capE and not Rank1
    capW = capW and not Rank1
    for to in squares(capE):
      moves.add mkMove(Square(int(to) + 7), to)
    for to in squares(capW):
      moves.add mkMove(Square(int(to) + 9), to)
    for to in squares(capEPromo):
      let f = Square(int(to) + 7)
      for pp in [pKnight, pBishop, pRook, pQueen]:
        moves.add mkMove(f, to, pp)
    for to in squares(capWPromo):
      let f = Square(int(to) + 9)
      for pp in [pKnight, pBishop, pRook, pQueen]:
        moves.add mkMove(f, to, pp)

    if pos.epSquare >= 0:
      let epBB = bit(Square(pos.epSquare))
      if (se(pawns) and epBB) != 0:
        moves.add mkMove(Square(pos.epSquare + 7), Square(pos.epSquare), pNone, true)
      if (sw(pawns) and epBB) != 0:
        moves.add mkMove(Square(pos.epSquare + 9), Square(pos.epSquare), pNone, true)

proc addPieceMoves(pos: Position, moves: var seq[Move]) =
  let us = pos.stm
  let ownOcc = pos.occ[us]
  let occ    = pos.occAll
  for s in squares(pos.pieces[us][pKnight]):
    var atk = knightAttacks(s) and not ownOcc
    for to in squares(atk):
      moves.add mkMove(s, to)
  for s in squares(pos.pieces[us][pBishop]):
    var atk = bishopAttacks(s, occ) and not ownOcc
    for to in squares(atk):
      moves.add mkMove(s, to)
  for s in squares(pos.pieces[us][pRook]):
    var atk = rookAttacks(s, occ) and not ownOcc
    for to in squares(atk):
      moves.add mkMove(s, to)
  for s in squares(pos.pieces[us][pQueen]):
    var atk = queenAttacks(s, occ) and not ownOcc
    for to in squares(atk):
      moves.add mkMove(s, to)
  let ks = pos.kingSquare(us)
  var katk = kingAttacks(ks) and not ownOcc
  for to in squares(katk):
    moves.add mkMove(ks, to)

proc addCastles(pos: Position, moves: var seq[Move]) =
  ## Castling is permitted when:
  ##   - the king and the relevant rook have not moved (encoded in pos.castle)
  ##   - the squares between king and rook are empty
  ##   - the king is not currently in check
  ##   - the king does not pass through an attacked square
  let us = pos.stm
  let them = opp(us)
  let occ = pos.occAll
  if inCheck(pos, us): return
  if us == cWhite:
    if crWK in pos.castle:
      # squares f1, g1 must be empty; e1 (king) and f1 must not be attacked
      if (occ and ((1'u64 shl 5) or (1'u64 shl 6))) == 0:
        if not isAttackedBy(pos, Square(5), them):
          moves.add mkMove(Square(4), Square(6), pNone, true)
    if crWQ in pos.castle:
      # squares b1, c1, d1 must be empty; d1 must not be attacked
      if (occ and ((1'u64 shl 1) or (1'u64 shl 2) or (1'u64 shl 3))) == 0:
        if not isAttackedBy(pos, Square(3), them):
          moves.add mkMove(Square(4), Square(2), pNone, true)
  else:
    if crBK in pos.castle:
      if (occ and ((1'u64 shl 61) or (1'u64 shl 62))) == 0:
        if not isAttackedBy(pos, Square(61), them):
          moves.add mkMove(Square(60), Square(62), pNone, true)
    if crBQ in pos.castle:
      if (occ and ((1'u64 shl 57) or (1'u64 shl 58) or (1'u64 shl 59))) == 0:
        if not isAttackedBy(pos, Square(59), them):
          moves.add mkMove(Square(60), Square(58), pNone, true)

proc generatePseudoLegal*(pos: Position): seq[Move] =
  result = newSeqOfCap[Move](48)
  addPawnMoves(pos, result)
  addPieceMoves(pos, result)
  addCastles(pos, result)

# ---------------------------------------------------------------------------
#  make / unmake
# ---------------------------------------------------------------------------

proc movePiece(pos: var Position, c: Color, pc: Piece, frm, to: Square) {.inline.} =
  let m = bit(frm) or bit(to)
  pos.pieces[c][pc] = pos.pieces[c][pc] xor m

proc updateCastleRights(pos: var Position, frm, to: Square) {.inline.} =
  ## Strip castling rights when the king or a corner rook leaves its
  ## starting square, or when a corner rook square is captured on.
  if frm == Square(4):  pos.castle.excl crWK; pos.castle.excl crWQ
  if frm == Square(60): pos.castle.excl crBK; pos.castle.excl crBQ
  if frm == Square(0)  or to == Square(0):  pos.castle.excl crWQ
  if frm == Square(7)  or to == Square(7):  pos.castle.excl crWK
  if frm == Square(56) or to == Square(56): pos.castle.excl crBQ
  if frm == Square(63) or to == Square(63): pos.castle.excl crBK

proc make*(pos: var Position, mv: Move): bool {.discardable.} =
  ## Apply a pseudo-legal move. Returns true iff the move was legal
  ## (i.e. did not leave our king in check). The caller may pass any
  ## pseudo-legal move; an illegal one is fully unmade before returning
  ## false, leaving the position unchanged.
  let us = pos.stm
  let them = opp(us)
  let f = mv.frm
  let t = mv.to

  var u = Undo(move: mv, captured: pNone, castle: pos.castle,
               epSquare: pos.epSquare, halfmove: pos.halfmove,
               zobrist: pos.key)

  # Identify mover.
  var mover = pNone
  for pc in pPawn .. pKing:
    if (pos.pieces[us][pc] and bit(f)) != 0:
      mover = pc; break

  # Captured piece (if any) on the target square.
  for pc in pPawn .. pKing:
    if (pos.pieces[them][pc] and bit(t)) != 0:
      u.captured = pc; break

  # En-passant capture: remove the pawn behind the target square.
  if mover == pPawn and mv.special and t == Square(pos.epSquare) and pos.epSquare >= 0:
    let capSq = if us == cWhite: Square(int(t) - 8) else: Square(int(t) + 8)
    pos.pieces[them][pPawn] = pos.pieces[them][pPawn] and not bit(capSq)
    u.captured = pPawn

  # Remove captured piece from its bitboard.
  if u.captured != pNone and not (mover == pPawn and mv.special):
    pos.pieces[them][u.captured] = pos.pieces[them][u.captured] and not bit(t)

  # Move the piece itself.
  movePiece(pos, us, mover, f, t)

  # Promotion: replace pawn on target with promoted piece.
  if mv.promo != pNone:
    pos.pieces[us][pPawn]    = pos.pieces[us][pPawn]    and not bit(t)
    pos.pieces[us][mv.promo] = pos.pieces[us][mv.promo] or bit(t)

  # Castling: move the rook as well.
  if mover == pKing and mv.special and abs(int(t) - int(f)) == 2:
    case int(t)
    of 6:  movePiece(pos, us, pRook, Square(7),  Square(5))
    of 2:  movePiece(pos, us, pRook, Square(0),  Square(3))
    of 62: movePiece(pos, us, pRook, Square(63), Square(61))
    of 58: movePiece(pos, us, pRook, Square(56), Square(59))
    else: discard

  # Set new en-passant target (only on a pawn double push).
  pos.epSquare = -1
  if mover == pPawn and abs(int(t) - int(f)) == 16:
    pos.epSquare = int8((int(f) + int(t)) div 2)

  # Halfmove clock.
  if mover == pPawn or u.captured != pNone:
    pos.halfmove = 0
  else:
    inc pos.halfmove

  updateCastleRights(pos, f, t)

  # Switch side.
  pos.stm = them
  if us == cBlack: inc pos.fullmove

  rebuildOcc(pos)

  pos.history.add u

  # Legality: we just moved as `us`, so check `us`'s king is not attacked.
  if isAttackedBy(pos, pos.kingSquare(us), them):
    pos.unmake()
    return false
  return true

proc unmake*(pos: var Position) =
  ## Revert the last move applied by `make`.
  doAssert pos.history.len > 0
  let u = pos.history.pop()
  let mv = u.move
  let us = opp(pos.stm)   # the side that originally moved
  let them = pos.stm
  let f = mv.frm
  let t = mv.to

  # Identify what's currently on `t` for `us` (post-move piece, may be a
  # promoted piece).
  var mover = pNone
  for pc in pPawn .. pKing:
    if (pos.pieces[us][pc] and bit(t)) != 0:
      mover = pc; break

  # Undo promotion: replace promoted piece with a pawn before moving back.
  if mv.promo != pNone:
    pos.pieces[us][mv.promo] = pos.pieces[us][mv.promo] and not bit(t)
    pos.pieces[us][pPawn]    = pos.pieces[us][pPawn]    or bit(t)
    mover = pPawn

  # Move the piece back.
  movePiece(pos, us, mover, t, f)

  # Restore captured piece (if any). En-passant captures land on a
  # different square than `t`.
  if u.captured != pNone:
    if mover == pPawn and mv.special:
      let capSq = if us == cWhite: Square(int(t) - 8) else: Square(int(t) + 8)
      pos.pieces[them][pPawn] = pos.pieces[them][pPawn] or bit(capSq)
    else:
      pos.pieces[them][u.captured] = pos.pieces[them][u.captured] or bit(t)

  # Undo rook move on castling.
  if mover == pKing and mv.special and abs(int(t) - int(f)) == 2:
    case int(t)
    of 6:  movePiece(pos, us, pRook, Square(5),  Square(7))
    of 2:  movePiece(pos, us, pRook, Square(3),  Square(0))
    of 62: movePiece(pos, us, pRook, Square(61), Square(63))
    of 58: movePiece(pos, us, pRook, Square(59), Square(56))
    else: discard

  pos.castle   = u.castle
  pos.epSquare = u.epSquare
  pos.halfmove = u.halfmove
  pos.key      = u.zobrist
  pos.stm      = us
  if us == cBlack: dec pos.fullmove
  rebuildOcc(pos)

proc generateLegal*(pos: var Position): seq[Move] =
  result = @[]
  for mv in generatePseudoLegal(pos):
    if pos.make(mv):
      result.add mv
      pos.unmake()

proc perft*(pos: var Position, depth: int): uint64 =
  if depth == 0: return 1
  result = 0
  for mv in generatePseudoLegal(pos):
    if pos.make(mv):
      result += perft(pos, depth - 1)
      pos.unmake()
