extends Node2D
const W=preload("res://world.gd")
const Art=preload("res://art.gd")
var art=Art.new()
var world=W.new()
var layer=TileMapLayer.new()
var center=Vector2.ZERO
var zoom=24.0
var cache={}
var loaded={}
var political=false
var clock=0.0
var accum=0.0
var speed=1
var tool=-1
var mode=0
var radius=0
var strength=100
var category=0
var selected=0
var target=0
var undo=[]
var redo=[]
var dragging=false
var phone=OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()
var gestures=preload("res://gestures.gd").new()
var quality_names=["Эконом","Баланс","Высоко"]
var quality=1
var sensitivity=1.0
var ready_world=null
var body=null
var hit_people=[]
var spawning=false
var spawn_count=1
var repeat_delay=0.0
var pulses=[]
var spawn_tick=0.0
var outline=PackedVector2Array()
var back_button

var first=Vector2i.ZERO
var last=Vector2i.ZERO
var ui=CanvasLayer.new()
var top
var bottom
var status
var tip
var dialog
var thread=Thread.new()
var waiting=false
var started=false
var night=false
var sound=AudioStreamPlayer.new()
var screen:Vector2:
	get:return get_viewport_rect().size
var origin:Vector2:
	get:return (focus_point-center*zoom).round()
func _ready():
	var config=ConfigFile.new()
	if config.load("user://touch.cfg")==OK:
		quality=clampi(config.get_value("video","quality",1),0,2)
		sensitivity=clampf(config.get_value("video","look",1.0),0.4,2.0)
	get_tree().quit_on_go_back=false
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	layer.tile_set=art.tiles
	layer.z_index=-1
	add_child(layer)
	add_child(ui)
	add_child(sound)
	interface()
	get_viewport().size_changed.connect(layout)
	generate(7,256,390,48,50,105,50,7,50)
func generate(k,s,num,f,o,p,m,r,c,continents=4,islands=12):
	close()
	waiting=true
	status.text="Создаём мир…"
	var next=W.new()
	if OS.has_feature("web"):
		next.generate(k,s,num,f,o,p,m,r,c,continents,islands)
		ready_world=next;return
	thread.start(func():
		next.generate(k,s,num,f,o,p,m,r,c,continents,islands)
		return next)
func _exit_tree():
	if thread.is_started():thread.wait_to_finish()
func reset():
	spawning=false;pulses.clear()
	cache.clear();loaded.clear();layer.clear()
	queue_redraw()
func adopt():
	undo.clear();redo.clear()
	selected=world.states.keys()[0] if world.states.size() else 0
	target=world.states.keys()[1] if world.states.size()>1 else 0
	reset()
	fit()
	if world.kind>=6 and world.towns.size():
		center=Vector2(world.pos(world.towns.keys()[0]))
		zoom=32
	tool=-1;mode=0;radius=0;category=0
	rebuild()
func fit():
	center=Vector2(world.w,world.h)/2
	zoom=minf((screen.x-(160 if phone else 455)*hud.scale.x)/world.w,(screen.y-(210 if phone else 139)*hud.scale.y)/world.h)
var pointer=Vector2.ZERO
func cell():
	return Vector2i(((pointer-origin)/zoom).floor())
func within():
	return not dialog and not waiting and not hud.blocked(pointer)
func sync():
	if not world.dirty.is_empty():hud.dirty=true;world.people.reconcile(world);world.census.sync(world)
	for chunk in world.dirty:
		cache.erase(chunk)
		if loaded.has(chunk):erase_chunk(chunk)
	world.dirty.clear()
	layer.visible=zoom>=8
	if not layer.visible:return
	layer.position=origin;layer.scale=Vector2.ONE*zoom/16
	var bounds=Rect2i(Vector2i((-origin/(zoom*32)).floor()),Vector2i((screen/(zoom*32)).ceil())+Vector2i(2,2))
	for chunk in loaded.keys():
		if not bounds.has_point(chunk):erase_chunk(chunk)
	for y in range(maxi(0,bounds.position.y),mini((world.h+31)/32,bounds.end.y)):
		for x in range(maxi(0,bounds.position.x),mini((world.w+31)/32,bounds.end.x)):
			var q=Vector2i(x,y)
			if loaded.has(q):continue
			loaded[q]=true
			for j in 1024:
				var p=q*32+Vector2i(j%32,j/32)
				var i=world.idx(p)
				if i>=0:layer.set_cell(p,0,Vector2i((i*73+i/7+p.y*31)%4,world.land[i]))
func erase_chunk(q):
	loaded.erase(q)
	for j in 1024:layer.erase_cell(q*32+Vector2i(j%32,j/32))
func overview():
	var a=Vector2i((-origin/(32*zoom)).floor()).max(Vector2i.ZERO)
	var b=Vector2i(((screen-origin)/(32*zoom)).ceil()).min(Vector2i((world.w+31)/32,(world.h+31)/32))
	for y in range(a.y,b.y):
		for x in range(a.x,b.x):
			var q=Vector2i(x,y)
			if not cache.has(q):
				var im=Image.create(32,32,false,Image.FORMAT_RGBA8)
				for j in 1024:
					var p=Vector2i(j%32,j/32)
					var i=world.idx(q*32+p)
					if i<0:continue
					var col=Color(W.COLORS[world.land[i]])
					var id=world.owner[i]
					if world.obj[i] in [1,2]:col=col.darkened(0.14)
					if world.obj[i]>=5:col=Color("eac590")
					if political and id:col=col.lerp(world.states[id].color,0.8)
					im.set_pixelv(p,col)
				cache[q]=ImageTexture.create_from_image(im)
			var p0=(origin+Vector2(q)*32*zoom).round()
			draw_texture_rect(cache[q],Rect2(p0,(origin+Vector2(q+Vector2i.ONE)*32*zoom).round()-p0),false)
	for i in world.towns:
		var p=origin+(Vector2(world.pos(i))+Vector2.ONE*0.5)*zoom
		var size=clampf(zoom*2,2,10)
		draw_rect(Rect2(p-Vector2.ONE*size/2,Vector2.ONE*size),Color("fff2af"))
func stamp(n,p,c=Color.WHITE):
	draw_texture_rect(art.sprite(n,c),Rect2(p-Vector2(0,zoom/4),Vector2(zoom,zoom*1.25)),false)
