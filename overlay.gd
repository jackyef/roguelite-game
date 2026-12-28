extends Node2D

const C = preload("res://combat.gd")
const WHITE := Color("edf5ff")
const DIM := Color("a3b6d1")
const INK := Color("080f1f")
const INFO := ["Auto-fire at the nearest foe","Pierce every foe in a line","Sweep a wide arc up close"]
const MODE := ["AUTOMATIC","HOLD TO FIRE","HOLD TO SWING"]

func card(i: int) -> Rect2:
	return Rect2(126+350*i,220,328,308)

func caption(text: String, x: float, y: float, size: int, color := WHITE) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x-420,y),text,HORIZONTAL_ALIGNMENT_CENTER,840,size,color)

func _draw() -> void:
	var g: C = get_parent().game
	if not g:
		draw_rect(Rect2(0,0,1280,720),Color("050b19dc"))
		caption("R E L A Y     /     0 1",640,97,18,C.COLORS[0])
		caption("Choose your first boon",640,163,48)
		for i in 3:
			var r := card(i)
			var hover := r.has_point(get_local_mouse_position())
			var x := r.get_center().x
			var color: Color = C.COLORS[i]
			draw_rect(r,INK.lerp(color,0.17 if hover else 0.065))
			draw_rect(r,color if hover else color.darkened(0.6),false,2)
			caption("0%d" % (i+1),x-130,258,16,color)
			var p := Vector2(x,313)
			if i == 0:
				for j in 3:
					var d := Vector2.UP.rotated(j*TAU/3)
					draw_arc(p+d*8,28,j*TAU/3-2.4,j*TAU/3-0.9,32,color,4,true)
					draw_circle(p+d*36,5,color)
				draw_circle(p,7,color)
			elif i == 1:
				for j in range(-1,2):
					var v: Vector2 = Vector2(28,-28)*(1 if j==0 else 0.56)
					var center := p+Vector2.ONE*j*9
					draw_line(center-v,center+v,color,5,true)
			else:
				draw_arc(p,36,-0.5,3.7,48,color,6,true)
				draw_arc(p-Vector2(0,7),30,0,PI,48,color,2,true)
			caption(C.NAMES[i],x,405,33)
			caption(INFO[i],x,444,18,DIM)
			caption("%d DMG   ·   %s" % [get_parent().powers()[i],MODE[i]],x,495,15,color)
		caption("Click a boon or press 1, 2, 3",640,596,20,DIM)
		return
	if get_parent().stage>=0 and get_parent().paused:
		draw_rect(Rect2(0,0,1280,720),INK)
		caption("Chain reaction benchmark",640,170,36)
		for i in get_parent().results.size():
			caption(get_parent().results[i],640,270+i*65,24)
		caption("FX counts peak active 3D effects     ·     R   Restart",640,550,19,DIM)
		return
	if get_parent().lab:
		lab_menu(g)
		return
	if not g.offers.is_empty():
		draft_menu(g)
		return
	if g.hp<=0 or g.won or get_parent().paused:
		report(g)
		return
	hazards(g)
	progression(g)
	feedback(g,C.COLORS[g.weapon])
	draw_rect(Rect2(0,0,1280,66),Color("070e1af5"))
	draw_rect(Rect2(0,650,1280,70),Color("070e1af5"))
	for i in 5:
		draw_rect(Rect2(50+i*33,26,28,12),Color("ff7065") if i<g.hp else Color("303949"))
	caption("LV %d   %d / %d XP" % [g.level,g.xp,g.required],330,40,18,DIM)
	caption("%02d    /    %s" % [g.phase+1,C.E.TITLES[g.phase]],640,41,24,WHITE)
	caption("%d kills" % g.kills,963,41,20,DIM)
	var left := ceili(C.E.DURATION-g.elapsed)
	caption("%02d:%02d" % [left/60,left%60],1170,42,27,C.COLORS[0])
	draw_rect(Rect2(0,61,1280,5),Color("243348"))
	draw_rect(Rect2(0,61,1280.0*g.xp/g.required,5),C.COLORS[0])
	caption(C.NAMES[g.weapon]+("  ↑" if g.boost>0 else ""),107,679,20,C.COLORS[g.weapon])
	caption("SHIFT   "+("Dash" if g.dash_cd<=0 else "%.1fs"%g.dash_cd),107,705,16,C.COLORS[0] if g.dash_cd<=0 else DIM)
	var build := PackedStringArray()
	for id in g.ranks:
		build.append("%s %d"%[id,g.ranks[id]])
	caption(("LAB   " if g.sandbox else "")+"   ·   ".join(build.slice(maxi(0,build.size()-5))),710,677,16,WHITE)
	caption("WASD   Move      "+("Auto-fire" if g.weapon==0 else "Mouse   Aim + fire")+"      B   Lab      P   Stats / pause      R   Reset      M   "+("Unmute" if get_parent().sound.muted else "Mute"),710,705,16,DIM)

