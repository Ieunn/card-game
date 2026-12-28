extends RefCounted

# Positions in the 1600 × 900 stage. The duet shares a stand, so its inner
# edges touch and the surrounding musicians are spaced farther apart.
static func stage(i: int, seats: int, pair := -1, lead := false) -> Vector2:
	if pair < 0:
		var space := minf(302,1330.0/seats)
		var diff := i-(seats-1)*.5
		return Vector2(800+diff*space,325+absf(diff)*5)
	var idx := pair if lead else i+int(i>=pair)
	var n := seats+1
	var gap := minf(316.0,1392.0/n)
	var joint := stage_width(n)-6.0
	var x := 800-(gap*(n-2)+joint)*.5+gap*idx
	if idx>pair:
		x -= gap-joint
	return Vector2(x,325+absf(idx-(n-1)*.5)*5)


static func stage_width(count: int) -> float:
	return minf(249,1200.0/count)


static func hand(i: int, n: int, guest := false) -> Vector2:
	var diff := i-(n-1)*.5
	var spot := Vector2(800+diff*minf(236,1100.0/n),707+diff*diff*7.5)
	if guest:
		var half := ceili(n*.5)
		var step := half-1-i if i<half else i-half
		var distance := (239+step*191) if n<5 else (218+step*138)
		spot.x = 800 + (-distance if i<half else distance)
	return spot


static func hand_width(n: int, guest := false) -> float:
	if guest:
		return 181.0 if n<5 else 132.0
	return 221.0 if n<=4 else 205.0


static func fan(i: int,n: int) -> float:
	return (i-(n-1)*.5)*3.95
