extends Control
const C = preload("res://scripts/catalog.gd")
signal chosen(p:Vector2i)
signal cancelled
var sim
var art
var focus_point:=Vector2(32.5,32.5)
var zoom:=52.0
var tool:=-1
var selected:=C.HOME
var hover:=C.NONE
var dragging:=false
var ground:=TextureRect.new()
var frame:=Panel.new()
var ghost:=TextureRect.new()
var selection:=Panel.new()
var actors:=[]
var sparks:=[]
var labels:={}
var last_revision:=-1

func _attach(n:Control) -> void:
	n.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(n)

func _rect(n:Panel,c:Color,fill:Color) -> void:
	var st:=StyleBoxFlat.new()
	st.bg_color=fill
	st.border_color=c
	st.set_border_width_all(3)
	n.add_theme_stylebox_override("panel",st)

func setup(model,artist) -> void:
	sim=model
	art=artist
	clip_contents=true
	texture_filter=TEXTURE_FILTER_NEAREST
	ground.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_attach(ground)
	_attach(selection)
	_rect(selection,Color("fff4b0"),Color("ffbd5022"))
	for i in C.PEOPLE.size():
		var row:=[]
		for t in [art.faces[i%art.faces.size()],art.icons[0]]:
			var pic:=TextureRect.new()
			pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			pic.texture=t
			_attach(pic)
			row.append(pic)
		actors.append(row)
	for i in 5:
		var fire:=ColorRect.new()
		fire.color=Color("ffce53") if i%2 else Color("ff7129")
		_attach(fire)
		sparks.append(fire)
	_attach(frame)
	_attach(ghost)
	ghost.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	ghost.modulate.a=0.78
	mouse_exited.connect(func():hover=C.NONE)
	refresh()

func center_map() -> void:
	focus_point=Vector2(32.5,32.5)
	zoom=52
	refresh()

func screen_at(p:Vector2) -> Vector2:
	return (p-focus_point)*zoom+size/2.0

func cell_at(pos:Vector2) -> Vector2i:
	return Vector2i(((pos-size/2.0)/zoom+focus_point).floor())

func _gui_input(e:InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_MIDDLE:
			dragging=e.pressed
		elif e.pressed:
			match e.button_index:
				MOUSE_BUTTON_LEFT: chosen.emit(cell_at(e.position))
				MOUSE_BUTTON_RIGHT: cancelled.emit()
				MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
					var dir:=1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1
					var previous:=zoom
					zoom=clampf(zoom+dir*8,20,92)
					focus_point+=(e.position-size/2.0)*(1.0/previous-1.0/zoom)
		hover=cell_at(e.position)
	elif e is InputEventMouseMotion:
		if dragging and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			focus_point-=e.relative/zoom
		hover=cell_at(e.position)
	refresh()
	accept_event()

func refresh() -> void:
	if sim==null: return
	var half:=size/(2.0*zoom)
	focus_point=focus_point.clamp(half,Vector2(64,64)-half)
	if sim.map.revision!=last_revision:
		last_revision=sim.map.revision
		art.bake(sim)
		if not ground.texture:
			ground.texture=ImageTexture.create_from_image(art.surface)
		else:
			ground.texture.update(art.surface)
	ground.position=screen_at(Vector2.ZERO).round()
	ground.size=Vector2.ONE*64*zoom
	selection.visible=selected!=C.NONE and tool==-1
	selection.position=screen_at(Vector2(selected))
	selection.size=Vector2.ONE*zoom
	frame.visible=sim.map.inside(hover)
	ghost.visible=frame.visible and tool>0 and sim.map.known(hover)
	if frame.visible:
		frame.position=screen_at(Vector2(hover))
		frame.size=Vector2.ONE*zoom
		var valid:bool=tool<=0 or sim.allowed(hover,tool)==""
		var color:=Color("fff9ca") if tool==-1 else (Color("7bffbd") if valid and tool>0 else Color("ff735b"))
		if frame.get_meta("tint",Color.BLACK)!=color:
			_rect(frame,color,Color(color,0.2))
			frame.set_meta("tint",color)
		if ghost.visible:
			if ghost.get_meta("id",-1)!=tool:
				ghost.texture=ImageTexture.create_from_image(art.buildings[tool])
				ghost.set_meta("id",tool)
			ghost.position=frame.position-Vector2(8,23)*zoom/32.0
			ghost.size=Vector2(48,56)*zoom/32.0
	for i in actors.size():
		if i>=sim.people.size():
			actors[i][0].hide()
			actors[i][1].hide()
			continue
		actors[i][0].show()
		var w:Dictionary=sim.people[i]
		var t:float=sim.carry_time/C.STEP
		var pos:=Vector2(w.pos)
		if w.moving: pos=Vector2(w.from).lerp(pos,t)
		var offset:=Vector2((i%3-1)*0.11,(i%2)*0.09)
		var at:=screen_at(pos+Vector2(0.5,0.53)+offset)
		var actor:TextureRect=actors[i][0]
		actor.size=Vector2(0.81,0.72)*zoom
		actor.position=(at-actor.size/2.0).round()
		var load_pic:TextureRect=actors[i][1]
		load_pic.visible=w.cargo>=0
		if load_pic.visible:
			load_pic.size=Vector2.ONE*zoom*0.37
			load_pic.position=(at+Vector2(0.09,-0.59)*zoom).round()
			load_pic.texture=art.icons[w.cargo]
	for i in sparks.size():
		sparks[i].visible=sim.heat>0
		var f:float=fposmod(sim.ticks/5.0+i*0.35,1.0)
		sparks[i].position=screen_at(Vector2(C.HOME)+Vector2(0.44+0.05*(i%3),0.69-f*0.36)).round()
		sparks[i].size=Vector2.ONE*maxf(2,zoom*0.09)
	for p in labels.keys():
		if not sim.sites.has(p):
			labels[p].queue_free()
			labels.erase(p)
	for p in sim.sites:
		var b:Dictionary=sim.sites[p]
		if not labels.has(p):
			var badge:=Label.new()
			badge.add_theme_font_size_override("font_size",14)
			badge.add_theme_color_override("font_color",Color("fff3c5"))
			var st:=StyleBoxFlat.new()
			st.bg_color=Color("222633e8")
			st.content_margin_left=5
			st.content_margin_right=5
			badge.add_theme_stylebox_override("normal",st)
			_attach(badge)
			labels[p]=badge
		var l:Label=labels[p]
		var slots:int=C.BUILDINGS[b.kind].slots
		if b.left>0:
			l.text="施工 %d%%" % ((C.BUILD_TIME-b.left)*100/C.BUILD_TIME)
		elif slots>0:
			l.text="%s %d/%d" % [C.BUILDINGS[b.kind].name,sim.assigned(p),slots]
		else: l.text=C.BUILDINGS[b.kind].name
		var neighbor:bool = sim.sites.has(p+Vector2i.LEFT) or sim.sites.has(p+Vector2i.RIGHT)
		l.visible=zoom>=44 and (selected==p or (not neighbor and (b.left>0 or slots>0 or b.kind==C.FIRE or b.kind==C.DEPOT)))
		l.reset_size()
		l.position=(screen_at(Vector2(p)+Vector2(0.5,-0.53))-Vector2(l.size.x/2,l.size.y)).round()
