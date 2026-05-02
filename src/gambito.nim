## Public facade for the gambito chess engine.
##
## The submodules can also be imported directly for finer-grained
## access. This module re-exports the most commonly used names and
## handles one-time initialisation of the attack tables and Zobrist
## keys.

import gambito/types
import gambito/bitboard
import gambito/position
import gambito/zobrist
import gambito/movegen
import gambito/eval
import gambito/fen
import gambito/search

export types, bitboard, position, zobrist, movegen, eval, fen, search

var initialised = false

proc ensureInit*() =
  if not initialised:
    initAttackTables()
    initZobrist()
    initialised = true

proc newPosition*(fen: string = StartFen): Position =
  ensureInit()
  parseFen(fen)

proc findBestMove*(pos: var Position, depth: int = 4): Move =
  ensureInit()
  var s = newSearcher()
  let (mv, _) = s.findBestMove(pos, depth)
  return mv
