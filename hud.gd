extends Control
const Icons=preload("res://icons.gd")
const GOLD="ffdb76"
const INK="fff3df"
const CYAN="45f5e8"
const RED="ff8581"
var icons=Icons.new()
var g
var w
var h
var serif=SystemFont.new()
var normal=SystemFont.new()
var date_label
var people
var stats=[]
var mini
var frame
var collapsed=false
var dirty=true
var timer=0.0
var area=0
var dragging_map=false
var mini_rect=Rect2()
var cards=[]
var last_tech=0
var last_wars=0
var revision=0
func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	serif.font_names=["Georgia","Times New Roman","Liberation Serif"]
	serif.font_weight=700
	normal.font_names=["Segoe UI","Arial"]
	normal.font_weight=600
func resize_hud():
	var factor=minf(g.screen.x/1672,g.screen.y/940)
	if g.phone:factor=minf(g.screen.x/1152,g.screen.y/670)
	scale=Vector2.ONE*factor
	size=g.screen/factor
	w=size.x;h=size.y
	if g.world.land.size():build()
func blocked(p):
	for c in cards:
		if is_instance_valid(c) and c.get_global_rect().has_point(p):return true
	return false
func style(bg,edge="",radius=6):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(bg)
	s.set_corner_radius_all(radius)
	if edge!="":
		s.set_border_width_all(1);s.border_color=Color(edge)
	return s
func place(parent,c,x,y,a,b):
	parent.add_child(c)
	c.position=Vector2(x,y);c.size=Vector2(a,b)
	c.mouse_filter=MOUSE_FILTER_IGNORE
	return c
func plate(x,y,a,b,bg="142131fc"):
	var c=place(self,Panel.new(),x,y,a,b)
	var s=style(bg,"788faa",8)
	s.shadow_color=Color("030b16ac");s.shadow_size=5
	c.add_theme_stylebox_override("panel",s)
	c.mouse_filter=MOUSE_FILTER_STOP
	cards.append(c)
	return c
func txt(parent,s,x,y,a,b,sz=20,color=INK,title=false,align=0):
	var l=Label.new()
	l.clip_text=true;l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_override("font",serif if title else normal)
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",Color(color))
	l.add_theme_color_override("font_shadow_color",Color("020915"))
	l.add_theme_constant_override("shadow_offset_y",1)
	l.horizontal_alignment=align;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.text=s
	return place(parent,l,x,y,a,b)
func icon(p,k,x,y,n,color=INK):
	var a=TextureRect.new()
	a.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	a.texture=icons.get_icon(k,n,color)
	return place(p,a,x,y,n,n)
func rule(p,x,y,a,b=1):
	var line=ColorRect.new();line.color=Color("60758f")
	place(p,line,x,y,a,b)
func btn(p,x,y,a,b,s,fn,k="",n=25,col=INK,sz=20,on=false,flat=false):
	var c=place(p,Button.new(),x,y,a,b)
	c.mouse_filter=MOUSE_FILTER_STOP;c.focus_mode=FOCUS_NONE
	c.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	c.add_theme_font_override("font",normal)
	c.add_theme_font_size_override("font_size",sz)
	c.add_theme_constant_override("h_separation",12)
	c.add_theme_color_override("font_color",Color(col))
	c.add_theme_color_override("font_hover_color",Color.WHITE)
	c.add_theme_stylebox_override("normal",style("0e464e","14f4ed") if on else (style("00000000") if flat else style("1c293b","788faa")))
	c.add_theme_stylebox_override("hover",style("294559","88efed"))
	c.add_theme_stylebox_override("pressed",style("076069","18f9dd"))
	c.add_theme_stylebox_override("disabled",style("152333","42566d"))
	if k:
		c.icon=icons.get_icon(k,n,col)
		if s.is_empty():c.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		else:
			var tw=normal.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
			var pad=maxf(0,floorf((a-n-tw-14)/2))
			if k=="link":pad=2
			for state in ["normal","hover","pressed","disabled"]:
				var skin=c.get_theme_stylebox(state)
				skin.content_margin_left=pad;skin.content_margin_right=pad
	if s.ends_with("▾") or s.ends_with("▴"):
		var arrow=icon(c,"chevron",a-24,(b-16)/2,16,col)
		if s.length()==1:arrow.position.x=(a-16)/2
		if s.ends_with("▴"):arrow.flip_v=true
		s=s.left(-1)
	c.text=s;c.pressed.connect(fn)
	return c
