extends Node3D
# The terrain and residents are the same cells and records as on the strategic map.
const STEP=5.0
const R=14
var g
var w
var hero
var cam=Camera3D.new()
var hand=Node3D.new()
var town=MultiMeshInstance3D.new()
var actors=MultiMeshInstance3D.new()
var geometry=[]
var palette=[]
var focus=Vector2i.ZERO
var eye=Vector2.ZERO
var yaw=0.0
var pitch=-0.08
var stride=0.0
var rise=0.0
var lift=0.0
var clock=0.0
var overlay=CanvasLayer.new()
var heading
var compass
var hint
var target
var sunlight=DirectionalLight3D.new()
var actors_time=0.0
var pad
var radius=R
var detail=R
var actor_limit=10000
var saved_scale=1.0
var saved_fps=0
var full_material
var fast_material
var frame_time=0.0
var frame_count=0
var ceiling=1.0
var floor_scale=0.55
func start(game,u):
	g=game;w=g.world;hero=u
	saved_scale=get_viewport().scaling_3d_scale;saved_fps=Engine.max_fps
	w.people.controlled=u.id
	focus=w.pos(u.cell)
	eye=(Vector2(focus)+Vector2.ONE*0.5)*STEP
	add_child(cam);cam.current=true;cam.fov=74;cam.near=0.05;cam.far=175
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("287dc7");sky.sky_horizon_color=Color("c2e8ed")
	sky.ground_horizon_color=Color("c2e8ed");sky.ground_bottom_color=Color("709ca8")
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d7e6ff");env.ambient_light_energy=0.49
	env.fog_enabled=true;env.fog_light_color=Color("c0e6ff");env.fog_density=0.010
	env.fog_sky_affect=0.24
	cam.environment=env
	sunlight.rotation_degrees=Vector3(-49,-38,0)
	sunlight.light_color=Color("fff1cd");sunlight.light_energy=0.69
	sunlight.shadow_enabled=true;sunlight.directional_shadow_max_distance=46
	sunlight.shadow_bias=0.11;sunlight.shadow_normal_bias=1.25
	add_child(sunlight)
	for group in [town,actors]:
		add_child(group)
		group.multimesh=MultiMesh.new()
		group.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		group.multimesh.use_colors=true
		var mesh=BoxMesh.new()
		var material=ShaderMaterial.new()
		material.shader=Shader.new()
		material.shader.code="""shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
varying vec3 wp;
float grain(vec3 p){
    p=fract(p*vec3(0.1031,0.1030,0.0973));
    p+=dot(p,p.yxz+33.33);
    return fract((p.x+p.y)*p.z);
}
void vertex(){
    wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
    float fine=grain(floor(wp*8.0));
    float broad=grain(floor(wp*2.0));
    float fade=1.0-smoothstep(9.0,32.0,length(VERTEX));
    ALBEDO=COLOR.rgb*(0.86+fade*(0.14*(fine-0.5)+0.10*(broad-0.5)));
}"""
		mesh.material=material;group.multimesh.mesh=mesh
		full_material=material
	fast_material=StandardMaterial3D.new()
	fast_material.vertex_color_use_as_albedo=true
	fast_material.shading_mode=BaseMaterial3D.SHADING_MODE_PER_VERTEX
	fast_material.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	apply_quality()
	cam.add_child(hand)
	var id=w.census.country(w,hero)
	var fabric=w.states[id].color if id else Color("d7943a")
	var trim=Color("ffca35") if id and w.states[id].ruler==hero.id else Color("713f27")
	var skin=Color(["ffe0af","efb581","be7952"][hero.id%3])
	sleeve(Vector3(0,0,0.075),Vector3(0.15,0.15,0.29),fabric)
	sleeve(Vector3(0,0,-0.07),Vector3(0.16,0.16,0.065),trim)
	sleeve(Vector3(0,0,-0.168),Vector3(0.135,0.145,0.142),skin)
	sleeve(Vector3(-0.061,0.026,-0.16),Vector3(0.052,0.072,0.085),skin.darkened(0.1))
	add_child(overlay);overlay.layer=5
	var card=g.panel(overlay);card.position=Vector2(20,18)
	var details=VBoxContainer.new();card.add_child(details)
	heading=g.label(details,"",20,"ffdc89")
	compass=g.label(details,"",15)
	var help=g.panel(overlay)
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	help.grow_horizontal=Control.GROW_DIRECTION_BOTH;help.grow_vertical=Control.GROW_DIRECTION_BEGIN
	help.offset_top=-57;help.offset_bottom=-20
	hint=g.label(help,"",16)
	var cross=g.label(overlay,"+",22,"fff7cf")
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	if g.phone:
		help.hide();card.position=Vector2(31,24)
		heading.add_theme_font_size_override("font_size",26)
		compass.add_theme_font_size_override("font_size",21)
		pad=preload("res://touch_pad.gd").new()
		overlay.add_child(pad);pad.setup(self)
	else:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if blocked(eye):
		for d in [Vector2(0,1.98),Vector2(1.98,0),Vector2(-1.98,0),Vector2(0,-1.98)]:
			if not blocked(eye+d):eye+=d;break
	var best=-1
	for j in 16:
		var direction=Vector2.UP.rotated(j*TAU/16)
		var score=0
		for k in 22:
			if blocked(eye+direction*(k+1)*0.46):break
			score+=1
		if score>best:best=score;yaw=-j*TAU/16
	if u.has("feet"):
		var saved_eye=(Vector2(focus)+u.feet)*STEP
		if not blocked(saved_eye):eye=saved_eye;yaw=u.facing
	rebuild()
	update_view(0)
