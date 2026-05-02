## Perft tests against well-known reference counts.
##
## These are the canonical perft node counts from chessprogramming.org.

import unittest
import ../src/gambito

suite "perft":
  setup:
    ensureInit()

  test "startpos depth 1":
    var p = newPosition()
    check perft(p, 1) == 20'u64

  test "startpos depth 2":
    var p = newPosition()
    check perft(p, 2) == 400'u64

  test "startpos depth 3":
    var p = newPosition()
    check perft(p, 3) == 8902'u64

  test "kiwipete depth 1":
    var p = newPosition(
      "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
    check perft(p, 1) == 48'u64