func build():
	last_tech=g.world.states[g.selected].tech if g.world.states.has(g.selected) else 0
	last_wars=g.world.wars.size();revision=g.world.census.revision
	for c in get_children():remove_child(c);c.queue_free()
	cards.clear();stats.clear();dirty=true
	if g.phone:
		phone_bar();return
	var t=plate(0,0,w,43,"192536")
	g.top=t
	var name_btn=btn(t,10,1,276,40,"",g.world_menu,"",25,INK,20,false,true)
	icon(name_btn,"star",12,1,38)
	txt(name_btn,"GODWORLD",70,0,204,39,28,INK,true)
	name_btn.tooltip_text="Миры, сохранения и журнал"
	var cx=w/2
	for x in [302,cx-104,cx+229]:rule(t,x,9,2,21)
	var date_btn=btn(t,cx-342,2,223,38,"",g.journal,"",1,INK,20,false,true)
	icon(date_btn,"calendar",14,5,26)
	date_label=txt(date_btn,"",53,0,170,36,21)
	for j in 5:
		var v=[0,1,2,4,8][j]
		btn(t,cx-81+j*52,5,43,29,"×"+str(v) if j>1 else "",func():g.speed=v;build(),["pause","play","","",""][j],20,CYAN if g.speed==v else INK,18,g.speed==v)
	icon(t,"people",cx+281,5,28)
	people=txt(t,"",cx+319,1,299,38,21)
	btn(t,w-153,5,34,29,"?",g.help_menu,"",1,INK,20).tooltip_text="Помощь"
	btn(t,w-102,5,37,29,"",g.settings,"gear",22).tooltip_text="Настройки"
	btn(t,w-47,5,38,29,"",g.exit_menu,"exit",22).tooltip_text="Выход"
	var rail=plate(0,45,94,590)
	for j in 6:
		var y=22+j*94
		var b=btn(rail,5,y,84,86,"",g.section.bind(j),"",1,INK,19,g.category==j,true)
		icon(b,["globe","mount","people","flag","war","border"][j],20,10,44,[CYAN,"92c27d","ffcf99",GOLD,RED,INK][j])
		txt(b,["Мир","Природа","Люди","Страны","Войны","Границы"][j],0,53,84,28,17,"ffffff",false,1)
		if j>0:rule(rail,8,y-5,78)
	sidebar()
	toolbar()
	refresh(1)
func flag(p,x,y,a,b,id):
	var c=place(p,Panel.new(),x,y,a,b)
	var col=g.world.states[id].color
	c.add_theme_stylebox_override("panel",style(col.darkened(0.55).to_html(false),GOLD if b>40 else "c3cadd",2))
	icon(c,"star",(a-b*0.78)/2,b*0.11,int(b*0.78),GOLD)
	if b>40:
		for side in [0,1]:
			for i in 6:
				var leaf=place(c,ColorRect.new(),a/2+(1 if side else -1)*(42+9*sin(i*0.57)),14+i*8,4,11)
				leaf.color=Color(GOLD)
				leaf.rotation=(1 if side else -1)*(0.72-i*0.29)
