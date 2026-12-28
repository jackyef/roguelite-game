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
	if not g.offers.is_empty():
		draft_menu(g)
		return
	progression(g)
	var tint: Color = C.COLORS[g.weapon]
	feedback(g,tint)
	for i in 5:
		draw_rect(Rect2(80+i*39,32,34,13),Color("ff7065") if i<g.hp else Color("303949"))
	caption(C.NAMES[g.weapon]+("   ↑" if g.boost>0 else ""),640,37,22,tint)
	caption("%03d kills     /     %ds" % [g.kills,g.elapsed],1090,47,20)
	caption("WASD   Move       "+("Auto-fire" if g.weapon==0 else "Mouse   Aim       Hold click or Space   Attack")+"       P   Pause       R   Reselect       M   "+("Unmute" if get_parent().sound.muted else "Mute"),640,697,17,DIM)
	if g.hp <= 0 or get_parent().paused:
		draw_rect(Rect2(0,0,1280,720),Color("050b19dd"))
		caption("Signal lost" if g.hp<=0 else "Paused",640,318,52)
		caption("%s    /    %d kills    /    %ds" % [C.NAMES[g.weapon],g.kills,g.elapsed],640,375,23,tint)
		var summary := PackedStringArray()
		for source in g.totals:
			summary.append("%s  %d" % [source,g.totals[source]])
		caption("    /    ".join(summary),640,525,18,DIM)
		caption("R   Choose another boon" if g.hp<=0 else "P   Resume",640,445,20)

var strike_time := -1.0
var strike_points := PackedVector2Array()
var hits: Array[Dictionary] = []

func project(pos: Vector2) -> Vector2:
	return get_parent().get_node("Camera").unproject_position(get_parent().world(pos))

func sector(origin: Vector2, direction: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array([project(origin)])
	for i in 65:
		var angle := lerpf(-C.HALF_ARC,C.HALF_ARC,i/64.0)
		points.append(project(origin + direction.rotated(angle)*C.REACH))
	return points

func strike(origin: Vector2, direction: Vector2, time: float) -> void:
	strike_time = time
	strike_points = sector(origin,direction)

func show_hit(pos: Vector2, dealt: int, time: float) -> void:
	hits.append({"point":project(pos),"text":str(dealt),"time":time})

func feedback(g: C, tint: Color) -> void:
	var t := (g.elapsed-strike_time)/0.18
	if t < 1:
		var fade := 1-t
		draw_colored_polygon(strike_points,Color(tint,fade*0.29))
		var rim := strike_points.slice(1)
		draw_polyline(rim,Color(tint,fade),2+6*fade,true)
		var tip := int(64*(1-pow(1-t,3)))
		draw_polyline(rim.slice(maxi(0,tip-18),mini(65,tip+3)),Color(WHITE,fade),4,true)
	for e in g.enemies:
		if e.hp < g.enemy_hp:
			var bar := project(e.pos)-Vector2(17,32)
			draw_rect(Rect2(bar-Vector2.ONE,Vector2(36,7)),INK)
			draw_rect(Rect2(bar,Vector2(34.0*e.hp/g.enemy_hp,5)),Color("ff8059"))
	while hits and g.elapsed-hits[0].time > 0.46:
		hits.pop_front()
	for hit in hits:
		var progress: float = (g.elapsed-hit.time)/0.46
		var at: Vector2 = hit.point+Vector2(14,-34-32*progress)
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

func progression(g: C) -> void:
	for pos in g.drops:
		var p := project(pos)
		draw_circle(p,10,Color("41f7c52a"))
		draw_colored_polygon(PackedVector2Array([p+Vector2.UP*8,p+Vector2.RIGHT*5,p+Vector2.DOWN*8,p+Vector2.LEFT*5]),Color("61ffbf"))
	while pulses and g.elapsed-pulses[0].time > 0.25:
		pulses.pop_front()
	for pulse in pulses:
		var f: float = 1-(g.elapsed-pulse.time)*4
		if pulse.has("end"):
			var a := project(pulse.center)
			var b := project(pulse.end)
			var mid := (a+b)*0.5
			draw_polyline(PackedVector2Array([a,mid+Vector2(5,-7),mid+Vector2(-5,7),b]),Color(1,0.9,0.4,f),4,true)
		else:
			var points := PackedVector2Array()
			for i in 41:
				points.append(project(pulse.center+Vector2.RIGHT.rotated(i*TAU/40)*C.RADIUS*(1-0.95*pow(f,4))))
			draw_polyline(points,Color(pulse.color,f),2+4*f,true)
	draw_rect(Rect2(80,57,1120,6),Color("243348"))
	draw_rect(Rect2(80,57,1120.0*g.xp/g.required,6),C.COLORS[0])
	caption("LV %d    %d / %d XP" % [g.level,g.xp,g.required],395,43,17,C.COLORS[0])
	var build := PackedStringArray()
	for name_ in g.ranks:
		build.append("%s %d" % [name_,g.ranks[name_]])
	caption("   ·   ".join(build),640,666,16,DIM)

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
		var count := C.BOONS.keys().find(id)+3
		for j in count:
			var d := Vector2.UP.rotated(TAU*j/count)
			draw_line(center+d*13,center+d*34,color,4,true)
		draw_circle(center,6,color)
		caption(id,x,392,31)
		caption(data[0],x,432,18)
		caption(data[1],x,460,17,DIM)
		caption("RANK  %d" % (g.ranks.get(id,0)+1),x,504,15,color)
	caption("Click a boon or press 1, 2, 3",640,594,20,DIM)
