extends Node3D

@export_range(1,1000) var enemy_hp := Combat.BASE_HP
@export_range(1,1000) var seeker_damage: int = Combat.DAMAGE[0]
@export_range(1,1000) var rail_damage: int = Combat.DAMAGE[1]
@export_range(1,1000) var crescent_damage: int = Combat.DAMAGE[2]
@export var speed := 9.0
@export var acceleration := 78.0

const MINT := Color("50ffe0")
const CORAL := Color("ff5648")
var pilot := Node3D.new()

var shapes := {}
var flat_materials := {}

func box(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color, lit := false) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	if not shapes.has(dimensions):
		var shape := BoxMesh.new()
		shape.size = dimensions
		shapes[dimensions] = shape
	obj.mesh = shapes[dimensions]
	# Lit models mutate their material for status colors and flashes.
	if lit or not flat_materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		if lit:
			obj.material_override = mat
		else:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flat_materials[color] = mat
	if not lit:
		obj.material_override = flat_materials[color]
	parent.add_child(obj)
	obj.position = pos
	return obj

const Sound = preload("res://sfx.gd")
var sound := Sound.new()

func _ready() -> void:
	if OS.has_feature("web"):
		print("Browser navigation to arena ready (ms) ", JavaScriptBridge.get_interface("performance").now())
	add_child(sound)
	box(self, Vector3(0,-0.35,0), Vector3(56,0.65,36), Color("16243a"))
	for x in range(-28,29,2):
		box(self, Vector3(x,0,0), Vector3(0.025,0.01,36), Color("28405b"))
	for z in range(-18,19,2):
		box(self, Vector3(0,0,z), Vector3(56,0.01,0.025), Color("28405b"))
	for side in [-1,1]:
		for i in range(-13,14):
			box(self, Vector3(i*2,0.04,side*18), Vector3(1.85,0.08,0.09), Color("427590"))
		for i in range(-8,9):
			box(self, Vector3(side*28,0.04,i*2), Vector3(0.09,0.08,1.85), Color("427590"))
	for point in Combat.E.COVER:
		var tower := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.radial_segments = 8
		shape.top_radius = 0.9
		shape.bottom_radius = 1.05
		shape.height = 0.8
		tower.mesh = shape
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("456486")
		tower.material_override = mat
		add_child(tower)
		tower.position = Vector3(point.x,0.29,point.y)
		box(tower,Vector3.UP*0.41,Vector3(0.85,0.04,0.85),Color("233c58")).rotation.y = PI/4
	add_child(pilot)
	box(pilot, Vector3.ZERO, Vector3(0.95,0.65,1.1), MINT, true)
	box(pilot, Vector3(0,0.34,-0.12), Vector3(0.65,0.08,0.44), Color("09203a"))
	for side in [-1,1]:
		box(pilot, Vector3(side*0.57,0,0.24), Vector3(0.18,0.25,0.85), MINT)
	add_child(overlay)
	overlay.queue_redraw()
	pilot.position.y = 0.68

const Combat = preload("res://combat.gd")
@export var run_seed := 42
@export var draft_seed := 0
var game: Combat
var overlay := preload("res://overlay.gd").new()
var views := {}
var paused := false
var dash_requested := false
var camera_center := Vector2.ZERO

func follow(dt: float) -> void:
	var shift := game.player-camera_center
	var goal := game.player-shift.clamp(Vector2(-2,-1.4),Vector2(2,1.4))
	camera_center = camera_center.lerp(goal,1-exp(-10*dt)).clamp(Vector2(-14,-9),Vector2(14,9))
	$Camera.position = Vector3(camera_center.x,20,15+camera_center.y)

var lab := false
var effects := Node3D.new()

