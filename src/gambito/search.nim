## Alpha-beta search with iterative deepening, transposition table and
## a small set of move-ordering heuristics.
##
## The interface is intentionally narrow: the caller passes a `Position`
## and a maximum search depth, and gets back the best move found
## together with its evaluation in centipawns.

import types, position, movegen, eval, zobrist

const
  Inf*       = 1_000_000
  MateScore* = 100_000
  MaxPly*    = 64

type
  TTFlag = enum ttExact, ttLower, ttUpper

  TTEntry = object
    key:    uint64
    depth:  int16
    score:  int32
    flag:   TTFlag
    best:   Move

  TT = object
    entries: seq[TTEntry]
    mask:    uint64

  Searcher* = object
    tt:      TT
    killers: array[MaxPly, array[2, Move]]
    nodes*:  uint64

proc newSearcher*(ttSizeMb: int = 16): Searcher =
  ## ttSizeMb must be a power of two in megabytes for the index mask to
  ## work correctly.
  let bytes = ttSizeMb * 1024 * 1024
  let n = bytes div sizeof(TTEntry)
  result.tt.entries = newSeq[TTEntry](n)
  result.tt.mask = uint64(n - 1)
  result.nodes = 0

proc probe(tt: TT, key: uint64): ptr TTEntry =
  let idx = key and tt.mask
  result = addr tt.entries[idx]

proc store(tt: var TT, key: uint64, depth: int, score: int,
           flag: TTFlag, best: Move) =
  let idx = key and tt.mask
  tt.entries[idx] = TTEntry(key: key, depth: int16(depth),
                            score: int32(score), flag: flag, best: best)

proc orderMoves(s: var Searcher, pos: Position, ply: int,
                ttBest: Move, moves: var seq[Move]) =
  ## Score moves: TT move first, then captures by MVV-LVA, then killers.
  proc scoreOf(m: Move): int =
    if m == ttBest: return 1_000_000
    let (_, victim) = pos.pieceOn(m.to)
    if victim != pNone:
      let (_, attacker) = pos.pieceOn(m.frm)
      return 10_000 + value(victim) * 8 - value(attacker)
    if m == s.killers[ply][0]: return 9_000
    if m == s.killers[ply][1]: return 8_500
    return 0
  # Insertion sort (stable, fast for short lists).
  for i in 1 ..< moves.len:
    let key = moves[i]
    let kScore = scoreOf(key)
    var j = i - 1
    while j >= 0 and scoreOf(moves[j]) < kScore:
      moves[j + 1] = moves[j]
      dec j
    moves[j + 1] = key

proc quiesce(s: var Searcher, pos: var Position,
             alpha, beta: int, ply: int): int =
  inc s.nodes
  let stand = evaluate(pos)
  var a = alpha
  if stand >= beta: return beta
  if stand > a: a = stand

  var moves = generatePseudoLegal(pos)
  for mv in moves:
    let (_, victim) = pos.pieceOn(mv.to)
    if victim == pNone: continue          # captures only
    if not pos.make(mv): continue
    let score = -quiesce(s, pos, -beta, -a, ply + 1)
    pos.unmake()
    if score >= beta: return beta
    if score > a: a = score
  return a

proc negamax(s: var Searcher, pos: var Position,
             depth, alpha, beta, ply: int): int =
  inc s.nodes
  if depth <= 0:
    return quiesce(s, pos, alpha, beta, ply)

  var a = alpha
  let b = beta
  let ent = s.tt.probe(pos.key)
  var ttBest = NoMove
  if ent.key == pos.key:
    ttBest = ent.best
    if int(ent.depth) >= depth:
      case ent.flag
      of ttExact: return int(ent.score)
      of ttLower:
        if int(ent.score) > a: a = int(ent.score)
      of ttUpper:
        if int(ent.score) < b: discard       # upper-bound tightening
      if a >= b: return int(ent.score)

  var moves = generatePseudoLegal(pos)
  s.orderMoves(pos, ply, ttBest, moves)

  var best = -Inf
  var bestMove = NoMove
  var legalCount = 0
  for mv in moves:
    if not pos.make(mv): continue
    inc legalCount
    let score = -negamax(s, pos, depth - 1, -b, -a, ply + 1)
    pos.unmake()
    if score > best:
      best = score
      bestMove = mv
    if score > a: a = score
    if a >= b:
      # killer move update on quiet cutoffs
      let (_, victim) = pos.pieceOn(mv.to)
      if victim == pNone:
        s.killers[ply][1] = s.killers[ply][0]
        s.killers[ply][0] = mv
      break

  if legalCount == 0:
    # No legal moves: mate or stalemate.
    if inCheck(pos, pos.stm):
      return -MateScore + ply
    return 0

  let flag =
    if best <= alpha: ttUpper
    elif best >= beta: ttLower
    else: ttExact
  s.tt.store(pos.key, depth, best, flag, bestMove)
  return best

proc findBestMove*(s: var Searcher, pos: var Position, maxDepth: int): (Move, int) =
  ## Iterative deepening. Returns (best move, score in centipawns).
  var best = NoMove
  var score = 0
  for d in 1 .. maxDepth:
    score = negamax(s, pos, d, -Inf, Inf, 0)
    let ent = s.tt.probe(pos.key)
    if ent.key == pos.key and ent.best != NoMove:
      best = ent.best
  return (best, score)
