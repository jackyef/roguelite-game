extends SceneTree
const C = preload("res://combat.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	progression()
	assert(C.in_arc(Vector2.RIGHT*C.REACH,Vector2.RIGHT))
	assert(not C.in_arc(Vector2.RIGHT*(C.REACH+0.01),Vector2.RIGHT))
	for side in [-1,1]:
		assert(C.in_arc(Vector2.RIGHT.rotated(side*C.HALF_ARC),Vector2.RIGHT))
		assert(not C.in_arc(Vector2.RIGHT.rotated(side*(C.HALF_ARC+0.01)),Vector2.RIGHT))
	for i in 3:
		var g := C.new(i,42)
		g.spawn_in = 100
		for p in [Vector2(2,0),Vector2(6,0),Vector2(-2.5,0),Vector2(1,2)]:
			var e := C.Hunter.new(p)
			e.warning = 0
			g.enemies.append(e)
		g.facing = Vector2.RIGHT
		g.attack()
		for n in 20:
			g.advance_shots(1.0/60)
		assert(g.kills == [0,0,2][i])
		assert(g.enemies[0].hp == [50,40,0][i])
		assert(g.enemies[2].hp == 100)
		if i == C.Weapon.RAILSHOT:
			assert(g.enemies[1].hp == 40)
			g.attack()
			for n in 20:
				g.advance_shots(1.0/60)
			assert(g.kills == 2 and g.enemies[0].hp == 0)
		var arena = preload("res://arena.tscn").instantiate()
		root.add_child(arena)
		arena.choose(i)
		for n in 180:
			await physics_frame
		assert(arena.game.enemies.size()>0)
		arena.queue_free()
		await process_frame
	var corner := C.new(C.Weapon.CRESCENT,42)
	corner.player = C.LIMIT
	for n in 430:
		corner.step(1.0/60,Vector2.ZERO,-C.LIMIT,true,9,78)
	assert(corner.hp == 5 and corner.kills > 0)
	var idle := C.new(C.Weapon.RAILSHOT,42)
	idle.spawn_in = 100
	for n in 900:
		idle.step(1.0/60,Vector2.ZERO,Vector2.UP,false,9,78)
	assert(idle.hp == 5 and idle.shots.is_empty())
	var sim := C.new(C.Weapon.RAILSHOT,42)
	for n in 1800:
		sim.step(1.0/60,Vector2.ZERO,Vector2.UP,false,9,78)
		if sim.hp == 0:
			break
	assert(sim.hp==0 and sim.elapsed>4)
	print("PASS: targeting, piercing, arc, scene integration, contact, idle safety and defeat")
	quit()

func progression() -> void:
	var g := C.new(C.Weapon.RAILSHOT,7)
	g.spawn_in = 100
	for n in 5:
		g.drops.append(Vector2.ZERO)
	g.collect(0.016)
	assert(g.level==2 and g.offers.size()==3 and g.drops.size()==1)
	assert(not g.offers.has("Gravity Well") and not g.offers.has("Conductor"))
	g.step(1,Vector2.RIGHT,Vector2.UP,true,9,78)
	assert(g.elapsed==0 and g.player==Vector2.ZERO)
	g.take(0)
	g.collect(0.016)
	assert(g.xp==1 and g.history.size()==1)
	g.ranks={"Aftershock":1,"Conductor":1}
	for i in 4:
		var foe := C.Hunter.new(Vector2(i*3,0))
		foe.warning=0
		g.enemies.append(foe)
	g.damage(g.enemies[0],200,Vector2.UP)
	for i in 10:
		g.elapsed += 0.11
		g.resolve_waves()
	assert(g.kills==4 and g.drops.size()==4 and g.pending.is_empty())
	assert(g.totals=={"Railshot":100,"Aftershock":195,"Conductor":105})
	assert(g.longest==6)
	print("PASS: draft pause, XP carryover, chained kills, capped damage, termination")