func sidebar():
	var id=g.selected
	var s=g.world.states.get(id)
	var panel=plate(w-341,51,337,48 if collapsed else 588)
	icon(panel,"crown",14,9,28,GOLD)
	var heading=btn(panel,49,2,246,37,"",g.pick_country,"",1,INK,18,false,true)
	txt(heading,s.title if s else "Государства",7,0,234,36,25,"ffdf94",true)
	heading.tooltip_text="Выбрать страну"
	btn(panel,298,4,31,32,"▾" if collapsed else "▴",func():collapsed=not collapsed;build(),"",1,"a2b3c8",21,false,true)
	if not collapsed:
		rule(panel,13,39,311)
		if s:
			flag(panel,14,55,143,71,id)
			var edit=btn(panel,166,53,163,75,"",g.country.bind(false),"",1,INK,18,false,true)
			txt(edit,g.world.census.FORMS[s.form],6,0,156,25,17,GOLD,true)
			if s.ruler:
				var u=g.world.census.active[s.ruler]
				txt(edit,g.world.census.role(g.world,u),6,25,156,22,15)
				txt(edit,u.name,6,47,155,25,16,INK,true)
				edit.tooltip_text=g.world.census.title(g.world,id)+"  •  Управление страной"
			else:txt(edit,"Нет правителя",6,31,155,28,16)
			for i in 6:
				var y=139+i*30
				rule(panel,14,y,309)
				icon(panel,["people","city","border","gold","graph","war"][i],16,y+5,21)
				txt(panel,["Население","Города","Площадь","Казна","Развитие","Армия"][i],52,y,140,30,17)
				stats.append(txt(panel,"",189,y,133,30,17,"ffffff",false,2))
			for i in 7:
				var bar=place(panel,Panel.new(),196+i*18,269,15,10)
				bar.add_theme_stylebox_override("panel",style("22d7ce","91fff1",2) if i<s.tech else style("314052","647181",2))
			rule(panel,14,331,309)
			btn(panel,12,334,312,35,"Дипломатия",g.diplomacy,"link",25,INK,20,false,true).alignment=HORIZONTAL_ALIGNMENT_LEFT
			var others=[]
			if g.target and g.target!=id and g.world.states.has(g.target):others.append(g.target)
			for k in g.world.states:
				if k!=id and k not in others:others.append(k)
				if others.size()==2:break
			for i in others.size():
				var k=others[i]
				var y=370+i*40
				var row=btn(panel,13,y,310,40,"",g.diplomacy.bind(k),"",1,INK,18,false,true)
				flag(row,2,8,40,25,k)
				txt(row,g.world.states[k].title,51,0,129,39,17)
				var v=g.world.relations.get(g.world.pair(id,k),0)
				txt(row,{-100:"Война",0:"Нейтралитет",50:"Торговля",100:"Союз"}.get(v,str(v)),175,0,134,39,17,RED if v<0 else (CYAN if v>0 else INK),false,2)
				rule(panel,13,y,310)
			if others.is_empty():txt(panel,"Нет других государств",18,379,304,40,17)
			rule(panel,13,450,310)
			var war=btn(panel,14,470,309,46,"Объявить войну",g.diplomacy.bind(0,true),"war",33,RED,22)
			war.get_theme_stylebox("normal").bg_color=Color("372632");war.get_theme_stylebox("normal").border_color=Color(RED)
			var transfer=btn(panel,14,527,309,44,"Передать земли",g.transfer_menu,"flag",29,GOLD,21)
			transfer.get_theme_stylebox("normal").bg_color=Color("34302a");transfer.get_theme_stylebox("normal").border_color=Color(GOLD)
		else:
			txt(panel,"Свободные земли",20,62,300,50,22)
			btn(panel,15,128,306,48,"Создать страну",g.country.bind(true),"flag",28,GOLD)
			btn(panel,15,192,306,48,"Выбрать страну",g.pick_country)
	var map_panel=plate(w-341,h-290,337,189)
	mini=place(map_panel,TextureRect.new(),12,10,262,167)
	mini.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mini.texture_filter=TEXTURE_FILTER_NEAREST
	mini.mouse_filter=MOUSE_FILTER_STOP
	mini.gui_input.connect(mini_input)
	mini.mouse_default_cursor_shape=CURSOR_CROSS
	mini.clip_contents=true
	frame=place(mini,Panel.new(),0,0,1,1)
	frame.add_theme_stylebox_override("panel",style("ffffff09","ffffff",0))
	for j in 3:
		btn(map_panel,286,29+44*j,36,36,["+","−",""][j],g.map_zoom.bind(j),"aim" if j==2 else "",25,INK,29)
func mini_input(e):
	if e is InputEventMouseButton and e.button_index==1:dragging_map=e.pressed
	if dragging_map and (e is InputEventMouseMotion or e is InputEventMouseButton):
		g.center=(e.position/mini.size).clamp(Vector2.ZERO,Vector2.ONE)*Vector2(g.world.w,g.world.h)
