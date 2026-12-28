extends RefCounted

enum Weapon { SEEKER, RAILSHOT, CRESCENT }
const NAMES := ["Seeker", "Railshot", "Crescent"]
const COLORS := [Color("52fadd"), Color("ffc76a"), Color("baa2ff")]
const LIMIT := Vector2(13.2,8.2)
const REACH := 3.9
const HALF_ARC := 1.27
signal fired(origin: Vector2, direction: Vector2)
signal impact(point: Vector2, lethal: bool, dealt: int)

const BASE_HP := 100
const DAMAGE := [50,60,100]
var enemy_hp := BASE_HP
var power: int

static func in_arc(offset: Vector2, direction: Vector2) -> bool:
	return offset.length_squared() <= REACH*REACH + 0.00001 and (offset.is_zero_approx() or offset.normalized().dot(direction) >= cos(HALF_ARC)-0.000001)


class Hunter:
	var pos: Vector2
	var push := Vector2.ZERO
	var hp: int
	var flash := 0.0
	var warning := 0.5
	func _init(p: Vector2, health := BASE_HP) -> void:
		hp = health
		pos = p

class Bolt:
	var pos: Vector2
	var dir: Vector2
	var hit: Array[Hunter] = []
	func _init(p: Vector2, d: Vector2) -> void:
		pos = p
		dir = d

var enemies: Array[Hunter] = []
var shots: Array[Bolt] = []
var player := Vector2.ZERO
var velocity := Vector2.ZERO
var facing := Vector2.UP
var weapon: Weapon
var hp := 5
var immune := 0.0
var kills := 0
var elapsed := 0.0
var cooldown := 0.0
var spawn_in := 0.0
var rng := RandomNumberGenerator.new()

func _init(choice: Weapon, run_seed: int) -> void:
	weapon = choice
	power = DAMAGE[choice]
	rng.seed = run_seed
	draft.seed = run_seed ^ 8391

func spawn() -> void:
	for i in 2 + mini(2,int(elapsed/20)):
		var p := Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))
		if rng.randf() < 0.5:
			p.x = 1 if p.x > 0 else -1
		else:
			p.y = 1 if p.y > 0 else -1
		p *= LIMIT
		if p.distance_to(player) < 5:
			p = -p
		enemies.append(Hunter.new(p,enemy_hp))
	spawn_in = maxf(0.63,1.45-elapsed*0.015)

func damage(e: Hunter, amount: int, direction: Vector2, source := "", depth := 0) -> void:
	if e.hp <= 0:
		return
	var dealt := mini(e.hp,amount)
	e.hp -= dealt
	e.flash = 0.14
	if direction != Vector2.ZERO:
		e.push = direction*6
	if source.is_empty():
		source = NAMES[weapon]
	totals[source] = totals.get(source,0)+dealt
	longest = maxi(longest,depth)
	if e.hp <= 0:
		kills += 1
		drops.append(e.pos)
		if ranks.has("Aftershock"):
			queue_wave(e.pos,"Aftershock",depth+1)
	impact.emit(e.pos,e.hp <= 0,dealt)

func attack() -> void:
	if weapon == Weapon.SEEKER:
		var best := INF
		for e in enemies:
			var dist := player.distance_squared_to(e.pos)
			if e.warning <= 0 and dist < best:
				best = dist
				facing = player.direction_to(e.pos)
		if best == INF:
			return
	cooldown = [0.16,0.38,0.44][weapon]
	fired.emit(player,facing)
	if weapon == Weapon.CRESCENT:
		for e in enemies:
			var delta := e.pos-player
			if e.warning <= 0 and in_arc(delta,facing):
				damage(e,power,delta.normalized())
	else:
		shots.append(Bolt.new(player,facing))

func advance_shots(dt: float) -> void:
	var rail := weapon == Weapon.RAILSHOT
	for i in range(shots.size()-1,-1,-1):
		var b := shots[i]
		var start := b.pos
		b.pos += b.dir * dt * (38 if rail else 25)
		for e in enemies:
			if e.hp <= 0 or e.warning > 0 or e in b.hit:
				continue
			var closest := Geometry2D.get_closest_point_to_segment(e.pos,start,b.pos)
			if closest.distance_to(e.pos) < (0.68 if rail else 0.54):
				damage(e,power,b.dir)
				b.hit.append(e)
				if not rail:
					break
		if (not rail and not b.hit.is_empty()) or absf(b.pos.x)>15 or absf(b.pos.y)>10:
			shots.remove_at(i)