func sleeve(at,dimensions,col):
	var part=MeshInstance3D.new()
	part.mesh=BoxMesh.new();part.mesh.size=dimensions
	var mat=StandardMaterial3D.new()
	mat.albedo_color=col
	part.mesh.material=mat;part.position=at
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.add_child(part)
func block(p,dimensions,col):
	geometry.append(Transform3D(Basis.from_scale(dimensions),p))
	palette.append(col if col is Color else Color(col))
func flush(group):
	var mm=group.multimesh
	if mm.instance_count<geometry.size():mm.instance_count=geometry.size()+64
	mm.visible_instance_count=geometry.size()
	for i in geometry.size():
		mm.set_instance_transform(i,geometry[i])
		mm.set_instance_color(i,palette[i])
	geometry.clear();palette.clear()
func house(p,o,c):
	var height=3.2 if o==5 else (6.2 if o==8 else 4.4)
	block(p+Vector3.UP*0.26,Vector3(3.24,0.52,3.24),"82776c")
	block(p+Vector3.UP*(height/2),Vector3(3,height,3),"f5dba2" if o!=8 else "aaa99a")
	for x in [-1.46,1.46]:
		for z in [-1.46,1.46]:
			block(p+Vector3(x,height/2,z),Vector3(0.22,height,0.22),"674238")
	for side in [-1,1]:
		block(p+Vector3(0,1,side*1.51),Vector3(0.88,2,0.1),"683c26")
		for edge in [-1,1]:
			block(p+Vector3(0.49*edge,1.01,side*1.56),Vector3(0.11,2.1,0.13),"482c22")
		block(p+Vector3(0,2.07,side*1.56),Vector3(1.12,0.16,0.14),"503025")
		block(p+Vector3(0,0.11,side*1.65),Vector3(1.24,0.22,0.39),"92806c")
		block(p+Vector3(0.25,0.93,side*1.59),Vector3(0.1,0.12,0.1),"f0b142")
		for x in [-0.92,0.92]:
			block(p+Vector3(x,1.6,side*1.52),Vector3(0.63,0.93,0.1),"543d37")
			block(p+Vector3(x,1.63,side*1.59),Vector3(0.45,0.66,0.06),"ffc75e")
			block(p+Vector3(side*1.51,1.56,x),Vector3(0.12,1,0.66),"493837")
			block(p+Vector3(side*1.59,1.56,x),Vector3(0.06,0.76,0.46),"ffe39a")
			block(p+Vector3(x,1.63,side*1.63),Vector3(0.06,0.75,0.04),"683a23")
			block(p+Vector3(x,1.60,side*1.63),Vector3(0.49,0.06,0.04),"683a23")
			block(p+Vector3(x,1.12,side*1.59),Vector3(0.79,0.11,0.26),"573222")
			block(p+Vector3(side*1.64,1.56,x),Vector3(0.05,0.78,0.06),"6a4334")
			block(p+Vector3(side*1.64,1.56,x),Vector3(0.05,0.06,0.5),"6a4334")
			block(p+Vector3(side*1.57,1.0,x),Vector3(0.25,0.14,0.89),"684135")
	block(p+Vector3.UP*(height-0.1),Vector3(3.34,0.2,3.34),"694232")
	for j in 6:
		block(p+Vector3.UP*(height+0.14+j*0.32),Vector3(3.85-0.59*j,0.35,3.74-j*0.23),c.darkened(0.24 if j==0 else j%2*0.08))
	if o==6 or o==8:
		block(p+Vector3.UP*(height+2.6),Vector3(0.09,2.5,0.09),"755038")
		block(p+Vector3(0.64,height+3.29,0),Vector3(1.28,0.79,0.07),c)
		block(p+Vector3(0.64,height+3.29,0),Vector3(0.27,0.28,0.09),"ffde72")
	else:block(p+Vector3(0.95,height+1.16,-0.86),Vector3(0.48,2.1,0.54),"964731")
