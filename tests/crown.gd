extends SceneTree
func _initialize():
	run.call_deferred()
func click(p,shift=false):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=1;e.pressed=down;e.position=p;e.global_position=p;e.shift_pressed=shift
		root.push_input(e,true)
		await process_frame
	await process_frame
func verify(w):
	var count=0
	var seen={}
	for i in w.towns:
		assert(w.census.rolls[i].size()==w.towns[i])
		for id in w.census.rolls[i]:
			var u=w.census.identity(id,i)
			assert(not seen.has(id) and u.name.length()>3 and u.home==i)
			seen[id]=true;count+=1
	for id in w.states:
		var s=w.states[id]
		if s.ruler:
			var u=w.census.active[s.ruler]
			assert(w.owner[u.home]==id)
			assert(w.census.title(w,id).ends_with(u.name))
	print("Named residents  ",count)
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	while g.waiting:await process_frame
	g.speed=0
	var w=g.world
	verify(w)
	await process_frame;await process_frame
	var first=w.states[1].ruler
	var u=w.census.active[first]
	var at=Vector2.ZERO
	for pair in g.hit_people:
		if pair[1].id==first:at=pair[0].get_center()
	assert(at!=Vector2.ZERO)
	await click(at)
	assert(g.dialog)
	var play=g.dialog.find_children("*","Button",true,false)[1]
	assert(play.text=="Играть от первого лица")
	await click(play.get_global_rect().get_center())
	assert(g.body and g.body.hero.id==first)
	var before=u.cell
	var cam=g.body
	var motion=Vector2.UP.rotated(-cam.yaw)*4
	cam.move(motion);cam.update_view(0)
	assert(u.cell!=before)
	var moved=u.cell
	w.tick()
	assert(u.cell==moved)
	var e=InputEventKey.new()
	e.pressed=true;e.keycode=KEY_ESCAPE
	root.push_input(e,true)
	await process_frame;await process_frame
	assert(not g.body and w.people.controlled==0 and u.cell==moved)
	assert(g.center==Vector2(w.pos(moved))+Vector2.ONE/2)
	var candidate=w.census.identity(w.census.rolls[u.home][-1],u.home)
	w.census.appoint(w,1,candidate)
	assert(w.states[1].ruler==candidate.id)
	for k in 10:
		w.states[1].form=k
		assert(w.census.title(w,1).begins_with(w.census.TITLES[k][candidate.female]))
	w.states[1].form=4;w.day+=1440;w.census.sync(w)
	assert(w.states[1].ruler!=candidate.id)
	var data=bytes_to_var(var_to_bytes(w.pack()))
	w.unpack(data)
	verify(w)
	assert(w.census.active[first].cell==moved and w.census.active[first].name==u.name)
	var earth=load("res://world.gd").new()
	earth.generate(0,512,32)
	verify(earth)
	print("CROWN PASS")
	quit()
