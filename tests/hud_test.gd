extends SceneTree
var g
func _initialize():
	run.call_deferred()
func click(p):
	var move=InputEventMouseMotion.new()
	move.position=p;move.global_position=p
	root.push_input(move,true)
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=1;e.pressed=down;e.position=p;e.global_position=p
		root.push_input(e,true)
		await process_frame
	await process_frame
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	while g.waiting:await process_frame
	await process_frame
	var q=g.hud.scale
	await click(Vector2(775,19)*q)
	assert(g.speed==0)
	await click(Vector2(326,g.hud.h-47)*q)
	assert(g.tool==7)
	var raw=var_to_bytes(g.world.pack())
	await click(Vector2(1500,465)*q)
	assert(g.dialog)
	g.close();await process_frame
	var prev=g.center
	await click(g.hud.mini.get_global_rect().get_center())
	assert(prev!=g.center)
	for i in 6:
		await click(Vector2(42,104+i*94)*q)
		assert(g.dialog)
		g.close();await process_frame
	assert(g.undo.is_empty())
	assert(raw==var_to_bytes(g.world.pack()))
	for fn in [g.settings,g.brush_menu,g.help_menu,g.exit_menu,g.transfer_menu,g.city_menu]:
		fn.call()
		await process_frame
		g.close();await process_frame
	g.activate(7)
	await click(g.focus_point)
	assert(g.undo.size()==1)
	await click(Vector2(1580,g.hud.h-46)*q)
	assert(g.undo.is_empty())
	assert(raw==var_to_bytes(g.world.pack()))
	print("HUD PASS")
	quit()
