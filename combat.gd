extends RefCounted

enum Weapon { SEEKER, RAILSHOT, CRESCENT }
const NAMES := ["Seeker", "Railshot", "Crescent"]
const COLORS := [Color("52fadd"), Color("ffc76a"), Color("baa2ff")]
const LIMIT := Vector2(27.2,17.2)
const REACH := 3.9
const HALF_ARC := 1.27
signal alert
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
	var kind := 0
	var timer := 0.5
	var heading := Vector2.ZERO
	var windup := 0.0
	var rush := 0.0
	var maximum: int
	var hp: int
	var flash := 0.0
	var status := {}
	var depth := {}
	var next_tick := {}
	var stacks := 0
	var thaw := 0.0
	var walked := 0.0
	var warning := 0.5
	func _init(p: Vector2, health := BASE_HP) -> void:
		maximum = health
		hp = health
		pos = p

const Catalog = preload("res://boons.gd")
const SPREAD := 0.31
var next_side := 1
var blades: Array[Blade] = []

# A translated arc. Both collision and drawing use this same curve.
class Blade:
	var offset := REACH
	var scale := 1.0
	var origin: Vector2
	var dir: Vector2
	var travel := 0.0
	var returning := false
	var hit: Array[Hunter] = []
	var rank: int
	func _init(p: Vector2, d: Vector2, level: int) -> void:
		origin = p
		dir = d
		rank = level
	func point(side: float) -> Vector2:
		return origin + dir*(travel+offset-0.25*side*side) + dir.orthogonal()*side

class Bolt:
	var scale := 1.0
	var source := ""
	var distance := 0.0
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
	luck.seed = run_seed ^ 17
	draft.seed = run_seed ^ 8391

const E = preload("res://encounters.gd")
const K = E.Kind
var phase := 0
var cursor := 0
var won := false
var dash_time := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
var dashes := 0
var hurt := 0
var biggest := 0
var collected := 0
var killed_by := ""
var by_kind := {}
var shells: Array[Dictionary] = []
var offspring: Array[Hunter] = []
var assisted := false

func add_enemy(p: Vector2, kind: int) -> Hunter:
	var unit := Hunter.new(E.slide(p,0.44*E.SIZE[kind]).clamp(-LIMIT,LIMIT),maxi(1,roundi(enemy_hp*E.HEALTH[kind])))
	unit.kind = kind
	enemies.append(unit)
	return unit

func skip_phase() -> void:
	assisted = true
	sandbox = true
	phase = mini(phase+1,7)
	var target := float(E.START[phase]) if elapsed<150 else maxf(elapsed,175)
	var delta := target-elapsed
	elapsed = target
	for e in enemies:
		e.thaw += delta
		for id in e.status:
			e.status[id] += delta
			e.next_tick[id] += delta
	for event in pending:
		event.due += delta
	for echo in echoes:
		echo.due += delta
	cursor = 0
	spawn_in = 0

func spawn() -> void:
	var pattern: Array = E.GROUPS[phase]
	for i in E.COUNT[phase]:
		var kind: int = pattern[cursor%pattern.size()]
		cursor += 1
		var angle := rng.randf()*TAU
		var p := Vector2.ZERO
		for j in 8:
			p = player+Vector2.from_angle(angle+j*PI/4)*rng.randf_range(9,13)
			if absf(p.x)<LIMIT.x and absf(p.y)<LIMIT.y:
				break
		add_enemy(p,kind)
	spawn_in = E.INTERVAL[phase]

func hit_player(cause: String) -> void:
	if immune>0 or hp<=0:
		return
	if rank("Backlash"):
		queue_wave(player,"Backlash",1)
	hp -= 1
	hurt += 1
	immune = 1.0
	if hp==0:
		killed_by = cause

func update_hazards(dt: float) -> void:
	for i in range(shells.size()-1,-1,-1):
		var shell := shells[i]
		shell.age += dt
		if shell.age>=E.FLIGHT+3.0:
			shells.remove_at(i)
		elif shell.age>=E.FLIGHT and player.distance_to(shell.target)<E.FIRE_RADIUS:
			hit_player("Artillery fire")