func step(dt: float, move: Vector2, aim: Vector2, held: bool, speed: float, acceleration: float) -> void:
	if not offers.is_empty() or hp <= 0:
		return
	elapsed += dt
	immune = maxf(0,immune-dt)
	velocity = velocity.move_toward(move.limit_length()*speed, acceleration*dt)
	player = (player+velocity*dt).clamp(-LIMIT,LIMIT)
	spawn_in -= dt
	if spawn_in <= 0 and enemies.size() < 78:
		spawn()
	if weapon != Weapon.SEEKER and aim.length_squared()>0.001:
		facing = aim.normalized()
	boost = maxf(0,boost-dt)
	cooldown -= dt*(1.0+0.3*int(ranks.get("Overdrive",0)) if boost>0 else 1.0)
	if cooldown <= 0 and (held or weapon == Weapon.SEEKER):
		attack()
	advance_shots(dt)
	resolve_waves()
	for i in range(enemies.size()-1,-1,-1):
		var e := enemies[i]
		if e.hp <= 0:
			enemies.remove_at(i)
			continue
		e.warning -= dt
		if e.warning > 0:
			continue
		e.flash = maxf(0,e.flash-dt)
		for j in i:
			var other := enemies[j]
			if other.warning > 0 or other.hp <= 0:
				continue
			var gap := e.pos-other.pos
			if gap.length_squared() < 0.85:
				var shift := (gap.normalized() if gap != Vector2.ZERO else Vector2.RIGHT)*(0.93-gap.length())*0.5
				e.pos += shift
				other.pos -= shift
		e.pos += (e.pos.direction_to(player)*minf(5,2.2+elapsed*0.045)+e.push)*dt
		e.pos = e.pos.clamp(-LIMIT,LIMIT)
		e.push = e.push.move_toward(Vector2.ZERO,dt*26)
		if immune <= 0 and e.pos.distance_to(player)<0.88:
			hp -= 1
			immune = 1.0
			e.push = player.direction_to(e.pos)*12

	if hp > 0:
		collect(dt)

const BOONS := {
	"Overdrive": ["XP speeds up your attacks", "+30% rate per rank for 3s", Color("ff80b2")],
	"Aftershock": ["Kills release a shockwave", "65 damage per rank", Color("ff996e")],
	"Discharge": ["XP pickups pulse around you", "35 damage per rank", Color("55f1d0")],
	"Magnet": ["Draw XP from farther away", "+2 range per rank", Color("77baff")],
	"Gravity Well": ["Shockwaves pull foes inward", "+1 pull range per rank", Color("c4a1ff")],
	"Conductor": ["Waves zap the nearest foe", "45 damage per rank", Color("ffdf70")]
}
const RADIUS := 3.4
signal wave(center: Vector2, source: String)
signal zap(center: Vector2, target: Vector2)
signal pickup
signal level_up
var boost := 0.0
var level := 1
var xp := 0
var required := 4
var drops: Array[Vector2] = []
var offers: Array[String] = []
var ranks := {}
var history: Array[String] = []
var draft := RandomNumberGenerator.new()
var pending: Array[Dictionary] = []
var totals := {}
var longest := 0

func roll() -> void:
	var pool := BOONS.keys()
	if not (ranks.has("Aftershock") or ranks.has("Discharge")):
		pool.erase("Gravity Well")
		pool.erase("Conductor")
	for i in 3:
		offers.append(pool.pop_at(draft.randi_range(0,pool.size()-1)))
	level_up.emit()

func take(index: int) -> void:
	if index < 0 or index >= offers.size():
		return
	var boon := offers[index]
	ranks[boon] = ranks.get(boon,0)+1
	history.append(boon)
	offers.clear()

func collect(dt: float) -> void:
	var reach := 2.8+2.0*int(ranks.get("Magnet",0))
	for i in range(drops.size()-1,-1,-1):
		if drops[i].distance_to(player) > reach:
			continue
		drops[i] = drops[i].move_toward(player,dt*19)
		if drops[i].distance_to(player) > 0.55:
			continue
		drops.remove_at(i)
		xp += 1
		pickup.emit()
		if ranks.has("Overdrive"):
			boost = 3.0
		if ranks.has("Discharge"):
			queue_wave(player,"Discharge",1)
		if xp >= required:
			xp -= required
			level += 1
			required += 3
			roll()
			break

func queue_wave(center: Vector2, source: String, depth: int) -> void:
	pending.append({"pos":center,"source":source,"depth":depth,"due":elapsed+0.1})

# New reactions only come from a fresh kill or a consumed pickup.
# Process a bounded batch each tick and retain overflow in chronological order.
func resolve_waves() -> void:
	for i in 12:
		if pending.is_empty() or pending[0].due > elapsed:
			break
		var event: Dictionary = pending.pop_front()
		var center: Vector2 = event.pos
		var source: String = event.source
		var depth: int = event.depth
		var amount: int = (65 if source=="Aftershock" else 35)*ranks[source]
		wave.emit(center,source)
		var nearest: Hunter
		var best := 6.0
		for e in enemies:
			if e.hp <= 0 or e.warning > 0:
				continue
			var dist := center.distance_to(e.pos)
			if dist <= RADIUS:
				damage(e,amount,center.direction_to(e.pos),source,depth)
			if e.hp <= 0:
				continue
			if ranks.has("Gravity Well") and dist <= RADIUS+ranks["Gravity Well"]:
				e.push = e.pos.direction_to(center)*minf(11,sqrt(52*dist))
			if dist < best:
				best = dist
				nearest = e
		if nearest and ranks.has("Conductor"):
			zap.emit(center,nearest.pos)
			damage(nearest,45*ranks["Conductor"],Vector2.ZERO,"Conductor",depth+1)
