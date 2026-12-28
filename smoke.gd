extends SceneTree
const C = preload("res://combat.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var grid := C.new(C.Weapon.SEEKER,1)
	var left := grid.add_enemy(Vector2(-0.1,-0.1),C.K.HUNTER)
	var right := grid.add_enemy(Vector2(0.1,0.1),C.K.HUNTER)
	var warning := grid.add_enemy(Vector2.ZERO,C.K.HUNTER)
	left.warning = 0
	right.warning = 0
	grid.separate()
	assert(is_equal_approx(left.pos.distance_to(right.pos),0.93))
	assert(warning.pos==Vector2.ZERO)
	assert(left.pos.is_equal_approx(-right.pos))
	survival()
	signatures()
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

func signatures() -> void:
	for i in 3:
		var g := C.new(i,42)
		g.level = 2
		g.roll()
		assert(g.offers[0] in C.Catalog.SHAPES)
		g.offers.clear()
		g.ranks[["Chain Lightning","Crossfire","Moonwake"][i]]=1
		g.facing = Vector2.RIGHT
		for j in 4:
			var e := C.Hunter.new(Vector2(2+j*3,0),500)
			e.warning = 0
			g.enemies.append(e)
		g.attack()
		for n in 45:
			g.advance_shots(1.0/60)
			g.advance_blades(1.0/60)
		match i:
			0:
				assert(g.enemies[0].hp==450 and g.enemies[1].hp==462 and g.enemies[2].hp==472 and g.enemies[3].hp==500)
			1:
				assert(g.enemies[3].hp==440)
				for rank in [1,2,3]:
					g.shots.clear()
					g.ranks["Crossfire"]=rank
					g.attack()
					assert(g.shots.size()==[0,2,3,5][rank])
			2:
				assert(g.enemies[0].hp==400 and g.enemies[1].hp==440)
				g.ranks["Moonwake"]=3
				g.attack()
				for n in 100:
					g.advance_blades(1.0/60)
				assert(g.enemies[1].hp==270 and g.blades.is_empty())
		var mix := C.new(i,42)
		mix.ranks={"Chain Lightning":2,"Moonwake":1,"Crossfire":2}
		mix.facing=Vector2.RIGHT
		for j in 4:
			var victim := C.Hunter.new(Vector2(j+1,0),1000)
			victim.warning=0
			mix.enemies.append(victim)
		mix.attack()
		assert(mix.blades.size()==3)
		mix.advance_shots(0.05)
		assert(mix.totals.has("Chain Lightning"))
		for id in C.BOONS:
			mix.ranks[id]=3
		mix.sandbox=true
		mix.spawn_in=100
		for j in 600:
			mix.step(1.0/60,Vector2.ZERO,Vector2.RIGHT,j<10,9,78)
		assert(mix.pending.is_empty() and mix.enemies.is_empty())
		var total := 0
		for amount in mix.totals.values():
			total += amount
		assert(total==4000)
	print("PASS: shared modifiers on all starters, falloff, lane counts, returning blade, max build termination")
	status_effects()

func status_effects() -> void:
	var g := C.new(0,42)
	g.ranks={"Burn":1,"Poison":1,"Slow":1,"Freeze":1,"Bleed":1}
	var e := C.Hunter.new(Vector2.ZERO,500)
	g.damage(e,1,Vector2.ZERO)
	assert(e.status.size()==5)
	g.elapsed=0.51
	g.tick_status(e)
	assert(e.hp==484 and not e.status.has("Freeze"))
	for weapon in 3:
		var draft := C.new(weapon,12)
		draft.level=2
		for n in 40:
			draft.roll()
			assert(draft.offers.size()==3)
			for id in draft.offers:
				assert(C.Catalog.available(id,draft.ranks,weapon==2))
			draft.take(0)
	print("PASS: status ticks, freeze expiry and draft eligibility")

func survival() -> void:
	var g := C.new(C.Weapon.RAILSHOT,42)
	g.spawn_in=100
	g.step(1.0/60,Vector2.RIGHT,Vector2.RIGHT,false,9,78,true)
	g.hit_player("test")
	assert(g.hp==5 and g.dashes==1)
	for i in 18:
		g.step(1.0/60,Vector2.ZERO,Vector2.UP,false,9,78,true)
	g.hit_player("test")
	assert(g.hp==4 and g.dashes==1 and absf(g.player.x-4.8)<0.2)
	var splitter := g.add_enemy(Vector2.ZERO,C.K.SPLITTER)
	g.damage(splitter,200,Vector2.UP)
	g.damage(splitter,200,Vector2.UP)
	assert(g.offspring.size()==4 and g.kills==1)
	var gun := g.add_enemy(Vector2(0,6),C.K.ARTILLERY)
	g.pursuit(gun,2,1)
	assert(g.shells.size()==1)
	g.immune=0
	g.update_hazards(1)
	assert(g.hp==4)
	g.update_hazards(0.4)
	assert(g.hp==3)
	g.update_hazards(3)
	assert(g.shells.is_empty())
	var charger := g.add_enemy(Vector2(1,1),C.K.CHARGER)
	g.pursuit(charger,2,1)
	var heading := charger.heading
	g.player = Vector2(0,-2)
	g.pursuit(charger,2,1)
	assert(g.pursuit(charger,2,0.1).is_equal_approx(heading*22))
	var trial := C.new(C.Weapon.SEEKER,42)
	trial.sandbox=true
	trial.ranks={"Crossfire":3,"Chain Lightning":3,"Moonwake":3,"Haste":3,"Power":3,"Aftershock":2,"Siphon":3}
	for n in 10800:
		trial.step(1.0/60,Vector2.from_angle(n*0.014),Vector2.UP,false,9,78)
	assert(trial.won and trial.elapsed==180 and trial.phase==7 and trial.by_kind.size()==7)
	var count := trial.kills
	trial.step(1,Vector2.RIGHT,Vector2.UP,true,9,78)
	assert(trial.kills==count and trial.elapsed==180)
	print("PASS: dash, split, fire, charge and victory ",trial.by_kind)