func overview():
	var dims=Vector2(g.world.w,g.world.h)
	var res=(dims*minf(262/dims.x,167/dims.y)).round()
	mini.position=(Vector2(286,187)-res)/2
	mini.size=res
	var im=Image.create(int(res.x),int(res.y),false,Image.FORMAT_RGBA8)
	var colors={0:Color("84a55b")}
	for id in g.world.states:colors[id]=g.world.states[id].color
	for y in int(res.y):
		var base=int(y*dims.y/res.y)*g.world.w
		for x in int(res.x):
			var i=base+int(x*dims.x/res.x)
			if g.world.land[i]>=5:im.set_pixel(x,y,colors[g.world.owner[i]])
			elif g.world.land[i]>=2:im.set_pixel(x,y,Color("397387"))
	mini.texture=ImageTexture.create_from_image(im)
	area=g.world.owner.count(g.selected) if g.selected else 0
func number(n):
	var s=str(n)
	for i in range(s.length()-3,0,-3):s=s.insert(i," ")
	return s
func refresh(dt):
	if g.selected and not g.world.states.has(g.selected):g.selected=0;build();return
	if revision!=g.world.census.revision or last_wars!=g.world.wars.size() or (g.selected and last_tech!=g.world.states[g.selected].tech):
		build();return
	timer+=dt
	if g.phone:
		if timer>=0.3:phone_numbers();timer=0
		return
	if dirty and timer>=0.25:
		dirty=false;timer=0;overview()
	var dim=Vector2(g.world.w,g.world.h)
	var visible_size=(g.screen-Vector2(442,132)*scale)/g.zoom
	frame.size=(visible_size/dim*mini.size).max(Vector2(4,4))
	frame.position=g.center/dim*mini.size-frame.size/2
	if frame.size.x>=mini.size.x and frame.size.y>=mini.size.y:
		frame.position=Vector2.ZERO;frame.size=mini.size
	var d=g.world.day
	date_label.text="%d %s %d г."%[d%30+1,["янв.","февр.","марта","апр.","мая","июня","июля","авг.","сент.","окт.","нояб.","дек."][d/30%12],d/360+1]
	var pop=g.world.people.pending(g.world);var local=0;var cities=0
	for i in g.world.towns:
		pop+=g.world.towns[i]
		if g.world.owner[i]==g.selected:local+=g.world.towns[i];cities+=1
	people.text="Население: "+number(pop)
	if stats.size():
		var s=g.world.states[g.selected]
		var values=[number(local),str(cities),number(area)+" кл.",number(s.gold),"",number(s.army)]
		for j in 6:stats[j].text=values[j]

func toolbar():
	var p=plate(0,h-84,w,76,"192536")
	g.bottom=p
	var base=(w-1672)/2
	var r=place(p,Control.new(),base,0,1672,76)
	var menu=btn(r,7,5,248,64,"",g.tools_menu,"",1,INK,18,false,true)
	icon(menu,"layers",14,13,39)
	var caption="Редактирование\nтерриторий"
	if g.tool>=0:caption="Инструменты\n"+g.tool_title(g.tool)
	if g.tool==48:caption="Создать людей\nЛКМ или зажать"
	txt(menu,caption,65,0,183,62,19)
	for x in [262,692,1088,1478]:rule(r,x,17,2,40)
	if g.tool==48:
		for j in 3:
			var count=[1,5,20][j]
			btn(r,[284,428,558][j],12,[133,118,118][j],52,"×"+str(count),func():g.spawn_count=count;build(),"people",32,"ffcf99",20,g.spawn_count==count)
	for j in (0 if g.tool==48 else 3):
		var k=[7,3,14][j]
		var b=btn(r,[284,428,558][j],12,[133,118,118][j],52,["Суша","Вода","Лес"][j],g.choose.bind(k),["land","water","forest"][j],41,INK,20,g.tool==k)
		b.tooltip_text="Нажмите повторно для выбора типа"
	var mode_name=["Кисть","Квадрат","Линия","Область","Заливка","Контур"][g.mode]
	if g.tool==48:btn(r,709,12,154,52,"Люди  ▾",g.city_menu,"people",30,CYAN,18,true)
	else:btn(r,709,12,154,52,mode_name+"  ▾",g.brush_menu,"brush",31,INK,18)
	btn(r,873,15,83,45,"Размер:",g.brush_menu,"",1,INK,17,false,true)
	for i in 3:
		var val=[0,2,6][i]
		var size_px=[16,28,34][i]
		var b=btn(r,948+i*40,17,40,42,"",func():g.radius=val;build(),"",1,INK,18,false,true)
		b.tooltip_text="Радиус "+str(val)
		var circle=place(b,Panel.new(),20-size_px/2,21-size_px/2,size_px,size_px)
		circle.add_theme_stylebox_override("panel",style("106069","22fff1",20) if g.radius==val else style("394456","bac6d6",20))
	btn(r,1107,12,171,52,"Граница   ▾",g.border_menu,"border",31,INK,20,g.political)
	btn(r,1293,12,165,52,"Город   ▾",g.city_menu,"city",34,INK,20,g.tool==40)
	g.back_button=btn(r,1500,12,160,52,"Отменить",g.restore.bind(g.undo,g.redo),"undo",32,INK,19)
	g.back_button.disabled=g.undo.is_empty()


