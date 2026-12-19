extends RefCounted
const FORMS=["Королевство","Царство","Империя","Княжество","Республика","Федерация","Теократия","Племенной союз","Султанат","Герцогство"]
const TITLES=[["Король","Королева"],["Царь","Царица"],["Император","Императрица"],["Князь","Княгиня"],["Президент","Президент"],["Канцлер","Канцлер"],["Верховный жрец","Верховная жрица"],["Вождь","Вождь"],["Султан","Султанша"],["Герцог","Герцогиня"]]
const MALE=["Радан","Северин","Яромир","Эмиль","Леон","Кир","Ивар","Мирон","Теодор","Аскар","Велимир","Оскар","Дамир","Мартин","Роман","Артём","Корвин","Кай","Альрик","Олег","Данил","Тимур","Ренат","Борис","Глеб","Артур","Филипп","Лев","Казимир","Руслан","Тихон","Илья"]
const FEMALE=["Элина","Мира","Яна","Арина","Лада","Злата","Марта","Вера","Рада","Лея","Диана","Алиса","София","Агата","Ника","Эмма","Снежана","Виктория","Алёна","Тая","Дарья","Ева","Лилия","Инга","Майя","Руна","Кира","Анна","Ирина","Айла","Селена","Луиза"]
const ROOT=["Сокол","Ворон","Берк","Север","Фальк","Ясен","Лун","Гор","Арден","Вальд","Мир","Рос","Волк","Яр","Дал","Тор","Рейн","Эль","Лар","Злат","Лис","Род","Норд","Орл","Туман","Озер","Лес","Бел","Булат","Мельник","Кедр","Бур"]
const END=["ов","ин","ский","ич","бург","вальд","гард","ман","сен","берг","хольм","вель","форд","мир","вик","хейм"]
var rolls={}
var serial=1000000
var salt=0
var active={}
var revision=0
func pack():
	return [rolls,serial,salt]
func unpack(a):
	rolls=a[0];serial=a[1];salt=a[2]
func full_name(id):
	var k=posmod(id*40507+salt,32768)
	var female=k%2
	var base=(FEMALE if female else MALE)[k/2%32]
	var suffix=END[k/2048%16]
	if female:
		if suffix in ["ов","ин"]:suffix+="а"
		elif suffix=="ский":suffix="ская"
	return [base+" "+ROOT[k/64%32]+suffix,female]
func identity(id,home):
	if active.has(id):return active[id]
	var data=full_name(id)
	return {"id":id,"name":data[0],"female":data[1],"cell":home,"prev":home,"home":home,"since":-100,"born":-(18+id*7%39)*360,"citizen":true}
func embody(w,u):
	if not active.has(u.id):
		w.people.units.append(u);active[u.id]=u
	return active[u.id]
func title(w,id):
	var s=w.states[id]
	var u=active.get(s.ruler)
	if not u:return "Вакантно"
	return TITLES[s.form][u.female]+" "+u.name
func country(w,u):
	if w.towns.has(u.home):return w.owner[u.home]
	return 0
func role(w,u):
	var a=country(w,u)
	if a and w.states[a].ruler==u.id:return TITLES[w.states[a].form][u.female]
	return "Житель" if w.towns.has(u.home) else "Поселенец"
func appoint(w,a,u):
	if not a or country(w,u)!=a:return
	embody(w,u)
	w.states[a].ruler=u.id
	w.states[a].since=w.day
	w.log_event(w.states[a].title+"  •  "+title(w,a))
	revision+=1
func sync(w):
	active.clear()
	var members={}
	for u in w.people.units:
		active[u.id]=u
		if not u.has("female"):
			u.female=int(u.name.ends_with("а") or u.name.ends_with("я"))
			u.name+=" "+full_name(u.id)[0].get_slice(" ",1)
		if w.towns.has(u.home):
			if not members.has(u.home):members[u.home]=[]
			members[u.home].append(u.id)
	for i in rolls.keys():
		if not w.towns.has(i):rolls.erase(i)
	var capitals={}
	for i in w.towns:
		var a=w.owner[i]
		if a and (not capitals.has(a) or w.towns[capitals[a]]<w.towns[i]):capitals[a]=i
		if not rolls.has(i):rolls[i]=PackedInt64Array()
		var ids=rolls[i]
		for uid in members.get(i,[]):
			if not ids.has(uid):ids.append(uid)
		while ids.size()<w.towns[i]:
			serial+=1;ids.append(serial)
		# A small roaming group represents the rest of the named households.
		for j in mini(8,ids.size()):
			if active.has(ids[j]):continue
			var u=identity(ids[j],i)
			for attempt in 30:
				var t=w.idx(w.pos(i)+Vector2i((j*7+attempt*3)%9-4,(j*5+attempt/3)%9-4))
				if w.people.passable(w,t) and w.owner[t] in [0,a] and w.obj[t] in [0,4,9]:
					u.cell=t;u.prev=t;break
			embody(w,u)
	for a in w.states:
		var s=w.states[a]
		if not s.has("form"):s.form=(a-1)%FORMS.size()
		if not s.has("ruler"):s.ruler=0;s.since=w.day
		var u=active.get(s.ruler)
		if u and country(w,u)==a:
			if s.form not in [4,5] or w.day-s.since<1440:continue
		if capitals.has(a):
			var i=capitals[a]
			var ids=rolls[i]
			if ids.is_empty():continue
			var j=(ids.find(s.ruler)+1)%ids.size()
			var successor=identity(ids[j],i)
			embody(w,successor)
			if s.ruler and s.ruler!=successor.id:w.log_event(s.title+"  •  новый правитель  "+successor.name)
			s.ruler=successor.id;s.since=w.day;revision+=1
		elif s.ruler:
			s.ruler=0;revision+=1