func _draw():
	if body:return
	if not started or not world.land.size():return
	if zoom<8:overview()
	else:
		var a=Vector2i((-origin/zoom).floor()).max(Vector2i.ZERO)
		var b=Vector2i(((screen-origin)/zoom).ceil()).min(Vector2i(world.w,world.h))
		for y in range(a.y,b.y):
			for x in range(a.x,b.x):
				var i=y*world.w+x
				var p=origin+Vector2(x,y)*zoom
				var t=world.land[i]
				var id=world.owner[i]
				if t>=5 and t!=11:
					for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
						var j=world.idx(Vector2i(x,y)+d)
						if j>=0 and world.land[j]<5:
							var mid=p+(Vector2.ONE+Vector2(d))*zoom*0.5
							var v=Vector2(d.y,d.x)*zoom*0.5
							draw_line(mid-v,mid+v,Color("fff4bd"),maxf(1,zoom*0.12))
							draw_line(mid-v*0.6+Vector2(d)*zoom*0.13,mid+v*0.8+Vector2(d)*zoom*0.13,Color("b6ffffaa"),maxf(1,zoom*0.06))
				var col=world.states[id].color if id else Color("db6245")
				var o=world.obj[i]
				if t<5 and (i*17+y*9)%23==0:
					draw_rect(Rect2(p+Vector2(0.31+0.18*sin(clock+i),0.55)*zoom,Vector2(zoom*0.37,maxf(1,zoom/16))),Color("c4ffff83"))
				if political and id:
					draw_rect(Rect2(p,Vector2.ONE*zoom),Color(col,0.46))
					for d in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP,Vector2i.LEFT]:
						var j=world.idx(Vector2i(x,y)+d)
						if j<0 or world.owner[j]!=id:
							var mid=p+(Vector2.ONE+Vector2(d))*zoom*0.5
							var v=Vector2(d.y,d.x)*zoom*0.5
							draw_line(mid-v,mid+v,col,2)
				if t==10:stamp(13,p)
				if o in [1,2,3,4]:
					var offset=Vector2((i*193+y*71)%7-3,(i*67+y*13)%5-2)
					stamp(o,p+(offset*zoom/20).round(),Color.WHITE.darkened(0.045*(i%4)))
				elif o:stamp(o,p,col)
				if o==6 and zoom>=16:
					var flag=p+Vector2(0.5,-0.13)*zoom
					draw_rect(Rect2(flag,Vector2(zoom*0.32,zoom*0.16)),col)
					draw_rect(Rect2(flag+Vector2(0,zoom*0.075),Vector2(zoom*0.32,maxf(1,zoom*0.04))),Color("fff2cf"))
				if o==5 and zoom>=20 and i%3==0:
					var f=fposmod(clock*0.45+i,1)
					draw_rect(Rect2(p+Vector2(0.63+0.15*f,-f*0.65)*zoom,Vector2.ONE*zoom*0.13),Color(1,1,1,0.7-f*0.7))
				
	draw_people()
	if night:draw_rect(Rect2(Vector2.ZERO,screen),Color(0.02,0.06,0.24,0.25+0.24*sin(clock*0.15)))
	if within() and (not phone or not gestures.fingers.is_empty()):
		var p=cell()
		var r=Rect2(origin+Vector2(p-Vector2i.ONE*radius)*zoom,Vector2.ONE*(2*radius+1)*zoom)
		if dragging and mode==3:r=Rect2(origin+Vector2(first.min(p))*zoom,Vector2((p-first).abs()+Vector2i.ONE)*zoom)
		if tool==48:
			var i=world.idx(p)
			var ok=world.people.passable(world,i) and world.land[i]>=5
			var spread=maxi(radius,0 if spawn_count==1 else (1 if spawn_count==5 else 3))
			var col=Color("6cfff0") if ok else Color("ff716e")
			draw_arc(r.get_center(),maxf(7,(spread+0.5)*zoom),0,TAU,48,col,2,true)
			draw_texture_rect(hud.icons.get_icon("people",24,col.to_html(false)),Rect2(pointer+Vector2(13,12),Vector2(24,24)),false)
		elif dragging and mode==5 and outline.size()>1:
			var pts=PackedVector2Array()
			for pt in outline:pts.append(origin+(pt+Vector2.ONE*0.5)*zoom)
			pts.append(pts[0]);draw_polyline(pts,Color("fff2aa"),2)
		elif dragging and mode==2:draw_line(origin+(Vector2(first)+Vector2.ONE/2)*zoom,r.get_center(),Color.WHITE,2)
		elif mode==0 and radius:draw_arc(r.get_center(),r.size.x/2,0,TAU,48,Color.WHITE,2)
		else:draw_rect(r,Color.WHITE,false,2)
func _process(dt):
	if body:
		accum+=dt*mini(1,speed)
		while accum>=1:
			world.tick();accum-=1
			if not world.dirty.is_empty():body.rebuild();cache.clear();loaded.clear();layer.clear();world.dirty.clear()
			if world.day%360==0:save_game("auto")
		body.update_view(dt)
		return
	if waiting:
		hud.hide();status.show()
		if not thread.is_alive():
			world=ready_world if ready_world else thread.wait_to_finish();ready_world=null;waiting=false;adopt();started=true;hud.show();status.hide()
		return
	if phone:gestures.update(self)
	spawn_tick+=dt
	if spawning and not dialog and within():
		repeat_delay-=dt
		if repeat_delay<=0:
			drop_people(false)
			repeat_delay=0.16
	if not dialog and not dragging:
		clock+=dt if speed else 0
		accum+=dt*speed
		while accum>=1:
			var serial_before=world.serial
			world.tick();accum-=1
			if world.serial!=serial_before:
				selected=world.serial
				rebuild()
				notice("Основано государство  •  "+world.states[selected].title)
			if world.day%360==0:save_game("auto")
		var dir=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
		center+=dir*dt*520/zoom
	center=center.clamp(Vector2.ZERO,Vector2(world.w,world.h))
	sync()
	hud.refresh(dt)
	queue_redraw()
func snapshot():
	var raw=var_to_bytes(world.pack())
	return [raw.size(),raw.compress(FileAccess.COMPRESSION_ZSTD)]
func checkpoint():
	undo.append(snapshot())
	if undo.size()>12:undo.pop_front()
	redo.clear()
	back_button.disabled=false;back_button.modulate=Color.WHITE
func restore(stack,other):
	if stack.is_empty():return
	other.append(snapshot())
	var a=stack.pop_back()
	world.unpack(bytes_to_var(a[1].decompress(a[0],FileAccess.COMPRESSION_ZSTD)))
	if not world.states.has(selected):selected=0
	if not world.states.has(target):target=0
	reset();rebuild()