func rebuild():
	focus=w.pos(hero.cell)
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var p=Vector3(x*STEP,0,y*STEP)
			var i=w.idx(focus+Vector2i(x,y))
			if i<0:
				block(p-Vector3.UP*0.68,Vector3(5,0.7,5),"1d6a9c");continue
			var t=w.land[i];var o=w.obj[i]
			var ground=Color(w.COLORS[t]).darkened((i*53+i/w.w*3)%7*0.011)
			if o==9:ground=Color("c99459")
			block(p-Vector3.UP*(0.83 if t<5 else 0.5),Vector3(5,1,5),ground)
			if t<5:
				if o==10:
					for j in 8:block(p+Vector3(0,-0.11,j*0.625-2.19),Vector3(5,0.26,0.59),"ad7949")
				elif i%3==0:block(p+Vector3(0,-0.32,0),Vector3(1.57,0.025,0.11),"8edada")
				continue
			if t==10:
				for j in 8:
					block(p+Vector3.UP*(j*1.3+0.65),Vector3(5-j*0.58,1.32,5-j*0.58),"ebf5ed" if j>4 else "807e77")
				continue
			var col=w.states[w.owner[i]].color if w.owner[i] else Color("c75234")
			if g.phone and maxi(absi(x),absi(y))>detail:
				match o:
					1,2:
						block(p+Vector3.UP*1.4,Vector3(0.65,2.8,0.65),"784627")
						block(p+Vector3.UP*3.8,Vector3(3.55,3.1,3.55),"24704b" if o==2 else "51912e")
					5,6,8,11,12:
						var height=3.2 if o==5 else (6.2 if o==8 else 4.4)
						block(p+Vector3.UP*height/2,Vector3(3,height,3),"f5dba2")
						block(p+Vector3.UP*(height+0.42),Vector3(3.75,0.9,3.75),col)
						block(p+Vector3.UP*(height+1.32),Vector3(2.28,0.92,3),col)
					7:block(p+Vector3.UP*0.31,Vector3(4.5,0.62,4.5),"e3aa3b")
				continue
			match o:
				1,2:
					var top=3.72+i%5*0.32
					block(p+Vector3.UP*1.48,Vector3(0.62,3,0.62),"724321")
					for j in 4:
						var width=(4.1 if o==2 else 3.8)-j*(0.96 if o==2 else 0.67)
						var leaf=Color("1e6a49" if o==2 else "48942d").lightened(j*0.055)
						block(p+Vector3.UP*(top+j*0.74-0.76),Vector3(width,1.05,width),leaf)
						if o==1 and j<2:
							for sign_x in [-1,1]:
								block(p+Vector3(sign_x*width*0.39,top+j*0.95-0.45,sign_x*width*0.38),Vector3(1.34,1.65,1.38),leaf.darkened(0.09))
				3,4:
					block(p+Vector3.UP*0.38,Vector3(1.5,0.76,1.1),"79817b" if o==3 else "448442")
					block(p+Vector3.UP*0.87,Vector3(0.91,0.38,0.72),"a3a99c" if o==3 else "77b245")
				5,6,8,11,12:house(p,o,col)
				7:
					block(p+Vector3.UP*0.03,Vector3(4.6,0.1,4.6),"976336")
					for j in 6:
						block(p+Vector3(j*0.72-1.8,0.36,0),Vector3(0.44,0.66,4.34),"e3aa3b" if j%2 else "efd05a")
				_:
					if abs(x)<9 and abs(y)<9 and (not g.phone or g.quality>0):
						for j in 4:
							var dx=fposmod(i*0.83+j*3.7,4.5)-2.25
							var dz=fposmod(i*0.37+j*1.3,4.5)-2.25
							block(p+Vector3(dx,0.03,dz),Vector3(0.23,0.07,0.17),ground.lightened(0.16))
							if t in [7,8,14] and j==1:
								block(p+Vector3(dx,0.16,dz),Vector3(0.08,0.32,0.08),"598e34")
								block(p+Vector3(dx,0.35,dz),Vector3(0.18,0.16,0.18),"fff4ac" if i%2 else "f28c62")
	for i in (10 if g.phone else 35):
		var p=Vector3(sin(i*51.7)*67,21+i%6,cos(i*51.7)*67)
		block(p,Vector3(6+i%7,1.5,6),"f5fcff")
		block(p+Vector3(2,1,0),Vector3(4,1.7,5),"f5fcff")
	flush(town)
