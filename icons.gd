extends RefCounted
# UI glyphs in a common 48-unit grid.
const SHAPES={
"chevron":'<path d="M6 14L24 36 42 14Z"/>',
"star":'<path fill="#ffd348" d="M24 0l4 18 12-10-10 12 18 4-18 4 10 12-12-10-4 18-4-18L8 40l10-12-18-4 18-4L8 8l12 10z"/><path fill="#fffccc" d="M24 0v24l4-6M0 24h24l-6-4m6 28V24l-4 6m28-6H24l6 4"/><circle cx="24" cy="24" r="3" fill="#fff"/>',
"globe":'<circle cx="24" cy="24" r="20" fill="none" stroke="@" stroke-width="3"/><path d="M9 11l9-6 12 1-3 5-6-1 2 4-6 2-4 6 3 2 6-1 5 6-6 11-3-9-6-5-5-9zm23-3-2 7 7 3-6 5 5 8 3-3 5-9-5-6z"/>',
"mount":'<path d="M0 40L16 12l5 8L29 5l18 35z" fill="#639a50"/><path d="M29 5L11 40h17l4-14 6 6z" fill="#9bd374"/><path d="M21 20l8-15 8 15-7-4-3 5-2-5zM10 23l6-11 5 9-5-3z" fill="#dceeb6"/><path d="M29 42l5-7h-3l6-7h-3l6-9 6 9h-3l5 7h-3l4 7z" fill="#47825a"/>',
"people":'<circle cx="24" cy="13" r="7"/><circle cx="8" cy="19" r="5"/><circle cx="40" cy="19" r="5"/><path d="M14 40V30a10 10 0 0 1 20 0v10zM0 40v-7a8 8 0 0 1 13-6l-2 5v8zm48 0v-7a8 8 0 0 0-13-6l2 5v8z"/>',
"flag":'<rect x="7" y="6" width="4" height="40"/><circle cx="9" cy="6" r="3"/><path d="M13 9c10-6 17 7 31 0l-3 23c-11 5-19-6-28-1z"/>',
"war":'<path id="s" d="M4 3l9 3 24 26-5 5L6 12zM24 40l16-16 3 3-16 16zm11-1 5-5 6 7-5 5z"/><path d="M44 3l-9 3-24 26 5 5 26-25zM24 40L8 24l-3 3 16 16zm-11-1-5-5-6 7 5 5z"/>',
"border":'<path d="M4 4h40v40H4z" fill="none" stroke="@" stroke-width="3" stroke-dasharray="7 3"/>',
"crown":'<path d="M3 12l11 8 10-12 10 12 11-8-6 21H9zm6 24h30v4H9z"/><circle cx="3" cy="11" r="3"/><circle cx="45" cy="11" r="3"/><circle cx="24" cy="8" r="3"/>',
"city":'<path fill-rule="evenodd" d="M3 42V24l9-7 4 4v-7l8-9 8 9v7l4-4 9 7v18H28V31h-8v11zM9 29v5h4v-5zm26 0v5h4v-5zM22 16v6h4v-6z"/>',
"calendar":'<path d="M5 10h38v33H5zm0 10h38M14 3v12M34 3v12M12 27h5m5 0h5m5 0h5m-25 8h5m5 0h5" stroke="@" fill="none" stroke-width="4"/>',
"land":'<path d="M1 24l23-12 23 12v9L24 46 1 33z" fill="#846044"/><path d="M1 23l23 11v12L1 33z" fill="#cb9764"/><path d="M1 16L24 4l23 12v9L24 37 1 25z" fill="#57904e"/><path d="M1 16L24 4l23 12-23 13z" fill="#9acc58"/><path d="M1 16l23 13v8L1 25z" fill="#78b94a"/><path d="M13 15l4 2m8-6 3 2m-3 8 3-2" stroke="#cee67a" stroke-width="3"/>',
"water":'<path d="M24 2Q9 24 9 30a15 15 0 0 0 30 0Q39 24 24 2Z" fill="#109ed8" stroke="#6deaff" stroke-width="2"/><path d="M15 28q-2 9 8 11" stroke="#8bfaff" fill="none" stroke-width="3"/>',
"forest":'<path d="M8 45v-9m16-2v12m15-8v7" stroke="#d49d69" stroke-width="4"/><path d="M0 38l5-10H2L10 9l9 19h-3l5 10zm29 0 5-10h-3l8-18 8 18h-3l5 10z" fill="#5d9a47"/><path d="M12 39l7-13h-4l6-11h-3L24 1l8 14h-3l6 11h-4l6 13z" fill="#97ce62"/><path d="M24 1v38h13l-6-13h4l-6-11h3z" fill="#4b9151"/>',
"brush":'<path d="M16 27L45 2 26 34zM2 45c10-5 2-12 12-16l9 8c-3 9-11 8-21 8z"/>',
"layers":'<path d="M2 15L24 2l22 13-22 13zm0 10 5-3 17 10 17-10 5 3-22 13zm0 10 5-3 17 10 17-10 5 3-22 13z"/>',
"gold":'<ellipse cx="26" cy="11" rx="17" ry="7"/><path d="M9 16q17 10 34 0v6q-17 10-34 0zm0 10q17 10 34 0v6q-17 10-34 0zm0 10q17 10 34 0v5q-17 10-34 0z"/>',
"graph":'<path d="M4 43V30h9v13zm15 0V18h9v25zm15 0V5h9v38z"/>',
"link":'<path d="M23 15l6-6a9 9 0 0 1 13 13l-7 7m-20-9-7 7a9 9 0 0 0 13 13l6-7M16 32l16-16" fill="none" stroke="@" stroke-width="5"/>',
"undo":'<path d="M5 17h23a12 12 0 0 1 0 24H15M15 6 4 17l11 11" fill="none" stroke="@" stroke-width="4"/>',
"exit":'<path d="M28 6H5v36h23M17 24h27M33 13l11 11-11 11" stroke="@" fill="none" stroke-width="4"/>',
"gear":'<circle cx="24" cy="24" r="13" fill="none" stroke="@" stroke-width="8"/><circle cx="24" cy="24" r="18" fill="none" stroke="@" stroke-width="8" stroke-dasharray="7 7.14"/>',
"aim":'<circle cx="24" cy="24" r="15" fill="none" stroke="@" stroke-width="3"/><path d="M24 0v14m0 20v14M0 24h14m20 0h14" stroke="@" stroke-width="3"/>',
"play":'<path d="M12 5l29 19-29 19z"/>',
"pause":'<path d="M10 6h10v36H10zm18 0h10v36H28z"/>'
}
var cache={}
func get_icon(key,size,color):
	var id=key+str(size)+color
	if not cache.has(id):
		var svg='<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48" fill="@">'+SHAPES[key]+'</svg>'
		var im=Image.new()
		im.load_svg_from_string(svg.replace("@","#"+color),size/48.0)
		cache[id]=ImageTexture.create_from_image(im)
	return cache[id]
