extends SceneTree
var g
func _initialize():run.call_deferred()
func touch(i,p,down):
	var e=InputEventScreenTouch.new()
	e.position=p;e.index=i;e.pressed=down
	root.push_input(e,true)
func drag(i,p):
	var e=InputEventScreenDrag.new()
	e.position=p;e.index=i
	root.push_input(e,true)
func tap(p):
	touch(0,p,true);touch(0,p,false)
func run():
	g=load("res://main.tscn").instantiate()
	g.phone=true
	root.add_child(g)
	while g.waiting:await process_frame
	await process_frame
	g.speed=0
	var mid=g.focus_point
	var left=mid-Vector2(100,0)
	var right=mid+Vector2(100,0)
	var old=g.center
	touch(0,mid,true);drag(0,right);touch(0,right,false)
	assert(g.center.x<old.x)
	g.activate(7)
	var before=g.zoom
	touch(0,left,true);touch(1,right,true);drag(1,right+Vector2(100,0));touch(0,left,false);touch(1,right,false)
	assert(g.zoom>before and g.undo.is_empty())
	tap(mid)
	assert(g.undo.size()==1)
	g.restore(g.undo,g.redo)
	g.activate(-1)
	g.center=old
	await process_frame;await process_frame
	var u=g.world.census.active[g.world.states[1].ruler]
	var pt=Vector2.ZERO
	for item in g.hit_people:
		if item[1].id==u.id:pt=item[0].get_center()
	assert(pt!=Vector2.ZERO)
	tap(pt)
	assert(g.dialog)
	g.enter_body(u)
	await process_frame
	var b=g.body
	var pad=b.pad
	var origin=b.eye
	touch(0,pad.base,true)
	drag(0,pad.base-Vector2(0,108)*pad.zoom)
	var yaw=b.yaw
	touch(1,right,true);drag(1,right+Vector2(10,0))
	assert(b.yaw!=yaw and pad.axis.length()>0.9)
	touch(2,pad.jump,true);touch(2,pad.jump,false)
	b.update_view(0.08)
	assert(b.rise>0 and b.eye!=origin)
	touch(0,pad.base,false);touch(1,right,false)
	assert(pad.axis==Vector2.ZERO and pad.look==-1)
	for i in [0,1,2]:
		g.quality=i;b.apply_quality();b.rebuild()
		assert(b.sunlight.shadow_enabled==(i==2))
		print("Profile ",i,"  instances ",b.town.multimesh.visible_instance_count)
	tap(pad.back.get_center())
	await process_frame
	assert(not g.body and g.hud.visible and g.world.people.controlled==0)
	print("TOUCH PASS")
	quit()