func phone_numbers():
	var day=g.world.day
	date_label.text="%d.%02d.%d"%[day%30+1,day/30%12+1,day/360+1]
	people.text=number(g.total_population())
func phone_bar():
	var t=plate(0,0,w,78,"142131fc")
	g.top=t
	btn(t,24,6,166,66,"Мир",g.world_menu,"star",40,GOLD,26)
	icon(t,"people",216,22,34,INK)
	people=txt(t,"",260,0,131,76,24)
	date_label=txt(t,"",402,0,146,76,24)
	var state=g.world.states.get(g.selected)
	var title=state.title.left(12) if state else "Страны"
	btn(t,550,6,w-941,66,title,g.phone_state,"crown",30,GOLD,21)
	btn(t,w-375,6,78,66,"",func():g.speed=0 if g.speed else 1;build(),"pause" if g.speed else "play",32,CYAN,23,g.speed==0)
	btn(t,w-285,6,85,66,"×"+str(maxi(1,g.speed)),g.phone_speed,"",0,INK,25)
	btn(t,w-188,6,74,66,"?",g.help_menu,"",0,INK,28)
	btn(t,w-102,6,76,66,"",g.settings,"gear",32)
	var p=plate(0,h-103,w,103)
	g.bottom=p
	var width=(w-50)/8
	for i in 8:
		var tile=btn(p,25+width*i,6,width-6,89,"",g.phone_tab.bind(i),"",1,INK,20,(i==0 and g.tool<0) or (i==2 and g.tool==48) or (i==5 and g.political))
		icon(tile,["aim","mount","people","city","flag","border","war","undo"][i],(width-46)/2,6,39,[CYAN,"99d075","ffcb90",INK,GOLD,INK,RED,INK][i])
		txt(tile,["Осмотр","Природа","Люди","Город","Страны","Границы","Войны","Отмена"][i],0,47,width-6,34,21,INK,false,1)
		if i==7:
			g.back_button=tile;tile.disabled=g.undo.is_empty()
			if tile.disabled:tile.modulate=Color("ffffff80")
	var tools=plate(w-109,100,86,251,"142131e8")
	for j in 3:btn(tools,6,6+j*81,74,76,["+","−",""][j],g.map_zoom.bind(j),"aim" if j==2 else "",32,INK,36)
	if g.tool>=0:
		var actions=plate(24,h-193,465,78)
		btn(actions,6,6,195,66,g.tool_title(g.tool),g.phone_tools,"brush",27,CYAN,20,true)
		btn(actions,209,6,161,66,"×"+str(g.spawn_count) if g.tool==48 else "Радиус "+str(g.radius),g.phone_radius,"",1,INK,22)
		btn(actions,378,6,80,66,"×",g.activate.bind(-1),"",1,INK,32)
	phone_numbers()