func report(g: C) -> void:
	draw_rect(Rect2(0,0,1280,720),Color("070d19fa"))
	var title := "Survived" if g.won else ("Defeated by "+g.killed_by if g.hp<=0 else "Paused")
	caption(("LAB   /   " if g.assisted else "")+title,640,65,38,C.COLORS[0] if g.won else WHITE)
	caption("%s    /    Level %d    /    %02d:%02d    /    %s" % [C.NAMES[g.weapon],g.level,int(g.elapsed)/60,int(g.elapsed)%60,C.E.TITLES[g.phase]],640,104,20,DIM)
	var total := 0
	for amount in g.totals.values():
		total += amount
	var direct: int = g.totals.get(C.NAMES[g.weapon],0)
	var metrics := [["KILLS",g.kills],["DAMAGE",total],["BIGGEST HIT",g.biggest],["CHAIN DEPTH",g.longest],["XP",g.collected],["HITS TAKEN",g.hurt],["DASHES",g.dashes]]
	for i in metrics.size():
		caption(metrics[i][0],130+170*i,154,15,DIM)
		caption(str(metrics[i][1]),130+170*i,192,28)
	caption("Damage by source",330,252,22)
	caption("Base %d   /   Secondary %d" % [direct,total-direct],330,284,16,DIM)
	var sources := g.totals.keys()
	sources.sort_custom(func(a,b): return g.totals[a]>g.totals[b])
	for i in sources.size():
		var id: String = sources[i]
		var y := 319+mini(19, int(258.0 / maxi(1, sources.size()-1)))*i
		var tint: Color = C.BOONS[id][2] if C.BOONS.has(id) else C.COLORS[g.weapon]
		draw_string(ThemeDB.fallback_font,Vector2(64,y),id,HORIZONTAL_ALIGNMENT_LEFT,-1,15,WHITE)
		draw_rect(Rect2(220,y-10,235,9),Color("1d3046"))
		draw_rect(Rect2(220,y-10,235.0*g.totals[id]/g.totals[sources[0]],9),tint)
		caption("%d   ·   %.1f%%" % [g.totals[id],100.0*g.totals[id]/total],530,y,15,DIM)
	caption("Build order",921,252,22)
	var ids: Array = g.history.duplicate()
	if g.assisted:
		ids = g.ranks.keys()
		caption("Lab ranks",921,280,16,DIM)
	for i in mini(40,ids.size()):
		var id: String = ids[i]
		var text := ("%s ×%d"%[id,g.ranks[id]]) if g.assisted else ("%02d  %s"%[i+1,id])
		draw_string(ThemeDB.fallback_font,Vector2(665+145*(i%4),309+24*(i/4)),text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,C.BOONS[id][2])
	for i in C.E.NAMES.size():
		var label: String = C.E.NAMES[i]
		caption("%s  %d"%[label,g.by_kind.get(label,0)],130+170*i,607,16,C.E.COLORS[i])
	caption("R   New run" if g.won or g.hp<=0 else "P   Resume      R   New run",640,677,21)

func marker(p: Vector2, tint: Color) -> void:
	var delta := p-Vector2(640,360)
	var ratio := maxf(absf(delta.x)/612,absf(delta.y)/266)
	if ratio<=1:
		return
	var tip := Vector2(640,360)+delta/ratio
	var d := delta.normalized()*14
	draw_colored_polygon(PackedVector2Array([tip,tip-d+d.orthogonal()*0.55,tip-d-d.orthogonal()*0.55]),tint)