func pursuit(e: Hunter, pace: float, dt: float) -> Vector2:
	var dir := e.pos.direction_to(player)
	var distance := player.distance_to(e.pos)
	if e.status.has("Freeze"):
		return Vector2.ZERO
	e.timer -= dt
	if e.kind==K.CHARGER:
		if e.rush>0:
			e.rush -= dt
			return e.heading*22
		if e.windup>0:
			e.windup -= dt
			if e.windup<=0:
				e.rush = 0.45
				e.timer = 3.0
			return Vector2.ZERO
		if e.timer<=0 and distance<8.5:
			e.heading = dir
			alert.emit()
			e.windup = E.WINDUP
			return Vector2.ZERO
	if e.kind==K.ARTILLERY:
		if e.timer<=0 and distance<13:
			alert.emit()
			shells.append({"origin":e.pos,"target":player,"age":0.0})
			e.timer = 4.8
		if distance<10:
			return -dir*pace if distance<5 else Vector2.ZERO
	return dir*pace*E.SPEED[e.kind]

func damage(e: Hunter, amount: int, direction: Vector2, source := "", depth := 0) -> void:
	if e.hp <= 0:
		return
	if source not in ["Burn","Bleed","Poison"]:
		on_hit(e,depth)
	if e.status.has("Slow"):
		amount = roundi(amount*(1+0.35*rank("Frostbite")))
	if e.hp-amount<=e.maximum*0.12*rank("Execute"):
		amount = maxi(amount,e.hp)
	var dealt := mini(e.hp,amount)
	biggest = maxi(biggest,dealt)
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
		var label: String = E.NAMES[e.kind]
		by_kind[label] = by_kind.get(label,0)+1
		if e.kind==K.SPLITTER:
			for j in 4:
				var child := Hunter.new(e.pos+Vector2.from_angle(j*PI/2)*0.72,maxi(1,roundi(enemy_hp*E.HEALTH[K.SHARD])))
				child.kind = K.SHARD
				child.warning = 0.18
				offspring.append(child)
		drops.append(e.pos)
		on_kill(e,depth)
	if rank("Thermal Shock") and e.status.has("Burn"):
		e.status.erase("Freeze")
	impact.emit(e.pos,e.hp <= 0,dealt)

func rank(id: String) -> int:
	return ranks.get(id,0)

func reach_scale() -> float:
	return 1.0+0.25*rank("Reach")

func radius() -> float:
	return RADIUS*(1+0.3*rank("Blast Radius"))

var volleys := 0
var echoes: Array[Dictionary] = []
var luck := RandomNumberGenerator.new()
var sandbox := false

func attack() -> void:
	if weapon == Weapon.SEEKER:
		var best := INF
		for e in enemies:
			var dist := player.distance_squared_to(e.pos)
			if e.hp>0 and e.warning <= 0 and dist < best:
				best = dist
				facing = player.direction_to(e.pos)
		if best == INF:
			return
		if facing.is_zero_approx():
			facing = Vector2.UP
	cooldown = [0.16,0.38,0.44][weapon]
	volleys += 1
	# Compose the launch pattern once. Echo replays it without triggering itself.
	var pattern := {0.0: ["",1.0]}
	var fan := rank("Crossfire")
	if fan:
		var lanes := [next_side] if fan == 1 else ([-1,1] if fan == 2 else [-2,-1,1,2])
		next_side *= -1
		for lane in lanes:
			pattern[lane*SPREAD if weapon!=Weapon.CRESCENT else lane*1.12] = ["Crossfire",0.7]
	if rank("Backshot"):
		pattern[PI] = ["Backshot",0.4*rank("Backshot")]
	if rank("Pinwheel"):
		pattern[fmod(volleys*2.39996,TAU)] = ["Pinwheel",0.35*rank("Pinwheel")]
	launch(pattern,facing,false)
	if rank("Echo") and volleys%(5-rank("Echo"))==0:
		echoes.append({"due":elapsed+0.12,"pattern":pattern,"dir":facing})
	if rank("Static Field") and volleys%(7-rank("Static Field"))==0:
		queue_wave(player,"Static Field",1)