func choose(index: int) -> void:
	if game:
		game.take(index)
		set_pause(false)
		return
	game = Combat.new(index,run_seed)
	if draft_seed == 0:
		game.draft.randomize()
	else:
		game.draft.seed = draft_seed
	game.enemy_hp = enemy_hp
	game.power = powers()[index]
	game.impact.connect(burst)
	game.pickup.connect(sound.play.bind(Sound.Cue.XP))
	game.level_up.connect(sound.play.bind(Sound.Cue.LEVEL))
	game.wave.connect(overlay.ripple)
	game.zap.connect(overlay.lightning)
	game.alert.connect(sound.play.bind(Sound.Cue.ALERT))
	game.fired.connect(fire)
	add_child(effects)
	overlay.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and stage<0 and game and game.hp > 0:
		set_pause(true)

func set_pause(value: bool) -> void:
	paused = value
	dash_requested = false
	for tween in get_tree().get_processed_tweens():
		if paused:
			tween.pause()
		else:
			tween.play()
	overlay.queue_redraw()

func _input(event: InputEvent) -> void:
	if not game and event is InputEventKey and event.pressed and event.keycode==KEY_T:
		next_load()
		return
	if stage>=0:
		if event is InputEventKey and event.pressed and event.keycode==KEY_R:
			get_tree().reload_current_scene()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		sound.toggle()
		overlay.queue_redraw()
	if game and game.hp>0 and not game.won and game.offers.is_empty():
		if not paused and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SHIFT:
			dash_requested = true
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_B:
			lab = not lab
			set_pause(lab)
			return
		if lab:
			overlay.lab_input(game,event)
			return
	var picking := not game or not game.offers.is_empty()
	if picking:
		if event is InputEventMouseMotion:
			overlay.queue_redraw()
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for i in 3:
				if overlay.card(i).has_point(event.position):
					choose(i)
					return
	if event is InputEventKey and event.pressed and not event.echo:
		if picking and event.keycode >= KEY_1 and event.keycode <= KEY_3:
			choose(event.keycode-KEY_1)
		elif game and event.keycode == KEY_R:
			get_tree().reload_current_scene()
		elif not picking and game.hp > 0 and not game.won and event.keycode == KEY_P:
			set_pause(not paused)

func world(p: Vector2) -> Vector3:
	return Vector3(p.x,0.62,p.y)

func powers() -> Array[int]:
	return [seeker_damage,rail_damage,crescent_damage]

