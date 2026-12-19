extends SceneTree
const W=preload("res://world.gd")
var g
func _initialize():run.call_deferred()
func mouse(p,down):
	var e=InputEventMouseButton.new()
	e.position=p;e.global_position=p;e.pressed=down;e.button_index=1
	root.push_input(e,true)
	await process_frame
func click(p):
	await mouse(p,true);await mouse(p,false)
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	while g.waiting:await process_frame
	g.speed=0
	g.world=W.new()
	var w=g.world
	w.generate(11,256,1)
	g.adopt();g.zoom=40
	var center=Vector2i(128,128)
	var i=w.idx(center)
	for y in range(94,161):
		for x in range(94,161):w.paint(w.idx(Vector2i(x,y)),7)
	await process_frame
	await click(Vector2(47,298)*g.hud.scale)
	assert(g.dialog)
	var spawn_button=g.dialog.find_children("*","Button",true,false)[1]
	assert(spawn_button.text=="Создать человека")
	await click(spawn_button.get_global_rect().get_center())
	assert(g.tool==48 and not g.dialog)
	var p=g.origin+(Vector2(center)+Vector2.ONE/2)*g.zoom
	await click(p)
	assert(w.people.units.size()==1 and w.people.units[0].cell==i)
	assert(w.towns.is_empty() and w.people.pending(w)==1)
	g.restore(g.undo,g.redo);assert(w.people.units.is_empty())
	g.restore(g.redo,g.undo);assert(w.people.units.size()==1)
	for n in 3:w.tick()
	assert(w.towns.size()==1 and w.states.size()==1 and w.people.pending(w)==0)
	var town=w.towns.keys()[0]
	assert(w.towns[town]==1 and w.obj[town]==6)
	w.people.spawn(w,i)
	w.tick()
	assert(w.towns[town]==2 and w.towns.size()==1)
	assert(not w.people.spawn(w,0))
	w.paint(1,10);assert(not w.people.spawn(w,1))
	g.selected=1;g.rebuild()
	await click(Vector2(466,g.hud.h-45)*g.hud.scale)
	assert(g.spawn_count==5)
	await mouse(p,true)
	await create_timer(0.52).timeout
	await mouse(p,false)
	assert(w.people.units.size()>=12)
	var count=w.people.units.size()
	g.restore(g.undo,g.redo);assert(w.people.units.size()==2)
	g.restore(g.redo,g.undo);assert(w.people.units.size()==count)
	w.tick()
	assert(w.towns[town]==count and w.people.pending(w)==0)
	g.save_game("spawn_check_temp")
	var raw=var_to_bytes(w.pack())
	w.tick();g.load_game("spawn_check_temp")
	assert(var_to_bytes(w.pack())==raw)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://spawn_check_temp.god"))
	var old=w.pack();old.resize(14)
	assert(g.valid_save(old))
	w.unpack(old);assert(w.census.rolls[town].size()==w.towns[town] and w.people.pending(w)==0)
	var other=W.new()
	other.generate(11,256,2)
	for x in [10,11,13,14]:other.paint(x,7)
	other.owner[10]=other.nation("А")
	other.city(10,4,false)
	other.people.spawn(other,14)
	for j in 3:other.tick()
	assert(other.towns.size()==2)
	other.paint(12,4);other.place(12,10)
	assert(other.people.nearby(other,12)!=-1)
	print("SPAWN PASS")
	quit()
