extends RefCounted
# Individually placed residents. Once settled, each counts inside towns[home].
const DIR=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const RANGE=10
var units=[]
var serial=0
var controlled=0
func pack():
	return [units,serial]
func unpack(data):
	units=data[0];serial=data[1]
func passable(w,i):
	return i>=0 and i<w.land.size() and ((w.land[i]>=5 and w.land[i]!=10) or w.obj[i]==10)
func spawn(w,i):
	if not passable(w,i) or w.land[i]<5:return false
	serial+=1
	var data=w.census.full_name(serial)
	var u={"id":serial,"name":data[0],"female":data[1],"cell":i,"prev":i,"home":-1,"since":w.day,"born":w.day-w.rng.randi_range(18,32)*360}
	units.append(u)
	w.census.active[u.id]=u
	if w.towns.has(i):join(w,u,i)
	return true
func join(w,u,i):
	u.home=i
	w.towns[i]+=1
func pending(w):
	var n=0
	for u in units:
		if not w.towns.has(u.home):n+=1
	return n
func person_at(i):
	for u in units:
		if u.cell==i:return u
	return null
func forget_town(i):
	for u in units:
		if u.home==i:u.home=-1;u.since=0
func rescue(w,u):
	if passable(w,u.cell):return true
	for d in DIR:
		var k=w.idx(w.pos(u.cell)+d)
		if passable(w,k):
			u.cell=k;u.prev=k;return true
	if w.towns.has(u.home) and passable(w,u.home):
		u.cell=u.home;u.prev=u.home;return true
	return false
func reconcile(w):
	for j in range(units.size()-1,-1,-1):
		var u=units[j]
		if not w.towns.has(u.home):u.home=-1
		if not rescue(w,u):
			if w.towns.has(u.home):w.towns[u.home]=maxi(0,w.towns[u.home]-1)
			units.remove_at(j)
# Only connected land or usable bridges count toward the nearby village search.
func nearby(w,i):
	var p=w.pos(i)
	var id=w.owner[i]
	var candidates={}
	for t in w.towns:
		if id!=0 and w.owner[t]!=id:continue
		if p.distance_squared_to(w.pos(t))<=RANGE*RANGE and passable(w,t):candidates[t]=true
	if candidates.is_empty():return -1
	var queue=[i]
	var visited={i:true}
	var head=0
	while head<queue.size():
		var j=queue[head];head+=1
		if candidates.has(j):return j
		for d in DIR:
			var v=w.pos(j)+d
			var k=w.idx(v)
			if visited.has(k) or not passable(w,k) or v.distance_squared_to(p)>RANGE*RANGE:continue
			if id and w.owner[k] not in [0,id]:continue
			visited[k]=true;queue.append(k)
	return -1
func walk(w,u):
	var anchor=w.pos(u.home) if u.home>=0 else w.pos(u.cell)
	var offset=w.rng.randi()%4
	for j in 4:
		var v=w.pos(u.cell)+DIR[(j+offset)%4]
		var k=w.idx(v)
		if not passable(w,k):continue
		if u.home>=0 and (w.owner[k] not in [0,w.owner[u.home]] or v.distance_squared_to(anchor)>maxf(25,w.pos(u.cell).distance_squared_to(anchor))):continue
		if u.home<0 and w.owner[u.cell] and w.owner[k]!=w.owner[u.cell]:continue
		if u.home<0 and w.land[u.cell] in [6,7,8,14] and w.obj[u.cell]<5 and (w.land[k] not in [6,7,8,14] or w.obj[k]>=5):continue
		u.cell=k;return
func found(w,u):
	var i=u.cell
	if w.land[i] not in [6,7,8,14] or w.obj[i]>=5:return false
	if not w.owner[i]:
		var n=w.serial
		var title=w.NAMES[n%w.NAMES.size()]
		if n>=w.NAMES.size():title+=" "+str(n+1)
		w.owner[i]=w.nation(title)
		w.log_event(u.name+" основывает государство "+title)
	w.city(i,1,true)
	u.home=i
	w.grow(i,2)
	return true
func step(w):
	if units.is_empty():return
	reconcile(w)
	for u in units:
		u.prev=u.cell
		if u.id==controlled:continue
		if u.has("feet"):u.erase("feet");u.erase("facing")
		if u.get("citizen",false) and u.home>=0 and (u.id+w.day)%3:continue
		if u.home<0:
			var t=nearby(w,u.cell)
			if t>=0:join(w,u,t)
			elif w.day-u.since>=3 and found(w,u):continue
		if u.home<0 and w.land[u.cell] in [6,7,8,14] and w.obj[u.cell]<5 and w.day-u.since<3:
			if w.day-u.since==1:walk(w,u)
		else:walk(w,u)
		if u.home>=0 and w.day-u.since in [6,12] and (w.towns[u.home]<12 or u.id%5==0):
			w.grow(u.home,3)