func save_game(slot="manual"):
	var f=FileAccess.open_compressed("user://"+slot+".god",FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	if f:
		f.store_var(world.pack());f.close()
		notice("Сохранено  •  "+slot)
	else:notice("Ошибка записи")
func valid_save(a):
	if not a is Array or a.size() not in [14,15,16]:return false
	if a.size()==16:
		if not a[15] is Array or a[15].size()!=3 or not a[15][0] is Dictionary:return false
	if a.size()>=15:
		if not a[14] is Array or a[14].size()!=2 or not a[14][0] is Array or not a[14][1] is int:return false
		for u in a[14][0]:
			if not u is Dictionary or not u.has_all(["id","name","cell","prev","home","since","born"]):return false
			if not u.cell is int or u.cell<0 or u.cell>=a[0]*a[1]:return false
	if not a[0] is int or not a[1] is int or a[0]<1 or a[1]<1 or a[0]>4096 or a[1]>6000:return false
	if not a[2] is PackedByteArray or not a[3] is PackedByteArray or not a[4] is PackedInt32Array:return false
	for k in [2,3,4]:
		if a[k].size()!=a[0]*a[1]:return false
	for k in [5,6,7,8]:
		if not a[k] is Dictionary:return false
	if not a[9] is Array or not a[11] is int or a[11]<0 or a[11]>=W.MAPS.size():return false
	for i in a[2].size():
		if a[2][i]>=W.LAND.size() or a[3][i]>=W.OBJ.size() or (a[4][i]!=0 and not a[5].has(a[4][i])):return false
	return true
func load_game(slot="manual"):
	var f=FileAccess.open_compressed("user://"+slot+".god",FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if not f:notice("Нет сохранения  •  "+slot);return
	var a=f.get_var()
	if not valid_save(a):notice("Ошибка загрузки");return
	close();world.unpack(a);adopt();notice("Мир загружен")
func notice(s):
	tip.text=s
	tip.show()
	await get_tree().create_timer(2).timeout
	if tip.text==s:tip.hide()
func change(i):
	if i<0 or (strength<100 and world.rng.randi()%100>=strength):return
	if tool<0:return
	if tool<15:world.paint(i,tool)
	elif tool<40:world.place(i,tool-20)
	elif tool==40 and world.land[i]>=5:
		world.owner[i]=selected;world.city(i,100,true)
	elif tool==41 and world.land[i]>=5:world.owner[i]=selected
	elif tool==42:world.owner[i]=0
	elif tool==43 and world.towns.has(i):world.towns[i]+=100
	elif tool==44:world.paint(i,0)
	elif tool==45:world.paint(i,9 if world.rng.randf()<0.5 else 10)
	elif tool==46 and world.land[i]>=5:world.place(i,world.rng.randi_range(1,4))
	elif tool==47:
		var count=0
		for d in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
			var n=world.idx(world.pos(i)+d)
			if n>=0 and world.land[n]>=5:count+=1
		if count>=3 and world.land[i]<5:world.paint(i,5)
		if count<=1 and world.land[i]>=5:world.paint(i,3)
	world.mark(i)
func brush(p):
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			if mode!=0 or x*x+y*y<=radius*radius:change(world.idx(p+Vector2i(x,y)))
func line(a,b):
	var n=maxi(abs(a.x-b.x),abs(a.y-b.y))
	if n==0:brush(b);return
	for k in range(1,n+1):brush(Vector2i(Vector2(a).lerp(Vector2(b),float(k)/n).round()))
func flood(i):
	var ids=world.owner if tool in [41,42] else world.land
	var original=ids[i]
	var visited=PackedByteArray()
	visited.resize(world.land.size());visited[i]=1
	var stack=PackedInt32Array([i])
	while stack.size():
		var j=stack[-1];stack.resize(stack.size()-1)
		change(j)
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var k=world.idx(world.pos(j)+d)
			if k>=0 and not visited[k] and ids[k]==original and (tool not in [41,42] or world.land[k]>=5):
				visited[k]=1;stack.append(k)
func _input(e):
	if body:
		body.handle(e);return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if not phone:
			phone=true;layout()
		if gestures.handle(self,e):get_viewport().set_input_as_handled()
		return
	if phone and e is InputEventMouse and (e.device==-1 or not gestures.fingers.is_empty()):return
	game_input(e)
func game_input(e):
	if e is InputEventMouse:pointer=e.position
	if e is InputEventMouseButton and e.button_index==1 and not e.pressed:spawning=false
	if waiting:return
	if e is InputEventKey and e.pressed and not e.echo and not dragging:
		spawning=false
		if e.keycode==KEY_ESCAPE:
			if dialog:close()
			else:tool=-1;rebuild()
			return
		if dialog:return
		match e.keycode:
			KEY_SPACE:speed=0 if speed else 1;rebuild()
			KEY_HOME:fit()
			KEY_H:start_people()
			KEY_TAB:toggle_map()
			KEY_Z:if e.ctrl_pressed:restore(undo,redo)
			KEY_Y:if e.ctrl_pressed:restore(redo,undo)
			KEY_F5:save_game()
			KEY_F9:load_game()
			KEY_F11:fullscreen()
	if e is InputEventMouseButton and e.button_index==1 and not e.pressed and dragging:
		dragging=false
		var p=cell().clamp(Vector2i.ZERO,Vector2i(world.w-1,world.h-1))
		if not within():return
		if mode==5:
			if outline.size()<3:brush(first)
			else:
				var bounds=Rect2(outline[0],Vector2.ZERO)
				for q in outline:bounds=bounds.expand(q)
				for y in range(int(bounds.position.y),int(bounds.end.y)+1):
					for x in range(int(bounds.position.x),int(bounds.end.x)+1):
						if Geometry2D.is_point_in_polygon(Vector2(x,y),outline):change(world.idx(Vector2i(x,y)))
		if mode==2:brush(first);line(first,p)
		if mode==3:
			for y in range(mini(first.y,p.y),maxi(first.y,p.y)+1):
				for x in range(mini(first.x,p.x),maxi(first.x,p.x)+1):change(world.idx(Vector2i(x,y)))
		return
	if not within():return
	if e is InputEventMouseButton and e.pressed and e.button_index==1 and e.shift_pressed:
		var picked=pick_person(pointer)
		if picked:enter_body(picked)
		return
	if e is InputEventMouseMotion:
		if e.button_mask&6:center-=e.relative/zoom
		elif dragging and mode==5 and last!=cell():last=cell().clamp(Vector2i.ZERO,Vector2i(world.w-1,world.h-1));outline.append(Vector2(last))
		elif dragging and mode<2 and last!=cell():line(last,cell());last=cell()
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [4,5] and not dragging:
			var v=(e.position-origin)/zoom
			var z=zoom*(1.4 if e.button_index==4 else 1/1.4)
			zoom=clampf(roundf(z) if z>=8 else z,0.06,80)
			center=v-(e.position-focus_point)/zoom
		elif e.button_index==1:
			var i=world.idx(cell())
			if i<0:return
			if tool==48:
				spawning=drop_people(true)
				repeat_delay=0.38
				return
			if tool<0:
				var resident=pick_person(pointer)
				if not resident:resident=world.people.person_at(i)
				if resident:
					show_person(resident);return
				if world.owner[i]:selected=world.owner[i];category=3;rebuild()
				var details=W.LAND[world.land[i]]
				if world.obj[i]:details+="   •   "+W.OBJ[world.obj[i]]
				if world.towns.has(i):details+="   •   %d чел."%world.towns[i]
				notice(str(cell())+"   "+details)
				return
			checkpoint()
			first=cell();last=first;outline=PackedVector2Array([Vector2(first)])
			if tool==40:
				change(i);return
			if mode==4:flood(i);return
			dragging=true
			if mode<2:brush(first)
			if tool in [44,45]:world.log_event("Катастрофа "+str(first));beep(95)
func beep(freq):
	var stream=AudioStreamWAV.new()
	stream.mix_rate=22050
	var data=PackedByteArray()
	for i in 3500:data.append(int(28*sin(TAU*freq*i/22050.0)*(1-i/3500.0))&255)
	stream.data=data;sound.stream=stream;sound.play()
func toggle_map():
	political=not political;cache.clear();rebuild()
func fullscreen():
	get_window().mode=Window.MODE_FULLSCREEN if get_window().mode==Window.MODE_WINDOWED else Window.MODE_WINDOWED
func box(color,border="35485b",pad=8):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(color);s.border_color=Color(border)
	s.set_border_width_all(1);s.set_corner_radius_all(5)
	s.content_margin_left=pad;s.content_margin_right=pad
	s.content_margin_top=5;s.content_margin_bottom=5
	return s
func panel(parent):
	var p=PanelContainer.new()
	parent.add_child(p)
	p.add_theme_stylebox_override("panel",box("142131","788faa",18))
	return p
func row(parent):
	var r=HBoxContainer.new();parent.add_child(r)
	r.add_theme_constant_override("separation",6)
	return r
func label(parent,s,sz=15,col="d4e6ea"):
	var l=Label.new();l.text=s
	l.add_theme_font_size_override("font_size",maxi(20,sz) if phone else sz);l.modulate=Color(col)
	parent.add_child(l)
	return l
func spacer(r):
	var c=Control.new();c.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(c)
func button(parent,s,fn,on=false,icon=null):
	var b=Button.new()
	b.text=s;b.icon=icon
	if phone:
		for key in ["   F5","   F9","   Home","   Esc","   Ctrl+Y"]:b.text=b.text.replace(key,"")
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal",box("20645f","59d7bd") if on else box("1c293b","70869e"))
	b.add_theme_stylebox_override("hover",box("345066","6bd7bf"))
	b.add_theme_stylebox_override("pressed",box("187563"))
	b.add_theme_font_size_override("font_size",21 if phone else 14)
	b.add_theme_constant_override("icon_max_width",22)
	b.custom_minimum_size=Vector2(65,66) if phone else Vector2(32,32)
	b.pressed.connect(fn);parent.add_child(b)
	return b
func options(parent,arr,value,fn):
	var o=OptionButton.new();parent.add_child(o)
	o.focus_mode=Control.FOCUS_NONE
	o.add_theme_font_size_override("font_size",21 if phone else 14)
	if phone:
		o.custom_minimum_size.y=62;o.get_popup().add_theme_constant_override("v_separation",24);o.get_popup().add_theme_font_size_override("font_size",22)
	for s in arr:o.add_item(str(s))
	o.select(value)
	o.item_selected.connect(fn)
	return o
var hud=preload("res://hud.gd").new()
var focus_point:Vector2:
	get:return screen*0.5-(Vector2(38,12) if phone else Vector2(125,21))*hud.scale
func interface():
	RenderingServer.set_default_clear_color(Color("091521"))
	hud.g=self;ui.add_child(hud)
	status=label(ui,"",18)
	status.position=Vector2(100,60);status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tip=label(ui,"",18,"ffebba");tip.position=Vector2(105,100);tip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tip.add_theme_color_override("font_shadow_color",Color.BLACK)
	layout()
func layout():
	hud.resize_hud()
func choose(t):
	if tool==t and t in [3,7,14]:tools_menu();return
	tool=t;rebuild()
func rebuild():
	hud.build()
func close():
	if dialog:dialog.queue_free();dialog=null
func popup(title):
	close()
	dialog=ColorRect.new();ui.add_child(dialog);dialog.color=Color("05121ebb");dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mid=CenterContainer.new();dialog.add_child(mid);mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content=VBoxContainer.new()
	if phone:
		var holder=VBoxContainer.new();panel(mid).add_child(holder)
		var header=row(holder);label(header,title,27,"ffc76b");spacer(header);button(header,"Закрыть",close)
		var scroll=ScrollContainer.new()
		scroll.custom_minimum_size=Vector2(minf(940,screen.x-84),minf(525,screen.y-164))
		holder.add_child(scroll);scroll.add_child(content)
		content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation",13)
		return content
	panel(mid).add_child(content)
	content.custom_minimum_size.x=490;content.add_theme_constant_override("separation",9)
	var r=row(content);label(r,title,22,"ffc76b");spacer(r);button(r,"Закрыть",close)
	return content
func slots():
	var v=popup("Мои карты")
	var folder=DirAccess.open("user://")
	folder.make_dir_recursive("maps")
	var entries=[]
	for file in DirAccess.get_files_at("user://maps"):
		if file.ends_with(".god"):entries.append(file.get_basename())
	label(v,"Имя карты")
	var name_field=LineEdit.new();v.add_child(name_field)
	name_field.text=W.MAPS[world.kind]+" "+str(world.day)
	button(v,"Сохранить копию",func():
		var title=name_field.text.strip_edges()
		if title.is_empty() or not title.is_valid_filename() or title.length()>80:
			name_field.placeholder_text="Введите допустимое имя";name_field.text="";return
		if FileAccess.file_exists("user://maps/"+title+".god"):
			name_field.text=title+" 2";return
		save_game("maps/"+title);slots(),true)
	if entries.size():
		var list=resident_list();v.add_child(list)
		list.custom_minimum_size.y=195
		for item in entries:list.add_item(item)
		list.select(0)
		button(v,"Загрузить выбранную карту",func():
			if list.is_anything_selected():load_game("maps/"+entries[list.get_selected_items()[0]]))
	label(v,"Карты сохраняются в этом браузере на этом устройстве.\nПри загрузке текущий мир будет заменён." if OS.has_feature("web") else "Для переноса используйте файлы .god из папки карт.\nПри загрузке текущий мир будет заменён.",14)
	if not phone and not OS.has_feature("web"):button(v,"Открыть папку карт",func():OS.shell_open(ProjectSettings.globalize_path("user://maps")))
func library():
	var v=popup("Создать мир")
	var r=row(v)
	var map=options(r,W.MAPS,world.kind,func(_k):pass)
	var size=options(r,[256,512,1024,2048,4096],1,func(_k):pass)
	label(r,"Seed")
	var num=LineEdit.new();r.add_child(num);num.text=str(randi()%999999);num.custom_minimum_size.x=100
	var sliders=[]
	var names=["Леса","Уровень моря *","Жителей на город","Горные массивы","Реки","Тепло","Материки **","Острова **"]
	for k in names.size():
		r=row(v);label(r,names[k]).custom_minimum_size.x=167
		var s=make_slider();s.max_value=[100,100,300,100,100,100,10,40][k];s.value=[55,50,90,50,12,50,4,12][k];s.custom_minimum_size.x=415 if phone else 250;r.add_child(s);sliders.append(s)
		var l=label(r,str(int(s.value)))
		s.value_changed.connect(func(x):l.text=str(int(x)))
	label(v,"* Для вымышленных миров. Земля и регионы сохраняют\nпропорции. Размер задаёт ширину в клетках.\n** Для новых, диких и средневековых миров. Архипелаг\nучитывает только острова. Соседние участки могут слиться.",14)
	label(v,"Текущий мир будет заменён. Сохраните его заранее.",14,"ffcc82")
	button(v,"Создать",func():generate(map.selected,256<<size.selected,int(num.text),int(sliders[0].value),int(sliders[1].value),int(sliders[2].value),int(sliders[3].value),int(sliders[4].value),int(sliders[5].value),int(sliders[6].value),int(sliders[7].value)),true)
func country(fresh):
	var v=popup("Новая страна" if fresh else "Государство")
	var field=LineEdit.new();v.add_child(field)
	field.text="Новая страна" if fresh else world.states[selected].title
	var tint=ColorPickerButton.new();v.add_child(tint);tint.custom_minimum_size.y=38
	tint.color=Color("f98163") if fresh else world.states[selected].color
	tint.edit_alpha=false
	label(v,"Форма государства")
	var form=options(v,world.census.FORMS,0 if fresh else world.states[selected].form,func(_i):pass)
	if not fresh:
		var cities=0;var pop=0
		for i in world.towns:
			if world.owner[i]==selected:cities+=1;pop+=world.towns[i]
		label(v,"Городов %d   •   Население %d"%[cities,pop])
		var s=world.states[selected]
		if s.ruler:button(v,world.census.title(world,selected),show_person.bind(world.census.active[s.ruler]),true)
		else:label(v,"Правитель появится с первым населённым городом.")
		button(v,"Жители страны",people_list.bind(selected))
		label(v,"Казна %d   •   Армия %d   •   Эпоха %d"%[s.gold,s.army,s.tech])
	button(v,"Создать и рисовать границу" if fresh else "Применить",func():
		if field.text.strip_edges().is_empty():return
		checkpoint()
		if fresh:selected=world.nation(field.text);tool=41;political=true;world.log_event("Основание • "+field.text)
		world.states[selected].title=field.text;world.states[selected].color=tint.color
		if world.states[selected].form!=form.selected:
			world.states[selected].form=form.selected;world.states[selected].since=world.day
			world.log_event(world.census.FORMS[form.selected]+" "+field.text)
		cache.clear();close();rebuild(),true)
func annex():
	var v=popup("Передача всех территорий")
	label(v,world.states[target].title+"  →  "+world.states[selected].title)
	button(v,"Подтвердить",func():
		checkpoint()
		for i in world.owner.size():
			if world.owner[i]==target:world.owner[i]=selected
		for d in [world.relations,world.wars]:
			for k in d.keys():
				if k.x==target or k.y==target:d.erase(k)
		world.log_event("Аннексия • "+world.states[target].title);world.states.erase(target);target=0;world.census.sync(world)
		reset();close();rebuild())
func journal():
	var v=popup("Хроника")
	var sc=ScrollContainer.new();v.add_child(sc);sc.custom_minimum_size.y=410
	var col=VBoxContainer.new();sc.add_child(col)
	for s in world.history:label(col,s)
func section(k):
	category=k;rebuild()
	match k:
		0:world_menu()
		1:tools_menu()
		2:city_menu()
		3:pick_country()
		4:diplomacy()
		5:border_menu()
func world_menu():
	var v=popup("Мир  ·  "+W.MAPS[world.kind])
	if phone:button(v,"Помощь и управление",help_menu)
	label(v,"%d × %d клеток     •     %d государств"%[world.w,world.h,world.states.size()])
	button(v,"Новый мир и готовые карты",library,true)
	button(v,"Мои карты",slots)
	button(v,"Сохранить мир   F5",func():close();save_game())
	button(v,"Загрузить мир   F9",load_game)
	button(v,"Журнал событий",journal)
	button(v,"Показать весь мир   Home",func():close();fit())
	button(v,"Осмотр клеток   Esc",activate.bind(-1))
func help_menu():
	var v=popup("Управление")
	if phone:
		label(v,"Осмотр — двигайте карту пальцем. Щипок меняет масштаб.\nКоснитесь жителя и выберите «Играть от первого лица».\nВ 3D слева находится джойстик, справа — обзор.\nСдвиньте джойстик до края для бега.\nКоснитесь счётчика FPS для смены качества.",22)
		button(v,"Осмотр",activate.bind(-1));return
	label(v,"ЛКМ     Применить инструмент или открыть карточку\nShift + ЛКМ по человеку     Играть от первого лица\nH     Создать человека\nПКМ и WASD     Перемещать карту\nКолесо     Изменить масштаб\nHome     Показать мир целиком\nTab     Показать или скрыть границы\nПробел     Пауза и продолжение\nEsc     Закрыть окно или вернуться к осмотру\nCtrl+Z и Ctrl+Y     Отмена и повтор\nF5 и F9     Сохранить и загрузить\n\nНажмите на название страны для выбора, на флаговую\nподпись для редактирования. Меню «Мир» содержит\nкарты, сохранения и журнал.")
	button(v,"Осмотр",activate.bind(-1))
func settings():
	var v=popup("Настройки")
	if phone:
		var presets=row(v)
		label(presets,"Графика 3D")
		for i in 3:button(presets,quality_names[i],func():quality=i;store_quality();settings(),quality==i)
		var sens=row(v);label(sens,"Обзор")
		for value in [0.6,1.0,1.5]:button(sens,"×"+str(value),func():sensitivity=value;store_quality();settings(),is_equal_approx(sensitivity,value))
	else:button(v,"На весь экран   F11",fullscreen)
	button(v,"День и ночь",func():night=not night;settings(),night)
	var r=row(v);label(r,"Скорость")
	for k in [1,2,4,5,8,10,50,100]:button(r,"×"+str(k),func():speed=k;close();rebuild(),speed==k)
	button(v,"Загрузить автосохранение",load_game.bind("auto"))
	if not phone and not OS.has_feature("web"):button(v,"Папка миров",func():OS.shell_open(ProjectSettings.globalize_path("user://")))
	button(v,"Сохранить мир",func():close();save_game())
func exit_menu():
	var v=popup("Выйти из GODWORLD?")
	button(v,"Сохранить и выйти",func():save_game();get_tree().quit())
	button(v,"Выйти без сохранения",func():get_tree().quit())
func map_zoom(k):
	if k==2:fit();return
	zoom=clampf(zoom*(1.4 if k==0 else 1/1.4),0.06,80)
func tool_title(t):
	if t==48:return "Человек"
	if t<0:return "Осмотр"
	if t<15:return W.LAND[t]
	if t<40:return W.OBJ[t-20]
	return ["Город","Передача","Освобождение","+100 жителей","Потоп","Землетрясение","Разброс","Сглаживание"][t-40]
func activate(k):
	spawning=false
	close();tool=k
	if k in [41,42]:political=true;cache.clear()
	rebuild()
func tool_grid(v,items,n):
	var grid=GridContainer.new();grid.columns=n;v.add_child(grid)
	for i in items:
		var pic=null
		if i>=0 and i<15:pic=art.icons[i]
		if i>20 and i<40:pic=art.sprite(i-20,Color("eb9543"))
		var b=button(grid,tool_title(i),activate.bind(i),tool==i,pic)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
func tools_menu():
	var v=popup("Редактирование территорий")
	label(v,"Ландшафт")
	tool_grid(v,range(15),5)
	label(v,"Природа и стихии")
	tool_grid(v,[21,22,23,24,46,44,45,47,20,-1],5)
	button(v,"Кисть и плотность",brush_menu)
	button(v,"Повторить действие   Ctrl+Y",func():close();restore(redo,undo)).disabled=redo.is_empty()
func city_menu():
	var v=popup("Люди и город")
	button(v,"Создать человека",start_people,true,hud.icons.get_icon("people",24,"ffcf99")).custom_minimum_size.y=72 if phone else 48
	label(v,"Коснитесь суши или удерживайте для серии. На лугу люди\nоснуют поселение, рядом с городом — присоединятся к нему.",15)
	button(v,"Все жители   ·   "+str(total_population()),people_list)
	label(v,"Строительство",17,"ffc76b")
	button(v,"Страна  ·  "+(world.states[selected].title if selected else "Нейтрально"),pick_country)
	tool_grid(v,[40,43,20,25,26,27,28,29,30,31,32,-1],3)
func make_slider():
	var slider=HSlider.new()
	if phone:
		slider.custom_minimum_size=Vector2(360,64)
		slider.add_theme_icon_override("grabber",hud.icons.get_icon("aim",40,"6af5eb"))
		slider.add_theme_icon_override("grabber_highlight",hud.icons.get_icon("aim",40,"fff8d3"))
	return slider
func brush_menu():
	if tool==48:
		var box_ui=popup("Радиус расселения")
		label(box_ui,"Первый человек появится под курсором. Радиус задаёт\nразброс группы и следующих людей при удержании ЛКМ.",16)
		var desc=label(box_ui,"Радиус   "+str(radius))
		var spread=make_slider();spread.max_value=30;spread.value=radius;box_ui.add_child(spread)
		spread.value_changed.connect(func(x):radius=int(x);desc.text="Радиус   "+str(radius);rebuild())
		button(box_ui,"Готово",close,true)
		return
	var v=popup("Кисть")
	var names=["Круг","Квадрат","Линия","Прямоугольник","Заливка","Контур"]
	var grid=GridContainer.new();grid.columns=3;v.add_child(grid)
	for k in names.size():
		var b=button(grid,names[k],func():mode=k;rebuild();brush_menu(),mode==k)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var l=label(v,"Радиус   "+str(radius))
	var slider=make_slider();slider.max_value=30;slider.value=radius;v.add_child(slider)
	slider.value_changed.connect(func(x):radius=int(x);l.text="Радиус   "+str(radius);rebuild())
	var r=row(v);label(r,"Плотность")
	for k in [25,50,75,100]:button(r,str(k)+"%",func():strength=k;brush_menu(),strength==k)
	button(v,"Готово",close,true)
func border_menu():
	var v=popup("Границы")
	button(v,"Скрыть границы" if political else "Показать границы",func():close();toggle_map(),political)
	button(v,"Передать земли",transfer_menu)
	button(v,"Освободить территорию",activate.bind(42))
	button(v,"Создать государство",country.bind(true))
	button(v,"Осмотр",activate.bind(-1))
func pick_country():
	var v=popup("Государства")
	button(v,"Создать страну",country.bind(true),true)
	if selected:button(v,"Изменить  ·  "+world.states[selected].title,country.bind(false))
	var list=resident_list();v.add_child(list);list.custom_minimum_size.y=348
	var ids=[0]+world.states.keys()
	for id in ids:
		list.add_item(world.states[id].title if id else "Нейтрально")
		if id:list.set_item_custom_fg_color(list.item_count-1,world.states[id].color.lightened(0.48))
	list.select(ids.find(selected));list.ensure_current_is_visible()
	list.item_selected.connect(func(k):selected=ids[k];activate(-1))
func country_select(v,id,fn):
	var ids=world.states.keys()
	var names=[]
	for i in ids:names.append(world.states[i].title)
	var o=options(v,names,ids.find(id),func(k):fn.call(ids[k]))
	o.fit_to_longest_item=false;o.clip_text=true;o.custom_minimum_size.x=445
func transfer_menu():
	if not world.states.size():pick_country();return
	var v=popup("Передать земли")
	label(v,"Получатель территории")
	var choice=[selected if selected else world.states.keys()[0]]
	country_select(v,choice[0],func(k):choice[0]=k)
	label(v,"Выделите землю кистью на карте. Здания сохранятся.")
	button(v,"Перейти к кисти",func():selected=choice[0];activate(41),true)
func diplomacy(other=0,war=false):
	if world.states.size()<2:
		var v=popup("Дипломатия")
		label(v,"Для переговоров нужны две страны.")
		button(v,"Создать страну",country.bind(true));return
	if not selected:selected=world.states.keys()[0]
	if other:target=other
	if not target or target==selected:
		for id in world.states:
			if id!=selected:target=id;break
	var v=popup("Объявление войны" if war else "Дипломатия")
	label(v,"Ваша страна")
	country_select(v,selected,func(k):selected=k;rebuild();diplomacy(0,war))
	label(v,"Вторая страна")
	country_select(v,target,func(k):
		if k!=selected:target=k
		rebuild();diplomacy(0,war))
	label(v,"Отношения   %d"%world.relations.get(world.pair(selected,target),0))
	var actions={-100:"Объявить войну",0:"Заключить мир",50:"Торговля",100:"Союз"}
	for k in actions:
		if war and k!=-100:continue
		button(v,actions[k],func():checkpoint();world.treaty(selected,target,k);close();rebuild(),k==-100)
	if not war:button(v,"Аннексия",annex)

func start_people():
	category=2;radius=0;spawn_count=1
	activate(48)
	notice("Коснитесь суши или удерживайте палец" if phone else "ЛКМ на суше  •  удерживайте для серии")
func drop_people(initial):
	if tool!=48:return false
	var p=cell()
	var i=world.idx(p)
	if not world.people.passable(world,i) or world.land[i]<5:
		if initial:notice("Выберите сушу без гор")
		return false
	if initial:checkpoint()
	var spread=maxi(radius,0 if spawn_count==1 else (1 if spawn_count==5 else 3))
	for n in spawn_count:
		var j=i
		if spread and (n>0 or not initial):
			for trial in 10:
				var d=Vector2i(world.rng.randi_range(-spread,spread),world.rng.randi_range(-spread,spread))
				if d.length_squared()>spread*spread:continue
				var k=world.idx(p+d)
				if world.people.passable(world,k) and world.land[k]>=5:
					j=k;break
		world.people.spawn(world,j)
	pulses.append([Vector2(p)+Vector2.ONE/2,spawn_tick,spawn_count])
	if initial:beep(660)
	return true
func draw_people():
	hit_people.clear()
	var area=Rect2(-Vector2.ONE*zoom,screen+Vector2.ONE*zoom*2)
	for u in world.people.units:
		var p=Vector2(world.pos(u.prev)).lerp(Vector2(world.pos(u.cell)),smoothstep(0,0.78,accum))
		var offset=Vector2(sin(u.id*2.4),cos(u.id*1.8))*0.22
		if u.has("feet"):offset=u.feet-Vector2.ONE/2
		var foot=origin+(p+Vector2(0.5,0.78)+offset)*zoom
		if not area.has_point(foot):continue
		var id=world.owner[u.home] if world.towns.has(u.home) else 0
		var col=world.states[id].color if id else Color("ffbd47")
		if zoom<4 and u.get("citizen",false):continue
		if zoom<11:
			hit_people.append([Rect2(foot-Vector2.ONE*4,Vector2.ONE*8),u])
			draw_circle(foot,2.5,Color("253441"))
			draw_circle(foot,1.7,col.lightened(0.25))
			continue
		var unit=maxf(1,roundf(zoom/13))
		var walk=sin(clock*11+u.id)>0 and u.prev!=u.cell
		var base=foot.round()
		hit_people.append([Rect2(base-Vector2(4,11)*unit,Vector2(8,12)*unit),u])
		if id and world.states[id].ruler==u.id:
			var size_px=maxf(13,unit*5)
			draw_texture_rect(hud.icons.get_icon("crown",24,"ffdb54"),Rect2(base-Vector2(size_px/2,unit*9+size_px),Vector2.ONE*size_px),false)
			hit_people[-1][0].position.y-=size_px;hit_people[-1][0].size.y+=size_px
		draw_rect(Rect2(base+Vector2(-3,0)*unit,Vector2(6,1)*unit),Color("15263688"))
		var hair=["5a352a","a25130","342635","d48b33"][u.id%4]
		var skin=["ffe1af","efb581","be7952"][u.id%3]
		var dark=Color("242333")
		draw_rect(Rect2(base+Vector2(-2,-2)*unit,Vector2(unit,unit*(1 if walk else 2))),dark)
		draw_rect(Rect2(base+Vector2(1,-2)*unit,Vector2(unit,unit*(2 if walk else 1))),dark)
		draw_rect(Rect2(base+Vector2(-2,-5)*unit,Vector2(4,3)*unit),col)
		draw_rect(Rect2(base+Vector2(-2,-3)*unit,Vector2(4,1)*unit),col.darkened(0.32))
		for side in [-3,2]:draw_rect(Rect2(base+Vector2(side,-4)*unit,Vector2(1,2)*unit),Color(skin))
		draw_rect(Rect2(base+Vector2(-2,-8)*unit,Vector2(4,3)*unit),Color(skin))
		draw_rect(Rect2(base+Vector2(-2,-9)*unit,Vector2(4,2)*unit),Color(hair))
		draw_rect(Rect2(base+Vector2(1 if u.cell>=u.prev else -2,-7)*unit,Vector2.ONE*unit),dark)
	for n in range(pulses.size()-1,-1,-1):
		var fx=pulses[n]
		var age=spawn_tick-fx[1]
		if age>0.85:pulses.remove_at(n);continue
		var loc=origin+fx[0]*zoom
		var glow=Color("fff6ae");glow.a=1.0-age/0.85
		for j in 8:
			var at=loc+Vector2.RIGHT.rotated(j*PI/4)*(8+age*34)
			draw_rect(Rect2(at.round(),Vector2.ONE*3),glow)
		var at=loc+Vector2(-9,-20-age*36)
		draw_string(ThemeDB.fallback_font,at+Vector2(1,1),"+"+str(fx[2]),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color(0,0,0,glow.a))
		draw_string(ThemeDB.fallback_font,at,"+"+str(fx[2]),HORIZONTAL_ALIGNMENT_LEFT,-1,18,glow)
func home_text(u):
	if not world.towns.has(u.home):
		return "Ищет место для поселения"
	var id=world.owner[u.home]
	return (world.states[id].title if id else "Нейтральный город")+"  "+str(world.pos(u.home))
func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and not waiting and started:
		if body:leave_body()
		elif dialog:close()
		elif tool>=0:activate(-1)
		else:world_menu()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		gestures.clear(self)
		if body and body.pad:body.pad.reset()
		spawning=false
		if body:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func pick_person(at):
	var closest=null
	var distance=31.0 if phone and zoom>=11 else 0.0
	for j in range(hit_people.size()-1,-1,-1):
		var pair=hit_people[j]
		if pair[0].has_point(at) and world.census.active.has(pair[1].id):return pair[1]
		if distance>0 and pair[0].get_center().distance_to(at)<distance and world.census.active.has(pair[1].id):
			distance=pair[0].get_center().distance_to(at);closest=pair[1]
	return closest
func total_population():
	var n=world.people.pending(world)
	for i in world.towns:n+=world.towns[i]
	return n
func show_person(u):
	var a=world.census.country(world,u)
	var v=popup(u.name)
	label(v,world.census.role(world,u)+"   •   "+str((world.day-u.born)/360)+" лет   •   №"+str(u.id),18,"ffcf77")
	label(v,home_text(u))
	label(v,"Положение   "+str(world.pos(u.cell)))
	button(v,"Играть от первого лица",enter_body.bind(u),true,hud.icons.get_icon("aim",24,"7effe5")).custom_minimum_size.y=72 if phone else 46
	label(v,"Джойстик слева, обзор справа. Для бега сдвиньте джойстик до края." if phone else "WASD — идти     Мышь — смотреть     Esc — на карту",14)
	button(v,"Показать на карте",func():
		world.census.embody(world,u)
		center=Vector2(world.pos(u.cell))+Vector2.ONE/2;zoom=48
		if a:selected=a
		activate(-1))
	if a:
		if world.states[a].ruler!=u.id:
			button(v,"Назначить правителем  •  "+world.states[a].title,func():
				checkpoint();world.census.appoint(world,a,u);selected=a;rebuild();show_person(u))
		else:
			button(v,"Управлять государством",func():selected=a;rebuild();country(false))
	button(v,"Все жители",people_list)
func resident_list():
	var list=ItemList.new()
	if phone:
		list.add_theme_font_size_override("font_size",23)
		list.add_theme_constant_override("v_separation",26)
		list.add_theme_constant_override("line_separation",10)
	return list
func people_list(filter_id=0,page=0):
	world.census.sync(world)
	var v=popup(world.states[filter_id].title if filter_id else "Жители мира")
	var count=0
	var slice=[]
	var limit=60
	for u in world.people.units:
		if not world.towns.has(u.home) and not filter_id:
			if count>=page*limit and slice.size()<limit:slice.append(u)
			count+=1
	for i in world.towns:
		if filter_id and world.owner[i]!=filter_id:continue
		var ids=world.census.rolls[i]
		for j in range(maxi(0,page*limit-count),mini(ids.size(),(page+1)*limit-count)):
			slice.append(world.census.identity(ids[j],i))
		count+=ids.size()
	var list=resident_list()
	v.add_child(list);list.custom_minimum_size=Vector2(610,339)
	for u in slice:
		list.add_item(u.name+"    •    "+world.census.role(world,u)+"    •    "+home_text(u))
	list.item_selected.connect(func(k):show_person(slice[k]))
	var r=row(v)
	button(r,"Назад",people_list.bind(filter_id,page-1)).disabled=page==0
	spacer(r);label(r,"Всего %d   •   Страница %d из %d"%[count,page+1,maxi(1,ceili(float(count)/limit))]);spacer(r)
	button(r,"Далее",people_list.bind(filter_id,page+1)).disabled=(page+1)*limit>=count
	button(v,"Создать человека",start_people,true)
func enter_body(u):
	if body:return
	gestures.clear(self);close();spawning=false;dragging=false
	world.census.embody(world,u)
	if not world.people.rescue(world,u):
		notice("Здесь нет проходимой земли");return
	tool=-1
	layer.hide();hud.hide();tip.hide();status.hide()
	body=preload("res://first_person.gd").new()
	add_child(body);body.start(self,u)
	queue_redraw()
func leave_body():
	if not body:return
	var u=body.hero
	body.restore_video()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	world.people.controlled=0
	body.overlay.hide();body.cam.current=false;body.hide();body.queue_free();body=null
	center=Vector2(world.pos(u.cell))+Vector2.ONE/2
	zoom=maxf(zoom,32)
	pointer=focus_point
	hud.show();sync();rebuild();queue_redraw()
	notice(u.name+"   •   "+str(world.pos(u.cell)))

func store_quality():
	var config=ConfigFile.new()
	config.set_value("video","quality",quality)
	config.set_value("video","look",sensitivity)
	config.save("user://touch.cfg")
func cycle_quality():
	quality=(quality+1)%3;store_quality()
	if body:body.apply_quality();body.rebuild()
func phone_state():
	if selected:country(false)
	else:pick_country()
func phone_speed():
	speed={0:1,1:2,2:4,4:8}.get(speed,1);rebuild()
func phone_tab(i):
	match i:
		0:activate(-1)
		1:tools_menu()
		2:city_menu()
		3:activate(40)
		4:pick_country()
		5:border_menu()
		6:diplomacy()
		7:restore(undo,redo)
func phone_tools():
	if tool==48:city_menu()
	elif tool in [41,42]:border_menu()
	elif tool in range(20,41):city_menu()
	else:tools_menu()
func phone_radius():
	if tool==48:
		spawn_count={1:5,5:20,20:1}.get(spawn_count,1)
		rebuild()
	else:brush_menu()
