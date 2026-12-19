extends RefCounted
var fingers={}
var start=Vector2.ZERO
var last=Vector2.ZERO
var when=0
var multi=false
var committed=false
var panning=false
func clear(g):
	fingers.clear()
	g.dragging=false;g.spawning=false
	multi=false;committed=false;panning=false
func emit(g,at,down):
	var ev=InputEventMouseButton.new()
	ev.button_index=1;ev.position=at;ev.pressed=down
	g.game_input(ev)
func update(g):
	if fingers.size()==1 and not committed and not multi and not panning and g.tool==48 and Time.get_ticks_msec()-when>=150:
		committed=true;emit(g,start,true)
func handle(g,e):
	var at=e.position
	if e is InputEventScreenTouch:
		if e.pressed:
			if g.hud.blocked(at) or g.dialog or g.waiting:return false
			fingers[e.index]=at
			if fingers.size()==1:
				start=at;last=at;when=Time.get_ticks_msec()
				panning=false;multi=false;committed=false
			else:
				multi=true;g.dragging=false;g.spawning=false
			return true
		if not fingers.has(e.index):return false
		fingers.erase(e.index)
		if not multi and not panning and not e.canceled and not g.hud.blocked(at):
			if not committed:emit(g,at,true)
			emit(g,at,false)
		if fingers.is_empty():clear(g)
		return true
	if not fingers.has(e.index):return false
	var prev=fingers[e.index]
	fingers[e.index]=at
	if multi:
		if fingers.size()==2:
			var keys=fingers.keys()
			var other=fingers[keys[1] if keys[0]==e.index else keys[0]]
			var focus=(prev+other)/2
			var cell=(focus-g.origin)/g.zoom
			g.zoom=clampf(g.zoom*maxf(25,at.distance_to(other))/maxf(25,prev.distance_to(other)),0.06,80)
			g.center=cell-((at+other)*0.5-g.focus_point)/g.zoom
		return true
	if g.hud.blocked(at):return true
	if not committed and not panning:
		if at.distance_to(start)<14:return true
		if g.tool<0:panning=true
		else:
			committed=true;emit(g,start,true)
	if panning:g.center-=(at-last)/g.zoom
	elif committed:
		var ev=InputEventMouseMotion.new()
		ev.position=at;ev.relative=at-last;ev.button_mask=1
		g.game_input(ev)
	last=at
	return true