func hazards(g: C) -> void:
	for e in g.enemies:
		if e.kind==C.K.ARTILLERY or e.windup>0 or e.rush>0:
			marker(project(e.pos),C.E.COLORS[e.kind])
		if e.windup>0:
			var a := project(e.pos)
			var b := project(e.pos+e.heading*9.9)
			draw_line(a,b,Color("ff407533"),40,true)
			draw_line(a,b,Color("ff4075"),2,true)
			draw_line(a,a.lerp(b,1-e.windup/C.E.WINDUP),WHITE,4,true)
	for shell in g.shells:
		var f := minf(1,shell.age/C.E.FLIGHT)
		var points := PackedVector2Array()
		marker(project(shell.target),Color("ff8744"))
		for j in 48:
			points.append(project(shell.target+Vector2.from_angle(TAU*j/48)*C.E.FIRE_RADIUS))
		draw_colored_polygon(points,Color(1,0.22,0.04,0.12+0.32*f))
		points.append(points[0])
		draw_polyline(points,Color("ff7733"),3,true)
		if f<1:
			draw_polyline(points.slice(0,2+int(f*47)),Color("ffed99"),5,true)
			var orb := project(shell.origin).lerp(project(shell.target),f)+Vector2.UP*90*sin(f*PI)
			draw_circle(orb,12,Color("ff6822"))
			draw_circle(orb,6,WHITE)
		else:
			for j in 10:
				var p := project(shell.target)+Vector2.from_angle(j*2.4)*sqrt(j)*18
				draw_line(p,p+Vector2.UP*(13+8*sin(g.elapsed*13+j)),Color("ffb044"),6,true)

var strikes: Array[Dictionary] = []
var hits: Array[Dictionary] = []

func project(pos: Vector2) -> Vector2:
	return get_parent().get_node("Camera").unproject_position(get_parent().world(pos))

