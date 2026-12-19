extends RefCounted
const MAPS=["Земля","Европа","Азия","Северная Америка","Южная Америка","Африка","Средневековье","Пангея","Архипелаг","Два материка","Дикая планета","Океан","Новая планета"]
const BOUNDS=[[-180,90,180,-90],[-13,72,46,34],[25,80,180,-11],[-170,84,-50,7],[-84,14,-32,-57],[-20,38,54,-36]]
const LAND=["Океан","Глубина","Море","Мель","Река","Песок","Земля","Луг","Чернозём","Камень","Горы","Снег","Пустыня","Болото","Лес"]
const OBJ=["Очистить","Дерево","Ель","Валун","Куст","Дом","Ратуша","Ферма","Башня","Дорога","Мост","Шахта","Мельница"]
const COLORS=["123764","185286","217ca9","49bdc7","399eca","f3d58d","b58a59","95bf51","659743","928881","716d70","e2f3ed","e7b967","598878","50884c"]
const NAMES=["Люмен","Ириса","Астер","Меридиан","Аурия","Ладога","Тирна","Веста","Оникс","Северин","Руна","Маяк"]
var w=256
var h=256
var land=PackedByteArray()
var obj=PackedByteArray()
var owner=PackedInt32Array()
var states={}
var towns={}
var wars={}
var relations={}
var history=[]
var day=0
var kind=12
var rng=RandomNumberGenerator.new()
var serial=0
var dirty={}
var census=preload("res://census.gd").new()
var people=preload("res://settlers.gd").new()
func pack():
	census.sync(self)
	return [w,h,land,obj,owner,states,towns,wars,relations,history,day,kind,rng.state,serial,people.pack(),census.pack()]
func unpack(a):
	w=a[0];h=a[1];land=a[2];obj=a[3];owner=a[4];states=a[5];towns=a[6];wars=a[7];relations=a[8];history=a[9];day=a[10];kind=a[11];rng.state=a[12];serial=a[13]
	people.unpack(a[14] if a.size()>14 else [[],0])
	census=preload("res://census.gd").new()
	if a.size()>15:census.unpack(a[15])
	census.sync(self)
	dirty.clear()
func log_event(s):
	history.push_front("%d г.  •  "%(day/360+1)+s)
	history.resize(mini(history.size(),120))
func pos(i):
	return Vector2i(i%w,i/w)
func idx(p):
	return p.y*w+p.x if p.x>=0 and p.y>=0 and p.x<w and p.y<h else -1
func nation(title):
	serial+=1
	states[serial]={"form":(serial-1)%census.FORMS.size(),"ruler":0,"since":day,"title":title,"color":Color.from_hsv(fposmod(serial*0.618+0.94,1.0),0.72,0.95),"gold":50,"army":12,"tech":1}
	return serial
func mark(i):
	dirty[Vector2i(i%w/32,i/w/32)]=true
func paint(i,t):
	land[i]=t
	obj[i]=1 if t==14 else 0
	if towns.has(i):people.forget_town(i);census.rolls.erase(i)
	towns.erase(i)
	if t<5: owner[i]=0
	mark(i)
func place(i,t):
	if t==0 or (land[i]>=5 and t!=10) or (t==10 and land[i]<5):
		obj[i]=t
		if t==0 and land[i]==14:land[i]=7
		if t!=6:
			if towns.has(i):people.forget_town(i);census.rolls.erase(i)
			towns.erase(i)
		elif not towns.has(i): towns[i]=24
		mark(i)
func grow(i,r):
	var p=pos(i)
	for attempt in 20:
		var d=Vector2i(rng.randi_range(-r,r),rng.randi_range(-r,r))
		var j=idx(p+d)
		if j<0 or land[j]<5 or obj[j]>=5 or owner[j] not in [0,owner[i]]: continue
		owner[j]=owner[i]
		var k=rng.randi_range(0,12)
		obj[j]=9 if d.x==0 or d.y==0 else (5 if k<8 else [7,8,7,11,12][k-8])
		mark(j)
		return
func city(i,pop,claim):
	if i<0 or land[i]<5: return
	if claim:
		for y in range(-8,9):
			for x in range(-8,9):
				var j=idx(pos(i)+Vector2i(x,y))
				if j>=0 and x*x+y*y<62 and land[j]>=5 and owner[j]==0: owner[j]=owner[i];mark(j)
	towns[i]=pop if not towns.has(i) else maxi(pop,towns[i])
	obj[i]=6
	mark(i)
	for n in mini(38,pop/3): grow(i,4)
	log_event("Город  "+str(pos(i)))
