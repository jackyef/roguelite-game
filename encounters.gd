extends RefCounted

enum Kind { HUNTER, RUNNER, BRUTE, CHARGER, ARTILLERY, SPLITTER, SHARD }
const NAMES := ["Hunter","Runner","Brute","Charger","Artillery","Splitter","Shard"]
const COLORS := [Color("ff5648"),Color("ffcb42"),Color("b276ff"),Color("ff3983"),Color("ff8136"),Color("8cdb51"),Color("baff79")]
const SIZE := [1.0,0.7,1.65,1.12,1.13,1.22,0.52]
const HEALTH := [1.0,0.45,8.0,1.8,1.6,1.5,0.32]
const SPEED := [1.0,2.5,0.55,0.9,0.74,0.85,1.45]
const DURATION := 180.0
const START := [0,20,40,60,80,100,120,150,180]
const TITLES := ["First contact","Fast pursuit","Heavy guard","Crossfire","Fission","Breaker line","Overrun","Last stand"]
# Each group runs in order so even rare threats reliably enter a wave.
const GROUPS := [
	[0,0], [1,0,0,1,0], [2,0,0,1,0,0,1,0,0],
	[3,0,1,4,0,0,3,1,0,2,0,0],
	[5,0,1,0,5,0,3,1,0,4,0,0],
	[2,3,1,4,0,2,1,0,3,0,5,0],
	[3,1,0,5,4,0,1,2,1,0,0,3,1,0],
	[2,1,3,0,4,1,5,0,3,1,2,0,5,1,0,0]
]
const COUNT := [2,3,3,3,3,4,5,6]
const INTERVAL := [1.35,1.25,1.1,1.0,0.93,0.95,0.84,0.76]
const COVER := [Vector2(-12,-7),Vector2(12,7),Vector2(-12,7),Vector2(12,-7)]
const FIRE_RADIUS := 2.1
const WINDUP := 0.85
const FLIGHT := 1.3

static func slide(p: Vector2, radius: float, steering := false) -> Vector2:
	for center in COVER:
		var d: Vector2 = p-center
		if d.length_squared() < (1+radius)*(1+radius):
			var n := d.normalized() if d.length_squared()>0 else Vector2.RIGHT
			if steering:
				n = n.rotated(0.045)
			return center+n*(1+radius)
	return p
