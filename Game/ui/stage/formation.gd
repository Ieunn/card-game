extends RefCounted

const DROP := Rect2(222, 133, 1156, 410)
const CALL := Rect2(190, 133, 1220, 486)
const SKILL := Rect2(34, 374, 198, 180)
const BACKS := Rect2(1362, 144, 210, 150)
const DRAW := Rect2(1470, 754, 121, 128)
const ACTION := Rect2(1363, 446, 211, 79)
const BEATS := Vector2(1468, 368)
const RECORD := Vector2(133, 249)


static func stage(i: int, n: int) -> Vector2:
	var offset := i - .5 * (n - 1)
	return Vector2(800 + offset * minf(284, 1110.0 / n), 321 + absi(int(offset)) * 2)


static func stage_width(n: int) -> float:
	return minf(235.0, 1030.0 / n)


static func hand(i: int, n: int) -> Vector2:
	var offset := i - .5 * (n - 1)
	var gap := minf(246, 1344.0 / n)
	var rise := offset * offset * minf(5.5, 108.0 / (n * n))
	return Vector2(800 + offset * gap, 704 + rise)


static func hand_width(n: int) -> float:
	return minf(222, 1344.0 / n - 10)


static func fan(i: int, n: int) -> float:
	return (i - .5 * (n - 1)) * minf(3.34, 12.0 / n)


static func in_hand(p: Vector2, i: int, n: int) -> bool:
	var offset: Vector2 = (p - hand(i, n)).rotated(-deg_to_rad(fan(i, n)))
	var half := hand_width(n) * .5
	return absf(offset.x) <= half and absf(offset.y) <= half * 326.0 / 246.0


static func opening(i: int, n: int) -> Vector2:
	return Vector2(800 + (i - .5 * (n - 1)) * minf(297, 1390.0 / n), 454)


static func offer(i: int, n: int) -> Vector2:
	return Vector2(800 + (i - .5 * (n - 1)) * 319, 448)


static func stack(i: int, n: int) -> Vector2:
	var k := i - .5 * (n - 1)
	return Vector2(1468 + k * minf(18.0, 118.0 / maxf(1, n)), 204 + k * k * 1.24)
