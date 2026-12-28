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

func box(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color, lit := false) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	obj.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if not lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	obj.material_override = mat
	parent.add_child(obj)
	obj.position = pos
	return obj

const Sound = preload("res://sfx.gd")
var sound := Sound.new()

func _ready() -> void:
	add_child(sound)
	box(self, Vector3(0,-0.35,0), Vector3(28,0.65,18), Color("16243a"))
	for x in range(-14,15,2):
		box(self, Vector3(x,0,0), Vector3(0.025,0.01,18), Color("28405b"))
	for z in range(-9,10,2):
		box(self, Vector3(0,0,z), Vector3(28,0.01,0.025), Color("28405b"))
	for side in [-1,1]:
		for i in range(-6,7):
			box(self, Vector3(i*2,0.04,side*9), Vector3(1.85,0.08,0.09), Color("427590"))
		for i in range(-4,5):
			box(self, Vector3(side*14,0.04,i*2), Vector3(0.09,0.08,1.85), Color("427590"))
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
	game.fired.connect(fire)
	add_child(effects)
	overlay.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game and game.hp > 0:
		set_pause(true)

func set_pause(value: bool) -> void:
	paused = value
	for tween in get_tree().get_processed_tweens():
		if paused:
			tween.pause()
		else:
			tween.play()
	overlay.queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		sound.toggle()
		overlay.queue_redraw()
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
		elif not picking and game.hp > 0 and event.keycode == KEY_P:
			set_pause(not paused)

func world(p: Vector2) -> Vector3:
	return Vector3(p.x,0.62,p.y)

func powers() -> Array[int]:
	return [seeker_damage,rail_damage,crescent_damage]

func burst(p: Vector2, lethal: bool, dealt: int) -> void:
	sound.play(Sound.Cue.BREAK if lethal else Sound.Cue.HIT)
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

func sync_views() -> void:
	for item in views.keys():
		if (item is Combat.Hunter and item not in game.enemies) or (item is Combat.Bolt and item not in game.shots):
			views[item].queue_free()
			views.erase(item)
	for e in game.enemies:
		if not views.has(e):
			var body := box(self,world(e.pos),Vector3(0.78,0.74,0.78),CORAL,true)
			box(body,Vector3.UP*0.38,Vector3(0.42,0.05,0.42),Color("ffb16c"))
			views[e] = body
		var node: MeshInstance3D = views[e]
		node.position = world(e.pos)
		node.rotation.y = PI/4
		node.scale.y = 0.06 if e.warning>0 else 1.0+sin(game.elapsed*10+e.pos.x)*0.08
		node.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if e.flash>0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		node.material_override.albedo_color = Color.WHITE if e.flash>0 else CORAL
		node.get_child(0).visible = e.flash <= 0
	for b in game.shots:
		if not views.has(b):
			var length := 1.8 if game.weapon == Combat.Weapon.RAILSHOT else 0.65
			views[b] = box(self,world(b.pos),Vector3(0.18,0.18,length),Combat.COLORS[game.weapon])
		views[b].position = world(b.pos)
		views[b].rotation.y = atan2(b.dir.x,b.dir.y)

func _physics_process(dt: float) -> void:
	if not game or paused or game.hp <= 0:
		return
	var move := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	move.x += int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
	move.y += int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
	var mouse := get_viewport().get_mouse_position()
	var point: Vector3 = Plane(Vector3.UP,0.62).intersects_ray($Camera.project_ray_origin(mouse),$Camera.project_ray_normal(mouse))
	var held := Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var before := game.hp
	game.step(dt,move,Vector2(point.x,point.z)-game.player,held,speed,acceleration)
	if not game.offers.is_empty():
		set_pause(true)
	if game.hp < before:
		sound.play(Sound.Cue.HURT)
	pilot.position = world(game.player)+Vector3.UP*sin(game.elapsed*5)*0.06
	pilot.rotation.y = atan2(-game.facing.x,-game.facing.y)
	pilot.visible = game.immune <= 0 or int(game.immune*14)%2 == 0
	sync_views()
	overlay.queue_redraw()