func blocked(v):
	var cell=Vector2i((v/STEP).floor())
	var i=w.idx(cell)
	if not w.people.passable(w,i):return true
	var d=(v-(Vector2(cell)+Vector2.ONE/2)*STEP).abs()
	var r=0.0
	match w.obj[i]:
		5,6,8,11,12:r=1.78
		1,2:r=0.52
		3,4:r=0.86
	return d.x<r and d.y<r
func move(delta):
	for step in ceili(delta.length()/0.2):
		var part=delta/ceili(delta.length()/0.2)
		if not blocked(eye+Vector2(part.x,0)):eye.x+=part.x
		if not blocked(eye+Vector2(0,part.y)):eye.y+=part.y
	hero.cell=w.idx(Vector2i((eye/STEP).floor()));hero.prev=hero.cell
	if w.pos(hero.cell).distance_squared_to(focus)>=(9 if g.phone else 16):rebuild()
func residents():
	target=null
	var best=6.5
	var drawn=0
	for u in w.people.units:
		if u.id==hero.id:continue
		var offset=w.pos(u.cell)-focus
		if offset.length_squared()>mini(121,radius*radius):continue
		if g.phone and offset.length_squared()>16 and drawn>=actor_limit:continue
		drawn+=1
		var q=Vector2(w.pos(u.prev)-focus).lerp(Vector2(offset),smoothstep(0,0.78,g.accum))*STEP
		q+=Vector2(sin(u.id*2.4),cos(u.id*1.8))*1.08
		if w.obj[u.cell] in [5,6,8,11,12]:q.y=offset.y*STEP+1.97
		var p=Vector3(q.x,0,q.y)
		var id=w.census.country(w,u)
		var c=w.states[id].color if id else Color("ec9732")
		var skin=["ffe0af","f2b77f","b87a4d"][u.id%3]
		var hair=["462a22","a2542a","362b37","c7892c"][u.id%4]
		var swing=sin(clock*10)*0.13 if u.prev!=u.cell else 0
		for side in [-1,1]:
			block(p+Vector3(0.14*side,0.32,side*swing),Vector3(0.22,0.64,0.27),"323046")
			block(p+Vector3(0.35*side,0.92,-side*swing),Vector3(0.18,0.58,0.24),skin)
		block(p+Vector3.UP*0.94,Vector3(0.58,0.7,0.38),c)
		block(p+Vector3.UP*0.7,Vector3(0.61,0.11,0.4),"69422e")
		block(p+Vector3.UP*1.53,Vector3(0.5,0.51,0.5),skin)
		block(p+Vector3.UP*1.78,Vector3(0.54,0.21,0.55),hair)
		for side in [-1,1]:
			block(p+Vector3(0.12*side,1.55,0.25),Vector3(0.065,0.08,0.03),"281920")
		if id and w.states[id].ruler==u.id:block(p+Vector3.UP*1.92,Vector3(0.57,0.2,0.57),"ffd43a")
		var to=p+Vector3.UP*1.4-cam.position
		if to.length()<best and to.normalized().dot(-cam.global_basis.z)>0.87:
			best=to.length();target=u
	flush(actors)