func launch(pattern: Dictionary, direction: Vector2, echo: bool) -> void:
	for angle in pattern:
		var dir := direction.rotated(angle)
		var source: String = "Echo" if echo else pattern[angle][0]
		var scale: float = pattern[angle][1]
		fired.emit(player,dir)
		if weapon == Weapon.CRESCENT:
			for e in enemies:
				var delta := e.pos-player
				if e.warning<=0 and in_arc(delta/reach_scale(),dir):
					strike(e,scale,delta.normalized(),source)
		else:
			var bolt := Bolt.new(player,dir)
			bolt.source = source
			bolt.scale = scale
			shots.append(bolt)
		if rank("Moonwake"):
			var blade := Blade.new(player,dir,rank("Moonwake"))
			blade.scale = scale
			blade.offset = REACH*reach_scale() if weapon==Weapon.CRESCENT else 1.0
			blades.append(blade)

func strike(e: Hunter, scale: float, direction: Vector2, source: String) -> void:
	if e.hp<=0:
		return
	var dist := player.distance_to(e.pos)
	scale *= 1+0.25*rank("Power")+0.65*rank("Heavy Metal")
	scale *= 1+0.30*rank("Momentum")*minf(1,velocity.length()/9)
	if dist<=3:
		scale *= 1+0.35*rank("Point Blank")
	if dist>5:
		scale *= 1+0.45*rank("Sniper")
	if rank("Critical") and luck.randf()<0.15*rank("Critical"):
		scale *= 2
	var amount := maxi(1,roundi(power*scale))
	damage(e,amount,direction,source,0 if source.is_empty() else 1)
	if rank("Chain Lightning"):
		chain(e,rank("Chain Lightning"),amount)

func inflict(e: Hunter, id: String, depth: int) -> void:
	if id=="Freeze":
		if elapsed < e.thaw:
			return
		e.thaw = elapsed+3
	if id=="Poison":
		e.stacks = mini(5,e.stacks+1)
	if not e.status.has(id):
		e.next_tick[id] = elapsed+0.5
	e.status[id] = elapsed+float({"Freeze":0.5*rank(id),"Burn":2,"Slow":3,"Bleed":3,"Poison":4}[id])
	e.depth[id] = depth

func on_hit(e: Hunter, depth: int) -> void:
	for id in Catalog.ELEMENTS:
		if rank(id):
			inflict(e,id,depth+1)
	if rank("Thermal Shock") and e.status.has("Freeze") and e.status.has("Burn"):
		# Keep freeze through lethal resolution so Shatter can also trigger.
		queue_wave(e.pos,"Thermal Shock",depth+1)

func on_kill(e: Hunter, depth: int) -> void:
	if rank("Siphon") and kills%(32-8*rank("Siphon"))==0:
		hp = mini(5,hp+1)
	for id in ["Aftershock","Shatter","Rupture"]:
		if rank(id) and (id=="Aftershock" or e.status.has("Freeze" if id=="Shatter" else "Bleed")):
			queue_wave(e.pos,id,depth+1)
	for id in ["Wildfire","Contagion"]:
		var effect := "Burn" if id=="Wildfire" else "Poison"
		if rank(id) and e.status.has(effect):
			for other in enemies:
				if other.hp>0 and other.warning<=0 and other.pos.distance_to(e.pos)<=2*rank(id):
					inflict(other,effect,depth+1)

func tick_status(e: Hunter) -> void:
	for id in e.status.keys():
		if e.status[id]+0.000001 < elapsed:
			e.status.erase(id)
			if id=="Poison":
				e.stacks = 0
			continue
		if id in ["Burn","Poison"] and elapsed+0.000001>=e.next_tick[id]:
			e.next_tick[id] += 0.5
			damage(e,rank(id)*(10 if id=="Burn" else 5*e.stacks),Vector2.ZERO,id,e.depth[id])

func chain(first: Hunter, jumps: int, base: int) -> void:
	var visited := [first]
	var current := first
	for hop in range(1,jumps*2+1):
		var target: Hunter
		var best := 25.0
		for e in enemies:
			if e.hp <= 0 or e.warning > 0 or e in visited:
				continue
			var distance := current.pos.distance_squared_to(e.pos)
			if distance <= best:
				best = distance
				target = e
		if not target:
			break
		zap.emit(current.pos,target.pos)
		damage(target,maxi(1,roundi(base*pow(0.75,hop))),Vector2.ZERO,"Chain Lightning",hop)
		visited.append(target)
		current = target

