extends SceneTree
const W=preload("res://world.gd")
func _initialize():
	run.call_deferred()
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	while g.waiting:await process_frame
	g.speed=0
	for mode in 13:
		var a=W.new()
		a.generate(mode,256,294)
		print(mode," ",a.w,"x",a.h," nations ",a.states.size()," towns ",a.towns.size())
		assert(a.land.size()==a.w*a.h)
		var copy=bytes_to_var(var_to_bytes(a.pack()))
		for i in [0,a.w-1,a.w*a.h/2,a.w*(a.h-1),a.w*a.h-1]:
			a.paint(i,7);a.place(i,1);assert(a.obj[i]==1)
			a.place(i,5);assert(a.obj[i]==5)
			a.paint(i,10);assert(a.land[i]==10 and not a.obj[i])
			a.paint(i,0);assert(a.land[i]==0 and not a.owner[i])
		a.unpack(copy)
		for k in 400:a.tick()
		for i in a.towns:assert(a.land[i]>=5 and a.obj[i]==6)
		for i in a.land.size():
			assert(a.owner[i]==0 or (a.states.has(a.owner[i]) and a.land[i]>=5))
	var p=Vector2i(1,1)
	var i=g.world.idx(p)
	g.checkpoint()
	var old=g.world.land[i]
	g.tool=7;g.brush(p);assert(g.world.land[i]==7)
	g.restore(g.undo,g.redo);assert(g.world.land[i]==old)
	g.restore(g.redo,g.undo);assert(g.world.land[i]==7)
	g.world.treaty(1,2,-100)
	g.world.city(i,145,true)
	g.save_game("godworld_test_temp")
	var raw=var_to_bytes(g.world.pack())
	g.world.paint(i,0)
	g.load_game("godworld_test_temp")
	assert(raw==var_to_bytes(g.world.pack()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://godworld_test_temp.god"))
	for k in 6:
		g.category=k;g.rebuild();await process_frame;await process_frame
		print("tab ",k," ",g.bottom.size)
	g.country(false);g.close();g.journal();g.close();g.annex();g.close()
	g.world=W.new();g.world.generate(11,256,0)
	g.tool=7;g.flood(0);assert(g.world.land.count(7)==65536)
	g.tool=2;g.line(Vector2i.ZERO,Vector2i(255,255));assert(g.world.land.count(2)==255)
	print("PASS")
	quit()
