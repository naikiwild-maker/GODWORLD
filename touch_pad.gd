extends Control
var view
var stick=-1
var look=-1
var axis=Vector2.ZERO
var base=Vector2.ZERO
var zoom=1.0
var jump=Vector2.ZERO
var action=Vector2.ZERO
var back=Rect2()
var quality=Rect2()
var fps=0
var tick=0.0
var face=ThemeDB.fallback_font
var aim_start=Vector2.ZERO
func setup(v):
	view=v
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout)
	layout()
func layout():
	var s=view.g.screen
	zoom=minf(s.x/1200.0,s.y/670.0)
	base=Vector2(178*zoom,s.y-163*zoom)
	jump=s-Vector2(127,142)*zoom
	action=s-Vector2(294,114)*zoom
	back=Rect2(Vector2(s.x-198*zoom,22*zoom),Vector2(171,76)*zoom)
	quality=Rect2(Vector2(s.x-466*zoom,22*zoom),Vector2(252,76)*zoom)
	queue_redraw()
func reset():
	stick=-1;look=-1;axis=Vector2.ZERO;queue_redraw()
func handle(e):
	var p=e.position
	if e is InputEventScreenTouch:
		if not e.pressed:
			if stick==e.index:stick=-1;axis=Vector2.ZERO
			if look==e.index:look=-1
			queue_redraw();return
		if back.has_point(p):
			view.g.leave_body();return
		if quality.has_point(p):
			view.g.cycle_quality();return
		if jump.distance_to(p)<81*zoom:
			if view.rise<=0:view.lift=5.1
			return
		if view.target and action.distance_to(p)<76*zoom:
			var u=view.target
			view.g.leave_body();view.g.show_person(u);return
		if p.x<view.g.screen.x*0.43 and p.y>view.g.screen.y*0.34 and stick==-1:stick=e.index
		elif look==-1:look=e.index;aim_start=p
	if e.index==stick:
		axis=((p-base)/(96*zoom)).limit_length()
		if axis.length()<0.13:axis=Vector2.ZERO
	elif e.index==look and e is InputEventScreenDrag:
		var delta=(p-aim_start)*view.g.sensitivity/zoom
		aim_start=p
		view.yaw-=delta.x*0.0045;view.pitch=clampf(view.pitch-delta.y*0.0045,-1.32,1.32)
	queue_redraw()
func _process(dt):
	tick+=dt
	if tick>0.35:
		tick=0;fps=roundi(Engine.get_frames_per_second());queue_redraw()
func disk(at,r,fill,edge):
	draw_circle(at,r*zoom,Color(fill),true,-1,true)
	draw_arc(at,r*zoom,0,TAU,64,Color(edge),2*zoom,true)
func text_at(at,caption,sz=24,col="fff6df"):
	var px=int(sz*zoom)
	var p=at+Vector2(0,px*0.34)-Vector2(face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2,0)
	draw_string(face,p,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(col))
func pill(box,caption):
	draw_style_box(view.g.hud.style("112333df","82afbc",16),box)
	text_at(box.get_center(),caption,23)
func _draw():
	if not view:return
	var running=axis.length()>0.90
	disk(base,114,"0c1d30a5","a6d2dccc")
	for i in 4:
		var v=Vector2.UP.rotated(i*PI/2)
		draw_line(base+v*87*zoom,base+v*100*zoom,Color("acd6df"),4*zoom,true)
	disk(base+axis*74*zoom,42,"207679ee" if running else "45647bef","91fff6")
	if running:text_at(base-Vector2(0,137)*zoom,"Бег",22)
	disk(jump,71,"112639da","76eee0")
	text_at(jump,"Прыжок",24)
	if view.target:
		disk(action,61,"142b40e3","ffe487")
		text_at(action,"Житель",22,"ffe487")
	if look<0 and view.clock<4.0:text_at(Vector2(size.x*0.67,size.y*0.33),"Проведите для обзора",24)
	pill(back,"На карту")
	pill(quality,view.g.quality_names[view.g.quality]+"   "+str(fps)+" FPS")