func sector(origin: Vector2, direction: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array([project(origin)])
	for i in 65:
		var angle := lerpf(-C.HALF_ARC,C.HALF_ARC,i/64.0)
		points.append(project(origin + direction.rotated(angle)*C.REACH*get_parent().game.reach_scale()))
	return points

func strike(origin: Vector2, direction: Vector2, time: float) -> void:
	strikes.append({"time":time,"origin":origin,"dir":direction})

func show_hit(pos: Vector2, dealt: int, time: float) -> void:
	hits.append({"point":pos,"text":str(dealt),"time":time})

func feedback(g: C, tint: Color) -> void:
	while strikes and g.elapsed-strikes[0].time>=0.18:
		strikes.pop_front()
	for slash in strikes:
		var t: float = (g.elapsed-slash.time)/0.18
		var strike_points: PackedVector2Array = sector(slash.origin,slash.dir)
		var fade := 1-t
		draw_colored_polygon(strike_points,Color(tint,fade*0.29))
		var rim := strike_points.slice(1)
		draw_polyline(rim,Color(tint,fade),2+6*fade,true)
		var tip := int(64*(1-pow(1-t,3)))
		draw_polyline(rim.slice(maxi(0,tip-18),mini(65,tip+3)),Color(WHITE,fade),4,true)
	for e in g.enemies:
		var slot := 0
		for id in e.status:
			draw_circle(project(e.pos)+Vector2(-14+slot*8,-39),3.5,C.BOONS[id][2])
			slot += 1
		if e.hp < e.maximum:
			var bar := project(e.pos)-Vector2(17,32)
			draw_rect(Rect2(bar-Vector2.ONE,Vector2(36,7)),INK)
			draw_rect(Rect2(bar,Vector2(34.0*e.hp/e.maximum,5)),Color("ff8059"))
	while hits and g.elapsed-hits[0].time > 0.46:
		hits.pop_front()
	for hit in hits:
		var progress: float = (g.elapsed-hit.time)/0.46
		var at: Vector2 = project(hit.point)+Vector2(14,-34-32*progress)
		var alpha := minf(1,(1-progress)*3)
		draw_string_outline(ThemeDB.fallback_font,at,hit.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19,4,Color(INK,alpha))
		draw_string(ThemeDB.fallback_font,at,hit.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color(WHITE,alpha))
	if g.immune>0.78:
		draw_rect(Rect2(0,0,1280,720),Color(1,0.2,0.15,(g.immune-0.78)*3),false,9)

var pulses: Array[Dictionary] = []

func ripple(pos: Vector2, source: String) -> void:
	pulses.append({"center":pos,"color":C.BOONS[source][2],"time":get_parent().game.elapsed})

func lightning(from: Vector2, to: Vector2) -> void:
	pulses.append({"center":from,"end":to,"time":get_parent().game.elapsed})

# One immutable sprite shared by every XP pickup.
func gem_texture() -> ImageTexture:
	var image := Image.create(22,22,false,Image.FORMAT_RGBA8)
	for y in 22:
		for x in 22:
			var d := Vector2(x-10.5,y-10.5).abs()
			if d.length_squared()<100:
				image.set_pixel(x,y,Color("61ffbf") if d.x/5+d.y/8<1 else Color("41f7c52a"))
	return ImageTexture.create_from_image(image)

@onready var gem := gem_texture()
var pickups := MultiMesh.new()

func progression(g: C) -> void:
	# Clip the projected arc at the playfield, keeping the HUD clear.
	var clip := PackedVector2Array([Vector2(0,66),Vector2(1280,66),Vector2(1280,650),Vector2(0,650)])
	for blade in g.blades:
		var edge := PackedVector2Array()
		for i in 25:
			edge.append(project(blade.point(i/6.0-2)))
		var tint := Color("85faff") if blade.returning else Color("bf8aff")
		for segment in Geometry2D.intersect_polyline_with_polygon(edge,clip):
			if segment.size()<2:
				continue
			draw_polyline(segment,Color(tint,0.28),17,true)
			draw_polyline(segment,tint,7,true)
			draw_polyline(segment,WHITE,2,true)
	if not g.drops.is_empty():
		if not pickups.mesh:
			var quad := QuadMesh.new()
			quad.size = Vector2(22,22)
			pickups.mesh = quad
			pickups.transform_format = MultiMesh.TRANSFORM_2D
		if pickups.instance_count<g.drops.size():
			pickups.instance_count = maxi(64,g.drops.size()*2)
		var zero := project(Vector2.ZERO)
		var projection := Transform2D(project(Vector2.RIGHT)-zero,project(Vector2.DOWN)-zero,zero)
		var visible_count := 0
		for pos in g.drops:
			var point: Vector2 = projection*pos
			if Rect2(-12,54,1304,608).has_point(point):
				pickups.set_instance_transform_2d(visible_count,Transform2D(0,point))
				visible_count += 1
		pickups.visible_instance_count = visible_count
		draw_multimesh(pickups,gem)
	while pulses and g.elapsed-pulses[0].time > 0.25:
		pulses.pop_front()
	# Orthographic projection is affine, so every ring shares these offsets.
	var ring := PackedVector2Array()
	if pulses:
		var origin := project(Vector2.ZERO)
		for i in 41:
			ring.append(project(Vector2.RIGHT.rotated(i*TAU/40)*g.radius())-origin)
	for pulse in pulses:
		var f: float = 1-(g.elapsed-pulse.time)*4
		if pulse.has("end"):
			var a := project(pulse.center)
			var b := project(pulse.end)
			var normal := (b-a).normalized().orthogonal()
			var bolt := PackedVector2Array([a])
			for i in range(1,7):
				bolt.append(a.lerp(b,i/7.0)+normal*sin(i*2.7)*minf(10,a.distance_to(b)*0.12))
			bolt.append(b)
			draw_polyline(bolt,Color(1,0.8,0.2,f*0.5),8,true)
			draw_polyline(bolt,Color(1,1,0.8,f),2.5,true)
		else:
			var points := PackedVector2Array()
			var center := project(pulse.center)
			var factor := 1-0.95*pow(f,4)
			for offset in ring:
				points.append(center+offset*factor)
			draw_polyline(points,Color(pulse.color,f),2+4*f,true)
func draft_menu(g: C) -> void:
	draw_rect(Rect2(0,0,1280,720),Color("050b19ef"))
	caption("LEVEL  %02d     /     %s" % [g.level,C.NAMES[g.weapon].to_upper()],640,97,18,C.COLORS[0])
	caption("Choose a boon",640,163,48)
	for i in 3:
		var id := g.offers[i]
		var data: Array = C.BOONS[id]
		var color: Color = data[2]
		var r := card(i)
		var hover := r.has_point(get_local_mouse_position())
		var x := r.get_center().x
		draw_rect(r,INK.lerp(color,0.17 if hover else 0.065))
		draw_rect(r,color if hover else color.darkened(0.6),false,2)
		caption("0%d" % (i+1),x-130,258,16,color)
		var center := Vector2(x,308)
		var count := C.BOONS.keys().find(id)%7+3
		if id=="Chain Lightning":
			draw_polyline(PackedVector2Array([center+Vector2(15,-32),center+Vector2(-15,3),center+Vector2(12,-3),center+Vector2(-12,32)]),color,5,true)
			count = 0
		elif id=="Crossfire":
			for j in range(-1,2):
				draw_line(center+Vector2(0,27),center+Vector2(j*31,-27),color,4,true)
			count = 0
		elif id=="Moonwake":
			for j in 2:
				draw_arc(center+Vector2(0,j*15),33,PI+0.4,TAU-0.4,32,color,4,true)
			count = 0
		for j in count:
			var d := Vector2.UP.rotated(TAU*j/count)
			draw_line(center+d*13,center+d*34,color,4,true)
		if count > 0:
			draw_circle(center,6,color)
		caption(id,x,392,31)
		caption(description(id,g.rank(id)),x,432,18)
		caption(detail(id,g.rank(id)),x,460,17,DIM)
		caption("RANK  %d" % (g.ranks.get(id,0)+1),x,504,15,color)
	caption("Click a boon or press 1, 2, 3",640,594,20,DIM)

func description(id: String, rank: int) -> String:
	match id:
		"Chain Lightning": return "%d lightning jumps" % (2+2*rank)
		"Crossfire": return ["Alternate left and right","Add both side attacks","Fan out in five directions"][rank]
		"Moonwake": return ["Launch a piercing crescent","Extend the piercing arc","Return for a second pass"][rank]
	return C.BOONS[id][0]

func detail(id: String, rank: int) -> String:
	if id=="Moonwake" and rank>0:
		return "85% power · 11 extra range"
	return C.BOONS[id][1]

func slot_rect(i: int) -> Rect2:
	return Rect2(46+398*(i%3),107+36*floori(i/3.0),388,32)

func lab_input(g: C, event: InputEvent) -> void:
	queue_redraw()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_N:
			g.skip_phase()
		if event.keycode==KEY_G:
			g.sandbox = true
			g.assisted = true
			for i in 20:
				var point := g.player+Vector2.RIGHT.rotated(TAU*i/20)*6
				g.enemies.append(C.Hunter.new(point.clamp(-C.LIMIT,C.LIMIT),g.enemy_hp))
		if event.keycode==KEY_C:
			g.sandbox = true
			g.assisted = true
			g.ranks.clear()
			g.pending.clear()
			g.echoes.clear()
			g.shots.clear()
			g.blades.clear()
			g.history.clear()
			strikes.clear()
			pulses.clear()
			g.boost = 0
			for e in g.enemies:
				e.status.clear()
				e.stacks = 0
				e.thaw = 0
		if event.keycode==KEY_X:
			g.assisted = true
			g.sandbox = not g.sandbox
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for i in C.BOONS.size():
			if slot_rect(i).has_point(event.position):
				g.sandbox = true
				g.assisted = true
				var id: String = C.BOONS.keys()[i]
				g.ranks[id] = mini(3,g.rank(id)+1)
				break

func lab_menu(g: C) -> void:
	draw_rect(Rect2(0,0,1280,720),Color("070e1afa"))
	caption("Boon lab    /    "+C.NAMES[g.weapon]+"    /    "+C.E.TITLES[g.phase]+"    ·    "+str(int(g.elapsed))+"s",640,44,26)
	caption("N   Next phase     ·     G   Spawn 20     ·     C   Clear boons     ·     X   Drafts "+("off" if g.sandbox else "on")+"     ·     B   Resume",640,80,18,DIM)
	var hovered := ""
	for i in C.BOONS.size():
		var r := slot_rect(i)
		var id: String = C.BOONS.keys()[i]
		var tint: Color = C.BOONS[id][2]
		var hover := r.has_point(get_local_mouse_position())
		if hover:
			hovered = id
		draw_rect(r,INK.lerp(tint,0.3 if hover else (0.18 if g.rank(id)>0 else 0.06)))
		draw_string(ThemeDB.fallback_font,r.position+Vector2(12,23),id,HORIZONTAL_ALIGNMENT_LEFT,-1,18,tint)
		for n in 3:
			draw_circle(r.position+Vector2(334+17*n,16),5,tint if n<g.rank(id) else Color("344256"))
	if hovered:
		var rank := mini(g.rank(hovered),2)
		caption(description(hovered,rank)+"    /    "+detail(hovered,rank),640,619,22,C.BOONS[hovered][2])
		if C.BOONS[hovered].size()>3:
			var req: String = C.BOONS[hovered][3]
			caption("Needs "+{"flight":"a ranged weapon or Moonwake","wave":"a shockwave source","Burn":"Burn and Freeze"}.get(req,req),640,650,17,DIM)
	caption("Adding boons or enemies suspends level-ups. Press X to restore drafts.",640,695,16,DIM)