# Even-odd scan conversion at cell centers. Include interior rings.
func borders():
	var b=BOUNDS[kind]
	h=roundi(w*(b[1]-b[3])/(b[2]-b[0]))
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://borders.json"))
	for country in data:
		var rows={}
		for ring in country[1]:
			var prev=Vector2.ZERO
			for k in ring.size():
				var v=ring[k]
				var p=Vector2((v[0]-b[0])*w/(b[2]-b[0]),(b[1]-v[1])*h/(b[1]-b[3]))
				if k>0:
					for y in range(maxi(0,ceili(minf(p.y,prev.y)-0.5)),mini(h,ceili(maxf(p.y,prev.y)-0.5))):
						if not rows.has(y): rows[y]=[]
						rows[y].append(prev.x+(p.x-prev.x)*(y+0.5-prev.y)/(p.y-prev.y))
				prev=p
		var id=0
		for y in rows:
			var xs=rows[y]
			xs.sort()
			for k in range(1,xs.size(),2):
				for x in range(maxi(0,ceili(xs[k-1]-0.5)),mini(w,ceili(xs[k]-0.5))):
					if id==0: id=nation(country[0])
					owner[y*w+x]=id
func generate(mode,size,num,forest=55,sea=50,pop=90,peaks=50,rivers=12,heat=50,continents=4,islands=12):
	census.salt=posmod(num,32768)
	kind=mode;w=size;h=size;rng.seed=num
	if kind<6:
		var b=BOUNDS[kind]
		h=roundi(w*(b[1]-b[3])/(b[2]-b[0]))
	owner.resize(w*h);land.resize(w*h);obj.resize(w*h)
	if kind==11:return
	if kind<6:borders()
	var n=FastNoiseLite.new()
	n.seed=num;n.frequency=4.2/w;n.fractal_octaves=6
	var m=FastNoiseLite.new()
	m.seed=num+31;m.frequency=17.0/w;m.fractal_octaves=4
	var seeds=PackedVector2Array()
	if kind in [6,10,12,8]:
		var count=continents if kind!=8 else 0
		for k in count+islands:
			var point=Vector2.ZERO
			for attempt in 20:
				point=Vector2(rng.randf_range(-0.85,0.85),rng.randf_range(-0.85,0.85))
				var good=true
				for other in seeds:
					if other.distance_squared_to(point)<(0.32 if k<count else 0.022):good=false;break
				if good:break
			seeds.append(point)
	# Evaluate the envelope of each seed only in its local bounding box.
	var envelope=PackedFloat32Array()
	if kind in [6,10,12,8]:
		envelope.resize(w*h);envelope.fill(-2.0)
		for k in seeds.size():
			var big=k<continents and kind!=8
			var factor:float=(1.05+continents*0.22) if big else (8.0 if kind==8 else 23.0)
			var base:float=0.4 if big else 0.28
			var reach=sqrt((base+1.4)/factor)
			var point:Vector2=seeds[k]
			for y in range(maxi(0,floori((point.y+1-reach)*h/2)),mini(h,ceili((point.y+1+reach)*h/2))):
				var dy:float=2.0*y/h-1.0-point.y
				var row_val:float=base-dy*dy*factor
				for x in range(maxi(0,floori((point.x+1-reach)*w/2)),mini(w,ceili((point.x+1+reach)*w/2))):
					var dx:float=2.0*x/w-1.0-point.x
					var index:int=y*w+x
					envelope[index]=maxf(envelope[index],row_val-dx*dx*factor)
	var sites={}
	var fallback={}
	var sides=[[],[]]
	var counts={}
	var starts=[]
	for y in h:
		for x in w:
			var i=y*w+x
			var u=2.0*x/w-1
			var v=2.0*y/h-1
			var z=n.get_noise_2d(x,y)
			if kind>=6:
				var e=z+0.16-maxf(0,maxf(absf(u),absf(v))-0.72)*2.7
				if kind==7:e=z*0.46+0.65-u*u-v*v
				if not envelope.is_empty():e=envelope[i]+z*0.67
				if kind==9:e=z*0.34+0.56-3.4*pow(absf(u)-0.51,2)-v*v
				if e<(sea-50)*0.012:continue
			elif owner[i]==0:continue
			if kind<6 and not fallback.has(owner[i]):fallback[owner[i]]=i
			var rain=m.get_noise_2d(x,y)
			var lat=absf(v)
			if kind<6:lat=absf(BOUNDS[kind][1]-y*1.0*(BOUNDS[kind][1]-BOUNDS[kind][3])/h)/90
			lat+=rain*0.16+(50-heat)*0.009
			var t=7
			if lat>0.78:t=11
			elif absf(z)>0.79-peaks*0.005:t=10
			elif lat<0.44 and rain< -0.16:t=12
			elif rain>0.5:t=13
			elif rain>0.15:t=8
			if t in [7,8] and rain+z*0.25>0.46-forest*0.007:
				t=14;obj[i]=2 if lat>0.5 else 1
			elif rng.randf()<0.09:obj[i]=rng.randi_range(3,4)
			land[i]=t
			if t in [7,8,14]:
				var a=owner[i]
				counts[a]=counts.get(a,0)+1
				if rng.randi()%counts[a]==0:sites[a]=i
				if rng.randf()<0.006:
					starts.append(i)
					sides[int(x>=w/2)].append(i)
	# Distance bands on either side of the coast.
	var edge=PackedInt32Array()
	for i in land.size():
		if land[i]<5:continue
		if (i>=w and not land[i-w]) or (i+w<land.size() and not land[i+w]) or (i%w>0 and not land[i-1]) or (i%w<w-1 and not land[i+1]):
			edge.append(i)
			if land[i]!=11:land[i]=5;obj[i]=0
	for band in [3,2,1]:
		var outer=PackedInt32Array()
		for i in edge:
			for j in [i-w,i+w,i-1,i+1]:
				if j<0 or j>=land.size() or land[j] or (abs(i-j)==1 and i/w!=j/w):continue
				land[j]=band;outer.append(j)
		edge=outer
	for k in rivers:
		if starts.is_empty():break
		var p=pos(starts[rng.randi()%starts.size()])
		var d=[Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN][rng.randi()%4]
		for step in w/5:
			var i=idx(p)
			if i<0 or land[i]<5:break
			paint(i,4)
			p+=d if rng.randf()<0.72 else Vector2i(d.y,d.x)*(1 if rng.randf()<0.5 else -1)
	if kind<6:
		for id in fallback:
			var i=sites.get(id,fallback[id])
			if pop>0 and owner[i]==id and states[id].title!="Антарктида":city(i,pop,false)
	elif kind==9 and pop>0:
		for group in sides:
			for i in group:
				if land[i]>=5:
					owner[i]=nation(NAMES[serial]);city(i,pop,true)
					break
		if serial==2:treaty(1,2,-100)
	elif kind!=10 and pop>0:
		for i in starts:
			if serial>=10:break
			# Sample across the world instead of placing cities in scan order.
			var j=starts[rng.randi()%starts.size()]
			if land[j]<5 or owner[j]!=0:continue
			var ok=true
			for c in towns:
				if pos(c).distance_to(pos(j))<w*0.17:ok=false
			if ok:
				owner[j]=nation(NAMES[serial]);city(j,pop,true)
				if kind==6:states[serial].tech=3
	dirty.clear()
	history.clear()
	log_event(MAPS[kind]+"  •  "+str(num))
	census.sync(self)
