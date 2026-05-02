import unittest
import ../src/gambito

suite "fen":
  setup:
    ensureInit()

  test "round-trip start position":
    let p = newPosition()
    check toFen(p) == StartFen

  test "uci of a simple move":
    var p = newPosition()
    let m = mkMove(Square(12), Square(28))   # e2e4
    check uciOf(p, m) == "e2e4"