func advance_blades(dt: float) -> void:
	for i in range(blades.size()-1,-1,-1):
		var blade := blades[i]
		var limit := (7.0 if blade.rank == 1 else 11.0)*reach_scale()
		var previous := blade.travel
		blade.travel = move_toward(previous,0 if blade.returning else limit,dt*16*(1+0.35*rank("Velocity")))
		for e in enemies:
			if e.hp <= 0 or e.warning > 0 or e in blade.hit:
				continue
			var side := (e.pos-blade.origin).dot(blade.dir.orthogonal())
			if absf(side)>2.0:
				continue
			var gap := (e.pos-blade.point(side)).dot(blade.dir)
			var step := previous-blade.travel
			if gap >= minf(0,step)-0.35 and gap <= maxf(0,step)+0.35:
				blade.hit.append(e)
				strike(e,blade.scale*(0.6 if blade.rank==1 else 0.85),Vector2.ZERO,"Moonwake")
		if blade.travel == limit and blade.rank == 3:
			blade.returning = true
			blade.hit.clear()
		elif blade.travel == limit or blade.travel == 0:
			blades.remove_at(i)

func advance_shots(dt: float) -> void:
	var rail := weapon == Weapon.RAILSHOT
	for i in range(shots.size()-1,-1,-1):
		var b := shots[i]
		var start := b.pos
		var travel := dt*(38 if rail else 25)*(1+0.35*rank("Velocity"))
		b.pos += b.dir*travel
		b.distance += travel
		for e in enemies:
			if e.hp <= 0 or e.warning > 0 or e in b.hit:
				continue
			var closest := Geometry2D.get_closest_point_to_segment(e.pos,start,b.pos)
			if closest.distance_to(e.pos) < (0.68 if rail else 0.54)*E.SIZE[e.kind]:
				strike(e,b.scale,b.dir,b.source)
				b.hit.append(e)
				if not rail:
					break
		if (not rail and not b.hit.is_empty()) or b.distance>=18*reach_scale() or absf(b.pos.x)>LIMIT.x+1 or absf(b.pos.y)>LIMIT.y+1:
			shots.remove_at(i)

# One pass over a snapshot. Contacts introduced by a push resolve next tick.
func separate() -> void:
	var cells := {}
	for e in enemies:
		if e.hp<=0 or e.warning>0:
			continue
		var cell := Vector2i(e.pos.floor())
		for y in range(cell.y-1,cell.y+2):
			for x in range(cell.x-1,cell.x+2):
				var bucket: Array = cells.get(Vector2i(x,y),[])
				for other: Hunter in bucket:
					var gap := e.pos-other.pos
					if gap.length_squared()<0.85:
						var shift := (gap.normalized() if gap != Vector2.ZERO else Vector2.RIGHT)*(0.93-gap.length())*0.5
						e.pos += shift
						other.pos -= shift
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(e)