func pair(a,b):
	return Vector2i(mini(a,b),maxi(a,b))
func treaty(a,b,value):
	if a==b or not states.has(a) or not states.has(b):return
	var key=pair(a,b)
	relations[key]=value
	if value==-100:wars[key]=0
	else:wars.erase(key)
	log_event(states[a].title+" / "+states[b].title+"  "+str(value))
func tick():
	day+=1
	people.step(self)
	if day%10!=0:
		if not dirty.is_empty():census.sync(self)
		return
	for i in towns:
		var a=owner[i]
		if a==0:continue
		var s=states[a]
		towns[i]+=rng.randi_range(0,2)
		s.gold+=towns[i]/80+1
		if s.gold>200:s.gold-=150;s.army+=3;s.tech=mini(7,s.tech+1)
		if day%60==0:grow(i,mini(14,4+towns[i]/80))
	for key in relations:
		if relations[key]>=50:
			states[key.x].gold+=3;states[key.y].gold+=3
	for key in wars.keys():
		var a=key.x
		var b=key.y
		wars[key]+=10
		var left=states[a].army
		var right=states[b].army
		for ally in relations:
			if relations[ally]!=100:continue
			if a==ally.x:left+=states[ally.y].army/2
			if a==ally.y:left+=states[ally.x].army/2
			if b==ally.x:right+=states[ally.y].army/2
			if b==ally.y:right+=states[ally.x].army/2
		if rng.randf()<float(right)/(left+right):a=key.y;b=key.x
		var start=-1
		var goal=-1
		for c in towns:
			if owner[c]==a:start=c
			if owner[c]==b:goal=c
		if start<0 or goal<0:
			treaty(a,b,0)
			continue
		if start>=0 and goal>=0:
			var p=Vector2(pos(start))
			var dir=p.direction_to(Vector2(pos(goal)))
			for k in ceili(p.distance_to(Vector2(pos(goal))))+1:
				var j=idx(Vector2i(p.round()))
				if j>=0 and land[j]>=5 and owner[j] in [0,b]:
					owner[j]=a;mark(j)
					if towns.has(j):log_event(states[a].title+"  •  захват города")
					break
				p+=dir
		if wars[key]>=720:treaty(a,b,0)
	census.sync(self)
