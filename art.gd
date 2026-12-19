extends RefCounted
const W=preload("res://world.gd")
var tiles=TileSet.new()
var sprites={}
var icons=[]
const PALETTE={"#":"253840","s":"374742","d":"376042","g":"539137","l":"92c645","y":"e7e984","b":"754436","w":"f9ead0","t":"d69b5e","o":"ad6435","r":"ffffff","a":"a3a3a3","e":"626262","u":"f9c54e","h":"b5cbc6","k":"718184","x":"26363080"}
const PATTERNS=[
"",
"......dd/....ddlgd/...dlyllgd/..dllyllggd/.dglglggglgd/.dggggdggggd/.sggggdgggds/..sddggddds/....ssbss/.....bo/..xxxbbxxx",
".....d/....dlg/....dlg/...dylgg/..dllgggd/....glg/...dglggd/..dllggggd/.dggggdgggd/...dggggd/..dgggdggd/.dgggddgggd/..sssbbsss/...xxbbxxx",
"..kkk/.khhhk/khhkkks/skkksssx/.ssssxx",
"..glg/.glygg/glggdgd/dggdddx/.xxxx",
"..........##/....######bb#/...#rrrrrabb#/..#rrrrrraaa#/.#rrarrrraaae#/#raaaaraaaaaae#/#eeeeeeeeeeeee#/..#ttttttttk#x/..#wwwwwwwwk#x/..#w##wbbwuk#x/..#wuuwbbkhk#x/..#ttttbotkk#x/..###########x/..xxxxxxxxxxxx",
".......#uuuu/.......#uu/.......#/......#r#/.....#rra#/....#rraaa#/....#eeeee#/....#wwuwh#/..###wh#wh###/.#rrrwhuwhraa#/#rrra#####aaaa#/#eee#rraaa#eee#/.#wh#eeeee#hw#x/.#wuwwbbbwwuw#x/.#whwwb#bwwhw#x/.#ttttbobtttt#x/.#############x/..xxxxxxxxxxxxx",
"bbbbbbbbbbbbbb/btyytyytyytyyb/bouuouuouuouub/bbbbbbbbbbbbbb/btyytyytyytyyb/bouuouuouuouub/bbbbbbbbbbbbbb/btyytyytyytyyb/bouuouuouuouub/bbbbbbbbbbbbbb",
"..##.##.##/..hhkhhkhh/..kkkkkkkk/...hkhhkk/...hh#hkk/...hh#hkk/...hhhhkk/..khkhhkkk/..khhhhhkk/..########",
"tttootttttottttt/ttttttttottttott/otttttttttottttt/ttttttottttttott/ttottttttttttttt/ttttttttottotttt/ttttotttttttttot/ottttttttttttttt/ttttttottttttttt/ttotttttttotttot/ttttttttottttttt/ttttotttttttottt/ottttttttttttttt/ttttttotttttttot/ttotttttttottttt/ttttttttotttottt",
"bbttttttttttttbb/bboooooooooooobb/bbttttttttttttbb/bboooooooooooobb/bbttttttttttttbb/bboooooooooooobb/bbttttttttttttbb/bboooooooooooobb/bbttttttttttttbb/bboooooooooooobb/bbttttttttttttbb/bboooooooooooobb/bbttttttttttttbb/bboooooooooooobb/bbttttttttttttbb/bboooooooooooobb",
"....kkkk/...khhhhk/..khkhhhkk/.kkbbbbbbkk/.khb####bkkk/kkkb####bkks/kkkb####bkks/sssb####bsss",
".ww......ww/..ww.##.ww/...wwrrww/....wbbw/...#wbbw#/..#wwhhww#/.#wwhhkhww#/wwwthhhktwww/...hhuuhk/...hhhhkk/..hhhbbhkk/..hhhbthkk/..########",
".......##/......#ww#/.....#wwwk#/....#whwkk#/....#hhkkks#/...#hhhkksss#/..#hhkhkksss#/.#hhkkkksksks#/#hkhkkksskksss#/#kkkksksssssss#/.sssssssssssss",
".bbb/.ttt/..t/.rrr/trrrt/.#.#"
]
func sprite(n,c=Color.WHITE):
	var key=Vector2i(n,c.to_rgba32())
	if sprites.has(key):return sprites[key]
	var rows=PATTERNS[n].split("/")
	var im=Image.create(16,20,false,Image.FORMAT_RGBA8)
	var width=0
	for row in rows:width=maxi(width,row.length())
	for y in rows.size():
		for x in rows[y].length():
			var ch=rows[y][x]
			if ch==".":continue
			var col=Color(PALETTE[ch])
			if ch in ["r","a","e"]:col*=c
			im.set_pixel(x+(16-width)/2,20-rows.size()+y,col)
	sprites[key]=ImageTexture.create_from_image(im)
	return sprites[key]
func _init():
	var im=Image.create(16*4,16*W.LAND.size(),false,Image.FORMAT_RGBA8)
	var rng=RandomNumberGenerator.new()
	rng.seed=230
	for t in W.LAND.size():
		for v in 4:
			var p=Vector2i(v,t)*16
			var c=Color(W.COLORS[t])
			im.fill_rect(Rect2i(p,Vector2i(16,16)),c)
			for j in (5 if t<5 else 20):
				var q=p+Vector2i(rng.randi()%14,rng.randi()%15)
				im.fill_rect(Rect2i(q,Vector2i(3 if t<5 else 2,1)),c.lightened(0.13) if j%2 else c.darkened(0.085))
			if t in [7,8,14] and v==1:
				im.set_pixelv(p+Vector2i(6,10),Color("fff099"))
				im.set_pixelv(p+Vector2i(8,8),Color.WHITE)
		icons.append(ImageTexture.create_from_image(im.get_region(Rect2i(0,t*16,16,16))))
	var atlas=TileSetAtlasSource.new()
	atlas.texture=ImageTexture.create_from_image(im)
	atlas.texture_region_size=Vector2i(16,16)
	tiles.add_source(atlas,0)
	for t in W.LAND.size():
		for v in 4:atlas.create_tile(Vector2i(v,t))

