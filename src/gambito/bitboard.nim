## Bitboard primitives.
##
## A1 is bit 0, H8 is bit 63. Files run a..h (0..7), ranks run 1..8 (0..7).

import types

const
  FileA*: Bitboard = 0x0101010101010101'u64
  FileH*: Bitboard = 0x8080808080808080'u64
  Rank1*: Bitboard = 0x00000000000000FF'u64
  Rank8*: Bitboard = 0xFF00000000000000'u64
  Rank2*: Bitboard = 0x000000000000FF00'u64
  Rank7*: Bitboard = 0x00FF000000000000'u64
  Rank4*: Bitboard = 0x00000000FF000000'u64
  Rank5*: Bitboard = 0x000000FF00000000'u64

func sq*(file, rank: int): Square {.inline.} =
  Square(rank * 8 + file)

func fileOf*(s: Square): int {.inline.} = int(s) and 7
func rankOf*(s: Square): int {.inline.} = int(s) shr 3

func bit*(s: Square): Bitboard {.inline.} = 1'u64 shl int(s)

func popcount*(b: Bitboard): int {.inline.} =
  var x = b
  result = 0
  while x != 0:
    inc result
    x = x and (x - 1)

## Index of least-significant set bit. Behaviour is undefined when b == 0.
func lsb*(b: Bitboard): Square {.inline.} =
  # de Bruijn sequence for 64-bit LSB lookup
  const debruijn: array[64, int] = [
     0,  1, 48,  2, 57, 49, 28,  3,
    61, 58, 50, 42, 38, 29, 17,  4,
    62, 55, 59, 36, 53, 51, 43, 22,
    45, 39, 33, 30, 24, 18, 12,  5,
    63, 47, 56, 27, 60, 41, 37, 16,
    54, 35, 52, 21, 44, 32, 23, 11,
    46, 26, 40, 15, 34, 20, 31, 10,
    25, 14, 19,  9, 13,  8,  7,  6 ]
  const magic = 0x03f79d71b4cb0a89'u64
  Square(debruijn[((b and (0'u64 - b)) * magic) shr 58])

## Pop and return the least-significant set bit's square. Mutates b.
func popLsb*(b: var Bitboard): Square {.inline.} =
  result = lsb(b)
  b = b and (b - 1)

## Shift a bitboard one square in compass direction.
## "north" advances toward rank 8, "east" toward file h.
func north*(b: Bitboard): Bitboard {.inline.} = b shl 8
func south*(b: Bitboard): Bitboard {.inline.} = b shr 8
func east*(b: Bitboard):  Bitboard {.inline.} = (b and not FileH) shl 1
func west*(b: Bitboard):  Bitboard {.inline.} = (b and not FileA) shr 1

func ne*(b: Bitboard): Bitboard {.inline.} = (b and not FileH) shl 9
func nw*(b: Bitboard): Bitboard {.inline.} = (b and not FileA) shl 7
# Diagonal "south" shifts. Mask the source file before shifting so
# that pieces on the a- or h-file do not wrap to the opposite edge.
func se*(b: Bitboard): Bitboard {.inline.} = (b and not FileA) shr 7
func sw*(b: Bitboard): Bitboard {.inline.} = (b and not FileH) shr 9

iterator squares*(b: Bitboard): Square =
  var x = b
  while x != 0:
    yield popLsb(x)