func burst(p: Vector2, lethal: bool, dealt: int) -> void:
	sound.play(Sound.Cue.BREAK if lethal else Sound.Cue.HIT)
	if overlay.hits.size() >= 48:
		return
	overlay.show_hit(p,dealt,game.elapsed)
	if lethal:
		var ghost := box(effects,world(p),Vector3.ONE*0.85,Color.WHITE)
		ghost.rotation.y = PI/4
		var fade := ghost.create_tween()
		fade.tween_interval(0.055)
		fade.tween_property(ghost,"scale",Vector3.ONE*0.01,0.09)
		fade.tween_callback(ghost.queue_free)
	for i in (7 if lethal else 3):
		var shard := box(effects,world(p),Vector3(0.12,0.12,0.34),CORAL if i%2 else Color("ffdf99"))
		shard.rotation.y = i*2.4
		var tween := shard.create_tween().set_parallel()
		tween.tween_property(shard,"position",world(p)+shard.basis.z*(1.3 if lethal else 0.55),0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(shard,"scale",Vector3.ONE*0.01,0.22)
		tween.chain().tween_callback(shard.queue_free)

func fire(p: Vector2, dir: Vector2) -> void:
	sound.play(game.weapon)
	if game.weapon == Combat.Weapon.CRESCENT:
		overlay.strike(p,dir,game.elapsed)
		return
	var flash := box(effects,world(p+dir*0.7),Vector3(0.48,0.1,0.24),Combat.COLORS[game.weapon])
	flash.rotation.y = atan2(dir.x,dir.y)
	var tween := flash.create_tween()
	tween.tween_property(flash,"scale",Vector3.ONE*0.01,0.1)
	tween.tween_callback(flash.queue_free)

# Each batch shares geometry and material. Only transforms and tint vary.
func batch(size: Vector3, lit: bool) -> MultiMesh:
	var node := MultiMeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	if not lit:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = mesh
	node.multimesh = instances
	add_child(node)
	return instances

@onready var bodies := batch(Vector3(0.78,0.74,0.78),true)
@onready var stripes := batch(Vector3(0.42,0.05,0.42),false)
@onready var flashes := batch(Vector3(0.78,0.74,0.78),false)

func sync_views() -> void:
	var alive := {}
	for b in game.shots:
		alive[b] = true
	for e in game.enemies:
		if e.kind!=Combat.K.HUNTER:
			alive[e] = true
	for group: MultiMesh in [bodies,stripes,flashes]:
		if group.instance_count<game.enemies.size():
			group.instance_count = maxi(64,game.enemies.size()*2)
	var count := 0
	var flashing := 0
	var rotation_basis := Basis(Vector3.UP,PI/4)
	for item in views.keys():
		if not alive.has(item):
			views[item].queue_free()
			views.erase(item)
	for e in game.enemies:
		if e.kind==Combat.K.HUNTER:
			var height := 0.06 if e.warning>0 else 1.0+sin(game.elapsed*10+e.pos.x)*0.08
			var pose := Transform3D(rotation_basis.scaled(Vector3(1,height,1)),world(e.pos))
			if e.flash>0:
				flashes.set_instance_transform(flashing,pose)
				flashes.set_instance_color(flashing,Color.WHITE)
				flashing += 1
			else:
				bodies.set_instance_transform(count,pose)
				bodies.set_instance_color(count,CORAL if e.status.is_empty() else Combat.BOONS[e.status.keys().back()][2])
				pose.origin.y += 0.38*height
				stripes.set_instance_transform(count,pose)
				stripes.set_instance_color(count,Color("ffb16c"))
				count += 1
			continue
		if not views.has(e):
			var body := box(self,world(e.pos),Vector3(0.78,0.74,0.78),CORAL,true)
			box(body,Vector3.UP*0.38,Vector3(0.42,0.05,0.42),Color("ffb16c"))
			match e.kind:
				Combat.K.BRUTE:
					for side in [-1,1]:
						box(body,Vector3(side*0.43,0,0),Vector3(0.18,0.85,0.9),Color("7854bc"))
				Combat.K.ARTILLERY:
					box(body,Vector3.UP*0.45,Vector3(0.46,0.5,0.46),Color("502733"))
					box(body,Vector3.UP*0.72,Vector3(0.32,0.04,0.32),Color("ffda54"))
				Combat.K.SPLITTER:
					for j in 4:
						box(body,Vector3.RIGHT.rotated(Vector3.UP,PI*j/2)*0.48,Vector3.ONE*0.29,Color("c8ff79"))
				Combat.K.CHARGER,Combat.K.RUNNER:
					box(body,Vector3(0,0,0.5),Vector3(0.25,0.33,0.54),Color("fff5b4"))
			views[e] = body
		var node: MeshInstance3D = views[e]
		node.position = world(e.pos)
		node.rotation.y = PI/4
		if e.kind in [Combat.K.CHARGER,Combat.K.RUNNER]:
			var heading := e.heading if e.windup>0 or e.rush>0 else e.pos.direction_to(game.player)
			node.rotation.y = atan2(heading.x,heading.y)
		node.scale = Vector3.ONE*Combat.E.SIZE[e.kind]
		node.scale.y *= 0.06 if e.warning>0 else 1.0+sin(game.elapsed*10+e.pos.x)*0.08
		node.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if e.flash>0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		node.material_override.albedo_color = Color.WHITE if e.flash>0 else Combat.E.COLORS[e.kind]
		node.get_child(0).visible = e.flash <= 0
		if e.flash<=0 and not e.status.is_empty():
			node.material_override.albedo_color = Combat.BOONS[e.status.keys().back()][2]
	bodies.visible_instance_count = count
	stripes.visible_instance_count = count
	flashes.visible_instance_count = flashing
	for b in game.shots:
		if not views.has(b):
			var length := 1.8 if game.weapon == Combat.Weapon.RAILSHOT else 0.65
			views[b] = box(self,world(b.pos),Vector3(0.18,0.18,length),Combat.COLORS[game.weapon])
		views[b].position = world(b.pos)
		views[b].rotation.y = atan2(b.dir.x,b.dir.y)

func _physics_process(dt: float) -> void:
	if not game or paused or game.hp <= 0 or game.won:
		return
	if stage>=0:
		replenish()
	var move := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	move.x += int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
	move.y += int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
	var mouse := get_viewport().get_mouse_position()
	var point: Vector3 = Plane(Vector3.UP,0.62).intersects_ray($Camera.project_ray_origin(mouse),$Camera.project_ray_normal(mouse))
	var held := Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var before := game.hp
	var previous_dashes := game.dashes
	game.step(dt,Vector2.ZERO if stage>=0 else move,Vector2(point.x,point.z)-game.player,held,speed,acceleration,dash_requested)
	dash_requested = false
	if previous_dashes != game.dashes:
		sound.play(Sound.Cue.DASH)
	follow(dt)
	if game.dash_time>0:
		var trail := box(effects,world(game.player),Vector3(0.82,0.25,0.82),MINT)
		var tween := trail.create_tween()
		tween.tween_property(trail,"scale",Vector3.ONE*0.01,0.2)
		tween.tween_callback(trail.queue_free)
	if not game.offers.is_empty():
		set_pause(true)
	if game.hp < before:
		sound.play(Sound.Cue.HURT)
	pilot.position = world(game.player)+Vector3.UP*sin(game.elapsed*5)*0.06
	pilot.rotation.y = atan2(-game.facing.x,-game.facing.y)
	pilot.visible = game.dash_time>0 or game.immune <= 0 or int(game.immune*14)%2 == 0
	sync_views()
	overlay.queue_redraw()

# Wall-clock sampling exposes slow frames even when physics catch-up is capped.
const LOADS := [100,250,500]
var stage := -1
var samples: Array[int] = []
var results: Array[String] = []
var last_frame := 0
var started := 0
var peak_fx := 0

func next_load() -> void:
	stage += 1
	if stage == LOADS.size():
		set_pause(true)
		return
	if game:
		overlay.hits.clear()
		overlay.pulses.clear()
		game = null
		remove_child(effects)
		effects.queue_free()
		effects = Node3D.new()
	choose(Combat.Weapon.SEEKER)
	game.sandbox = true
	game.assisted = true
	game.spawn_in = 999
	game.immune = 999
	game.ranks = {"Chain Lightning":3,"Crossfire":2,"Aftershock":1,"Burn":2,"Resonance":1}
	peak_fx = 0
	samples.clear()
	started = Time.get_ticks_usec()
	last_frame = started

func replenish() -> void:
	while game.enemies.size()<LOADS[stage]:
		var i: int = game.enemies.size()+game.kills
		var point := Vector2.RIGHT.rotated(i*2.39996)*(3.0+(i%70)*0.1)
		game.add_enemy(point,Combat.K.HUNTER).warning = 0.5 if game.kills>0 else 0

func _process(_delta: float) -> void:
	if stage<0 or paused:
		return
	var now := Time.get_ticks_usec()
	samples.append(now-last_frame)
	last_frame = now
	peak_fx = maxi(peak_fx,effects.get_child_count())
	if now-started>=4000000:
		samples.sort()
		var row := "%d foes   /   %.1f FPS   /   %.1f ms p95   /   %d FX   /   %d kills" % [
			LOADS[stage],samples.size()*1e6/(now-started),samples[ceili(samples.size()*0.95)-1]/1000.0,peak_fx,game.kills]
		print(row)
		results.append(row)
		next_load()