func step(dt: float, move: Vector2, aim: Vector2, held: bool, speed: float, acceleration: float, dash := false) -> void:
	if not offers.is_empty() or hp <= 0 or won:
		return
	elapsed += dt
	if elapsed >= E.DURATION-0.000001:
		elapsed = E.DURATION
		won = true
		return
	if elapsed>=E.START[phase+1]:
		phase += 1
		cursor = 0
		spawn_in = 0
	dash_cd = maxf(0,dash_cd-dt)
	if dash and dash_cd<=0:
		dash_dir = move.normalized() if move.length_squared()>0 else aim.normalized()
		if dash_dir.is_zero_approx():
			dash_dir = facing
		dash_time = 0.15
		dash_cd = 1.65
		dashes += 1
		immune = maxf(immune,0.25)
	immune = maxf(0,immune-dt)
	velocity = velocity.move_toward(move.limit_length()*speed*(1+0.15*rank("Fleet")), acceleration*dt)
	if dash_time>0:
		player += dash_dir*32*minf(dt,dash_time)
		dash_time = maxf(0,dash_time-dt)
	else:
		player += velocity*dt
	player = E.slide(player,0.55).clamp(-LIMIT,LIMIT)
	update_hazards(dt)
	if hp<=0:
		return
	spawn_in -= dt
	if spawn_in <= 0 and enemies.size() < 110 and (phase==7 or elapsed<E.START[phase+1]-2.5):
		spawn()
	if weapon != Weapon.SEEKER and aim.length_squared()>0.001:
		facing = aim.normalized()
	boost = maxf(0,boost-dt)
	while echoes and echoes[0].due <= elapsed:
		var echo: Dictionary = echoes.pop_front()
		launch(echo.pattern,echo.dir,true)
	cooldown -= dt*(1+0.2*rank("Haste"))*(1-0.12*rank("Heavy Metal"))*(1.0+0.3*int(ranks.get("Overdrive",0)) if boost>0 else 1.0)
	if cooldown <= 0 and (held or weapon == Weapon.SEEKER):
		attack()
	advance_shots(dt)
	advance_blades(dt)
	for target in enemies:
		if target.hp>0 and target.status:
			tick_status(target)
	resolve_waves()
	separate()
	for i in range(enemies.size()-1,-1,-1):
		var e := enemies[i]
		if e.hp <= 0:
			enemies.remove_at(i)
			continue
		e.warning -= dt
		if e.warning > 0:
			continue
		e.flash = maxf(0,e.flash-dt)
		var before := e.pos
		var pace := minf(3.9,2.35+elapsed*0.01)
		if e.status.has("Slow"):
			pace *= 1-0.25*rank("Slow")
		if e.status.has("Freeze"):
			pace = 0
		var walk := pursuit(e,pace,dt)
		e.pos += (walk+e.push*(0.2 if e.kind==K.BRUTE else 1.0))*dt
		e.pos = E.slide(e.pos,0.4*E.SIZE[e.kind],e.rush<=0 and e.windup<=0 and pace>0)
		e.pos = e.pos.clamp(-LIMIT,LIMIT)
		e.push = e.push.move_toward(Vector2.ZERO,dt*26)
		if e.status.has("Bleed"):
			e.walked += before.distance_to(e.pos)
			if e.walked>=1:
				e.walked -= 1
				damage(e,14*rank("Bleed"),Vector2.ZERO,"Bleed",e.depth["Bleed"])
				if e.hp<=0:
					enemies.remove_at(i)
					continue
		if immune<=0 and e.pos.distance_to(player)<0.48+0.4*E.SIZE[e.kind]:
			hit_player(E.NAMES[e.kind])
			e.push = player.direction_to(e.pos)*12
			if hp==0:
				return
	enemies.append_array(offspring)
	offspring.clear()
	if hp > 0:
		collect(dt)

const BOONS = Catalog.DATA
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
	var pool: Array[String] = []
	for id in BOONS:
		if Catalog.available(id,ranks,weapon==Weapon.CRESCENT):
			pool.append(id)
	if pool.size()<3:
		return
	if level==2:
		var shapes := pool.filter(func(id): return id in Catalog.SHAPES)
		if shapes.size()>0:
			var pick: String = shapes[draft.randi_range(0,shapes.size()-1)]
			offers.append(pick)
			pool.erase(pick)
	while offers.size()<3:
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
		collected += 1
		if not sandbox:
			xp += 1
		pickup.emit()
		if ranks.has("Overdrive"):
			boost = 3.0
		if ranks.has("Discharge"):
			queue_wave(player,"Discharge",1)
		if xp >= required and not sandbox:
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
		var amount: int = Catalog.WAVES[source]*(1 if source=="Static Field" else rank(source))
		if event.has("repeat"):
			amount = roundi(amount*0.3*rank("Resonance"))
			source = "Resonance"
		elif rank("Resonance"):
			pending.append({"pos":center,"source":source,"depth":depth+1,"due":elapsed+0.1,"repeat":true})
		wave.emit(center,source)
		var nearest: Hunter
		var reach := radius()
		var best := 6.0
		for e in enemies:
			if e.hp <= 0 or e.warning > 0:
				continue
			var dist := center.distance_to(e.pos)
			if dist <= reach:
				damage(e,amount,center.direction_to(e.pos),source,depth)
			if e.hp <= 0:
				continue
			if ranks.has("Gravity Well") and dist <= reach+ranks["Gravity Well"]:
				e.push = e.pos.direction_to(center)*minf(11,sqrt(52*dist))
			if dist < best:
				best = dist
				nearest = e
		if nearest and ranks.has("Conductor"):
			zap.emit(center,nearest.pos)
			damage(nearest,45*ranks["Conductor"],Vector2.ZERO,"Conductor",depth+1)