func update_view(dt):
	clock+=dt
	var direction=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	direction+=Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
	if blocked(eye):
		for d in [Vector2(0,1.98),Vector2(1.98,0),Vector2(-1.98,0),Vector2(0,-1.98)]:
			var edge=(Vector2(w.pos(hero.cell))+Vector2.ONE*0.5)*STEP+d
			if not blocked(edge):eye=edge;break
	if pad:direction+=pad.axis
	var delta=direction.limit_length().rotated(-yaw)*minf(dt,0.1)*(7.4 if Input.is_key_pressed(KEY_SHIFT) or (pad and pad.axis.length()>0.9) else 4.2)
	move(delta);stride+=delta.length()*2.4
	lift-=dt*13;rise=maxf(0,rise+lift*dt)
	if rise==0:lift=0
	hero["feet"]=eye/STEP-Vector2(w.pos(hero.cell));hero["facing"]=yaw
	var local=eye-(Vector2(focus)+Vector2.ONE/2)*STEP
	cam.position=Vector3(local.x,1.6+rise+sin(stride)*0.038,local.y)
	cam.rotation=Vector3(pitch,yaw,0)
	hand.position=Vector3(0.46+0.013*sin(stride*0.5),-0.37+0.016*cos(stride)+0.005*sin(clock*2),-0.40)
	hand.rotation=Vector3(0.37,0.38,-0.17)
	actors_time-=dt
	if actors_time<=0:residents();actors_time=([0.10,0.066,0.05][g.quality] if pad else 0.04)
	if pad:tune(dt)
	var a=w.owner[hero.cell]
	heading.text=hero.name+"   •   "+w.census.role(w,hero)
	var compass_dir=["С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ"][posmod(roundi(-yaw*4/PI),8)]
	compass.text=compass_dir+"   "+str(w.pos(hero.cell))+"     "+(w.states[a].title if a else "Свободные земли")+"   •   "+w.LAND[w.land[hero.cell]]
	hint.text=("E   "+target.name+"       " if target else "")+"WASD   Идти      Shift   Бег      Пробел   Прыжок      Esc   На карту"
func handle(e):
	if pad and (e is InputEventScreenTouch or e is InputEventScreenDrag):
		pad.handle(e);get_viewport().set_input_as_handled();return
	if pad and e is InputEventMouse:return
	if e is InputEventMouseMotion and clock>0.20 and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		yaw-=e.relative.x*0.0026;pitch=clampf(pitch-e.relative.y*0.0026,-1.32,1.32)
	if e is InputEventMouseButton and e.pressed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:g.leave_body()
			KEY_SPACE:if rise==0:lift=5.1
			KEY_E:
				if target:
					var next=target
					g.leave_body();g.show_person(next)
			KEY_F5:g.save_game()
			KEY_F11:g.fullscreen()

func apply_quality():
	if not g.phone:return
	var q=g.quality
	radius=[7,9,12][q];detail=[2,4,7][q];actor_limit=[12,24,48][q]
	sunlight.shadow_enabled=q==2
	sunlight.directional_shadow_max_distance=23
	cam.far=radius*STEP*1.65
	cam.environment.fog_density=[0.041,0.027,0.016][q]
	for group in [town,actors]:
		group.multimesh.mesh.material=full_material if q==2 else fast_material
	Engine.max_fps=30 if q==0 else 60
	var native_h=maxf(1,DisplayServer.window_get_size().y)
	ceiling=clampf([600.0,800.0,1080.0][q]/native_h,0.50,[0.67,0.84,1.0][q])
	floor_scale=maxf(0.4,ceiling*0.68)
	get_viewport().scaling_3d_scale=ceiling
	frame_count=0;frame_time=0
func tune(dt):
	frame_time+=dt;frame_count+=1
	if frame_time<2.5:return
	var fps=frame_count/frame_time
	var viewport=get_viewport()
	if fps<27:viewport.scaling_3d_scale=maxf(floor_scale,viewport.scaling_3d_scale-0.1)
	elif fps>48:viewport.scaling_3d_scale=minf(ceiling,viewport.scaling_3d_scale+0.04)
	frame_count=0;frame_time=0
func restore_video():
	if not g.phone:return
	get_viewport().scaling_3d_scale=saved_scale
	Engine.max_fps=saved_fps

