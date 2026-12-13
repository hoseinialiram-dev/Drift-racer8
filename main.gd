extends Node3D
# DRIFT MASTER - native Godot 4 game. Cars and maps are data tables: add rows to grow the game.
const NORMAL=["Civic Rush","Corsa","Hatchy","Compact S","Vista","Rallo","Swift","Metro","Sprint","Nova","Breeze","Tempo","Aero","Pulse","Cobra GT","Vento","Zephyr"]
const MUSCLE=["Bulldog","Thunder","Mustang X","Charger R","Vulcan","Outlaw","Brute","Stallion","Havoc","Ravager","Titan V8","Boss 429","Nightmare","Cyclone","Gladiator","Warhawk","Mammoth"]
const SUPER=["Apex One","Phantom","Venom","Stinger","Aurora","Hyperion","Raptor","Spectre","Valkyrie","Inferno","Lumina","Zenith","Obsidian","Revenant","Nova GT","Master"]
const MAPN=["Parking Lot","Circuit","Canyon","Snow Pass","Neon Docks","Twin Islands","Forest","Open City","Desert Dunes","Volcano","Sunset Beach","Mega Arena","Industrial Yard","Ice Lake","Cherry Hills","Night Port","Salt Flats","Jungle Ruins","Rooftop","Ultra Speedway"]
const GC=["2b2f38","3a3f4a","c9a36b","dfe8f2","1a1d2a","353a46","3f6b32","30343e","d9b878","2b1c1c","f0d9a0","2a2f3a","4a4d52","bcd8ea","6b9a58","20242e","e8e6df","2f5a2a","3b3e46","1e222c"]
const SK=["8fb4d9","16202c","e3c8a0","b8cfe6","0b0f1c","1c2a3c","9ccfe8","2a3a5a","f2d9a6","3a120a","ffb070","121a2a","8a98a8","cfe6f5","f3c6d4","070a12","aecdea","7fb08a","ff9a62","0a0614"]
var cars=[]
var sv={}
var env:Environment
var psm:ProceduralSkyMaterial
var sun:DirectionalLight3D
var cam:Camera3D
var world:Node3D
var car:Node3D
var smoke:CPUParticles3D
var ui:CanvasLayer
var menu:VBoxContainer
var garage:VBoxContainer
var hud:Label
var lcoins:Label
var lsel:Label
var lgar:Label
var lres:Label
var bbuy:Button
var tbs={}
var inp={"l":false,"r":false,"g":false,"b":false,"n":false}
var obs=[]
var gates=[]
var gate_nodes=[]
var R=80.0
var mode=-1
var playing=false
var pos=Vector3.ZERO
var vel=Vector3.ZERO
var h=0.0
var tot=0.0
var cur=0.0
var mult=1
var dtm=0.0
var idle=0.0
var tleft=90.0
var ttime=0.0
var gate=0
var nitro=1.0
var nitro_on=false
var shake=0.0
var orbit=0.0
var gi=0

func _ready():
	_data(); _load(); _env(); _ui(); _build_map(); _spawn_car(sv.car); _show("menu")
	DisplayServer.screen_set_keep_on(true)
	if "--selftest" in OS.get_cmdline_user_args(): _selftest.call_deferred()

func _data():
	var defs=[[NORMAL,"Normal",22.0,34.0,7.0,2.4,600,[4.1,1.8,1.35]],[MUSCLE,"Muscle",30.0,44.0,4.5,2.0,2500,[4.7,2.0,1.35]],[SUPER,"Super",38.0,54.0,6.0,2.3,6000,[4.5,2.05,1.1]]]
	for d in defs:
		for i in d[0].size():
			var k=1.0+i*0.02
			cars.append({"n":d[0][i],"cl":d[1],"a":d[2]*k,"m":d[3]*k,"g":d[4],"t":d[5],"p":(0 if cars.is_empty() else int(d[6]*(1.0+i*0.3))),"d":d[7],"h":fmod(cars.size()*0.137,1.0)})

func _load():
	sv={"coins":1000,"own":[0],"car":0,"map":0,"up":{},"cust":{"h":-1.0,"w":0,"sp":false,"gl":false},"best":{}}
	if FileAccess.file_exists("user://save.json"):
		var d=JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
		if d is Dictionary: sv.merge(d,true)
	sv.car=int(sv.car); sv.map=int(sv.map); gi=sv.car

func _save():
	var f=FileAccess.open("user://save.json",FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(sv))

func stats(i):
	var c=cars[i]; var u=sv.up.get(str(i),[0,0,0])
	return {"a":c.a*(1+.07*u[0]),"m":c.m*(1+.04*u[0]),"g":c.g*(1+.06*u[1]),"t":c.t*(1+.03*u[1]),"n":1.0+.25*u[2]}

func _env():
	env=Environment.new(); var sky=Sky.new(); psm=ProceduralSkyMaterial.new(); sky.sky_material=psm
	env.sky=sky; env.background_mode=Environment.BG_SKY; env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES; env.glow_enabled=true; env.glow_bloom=.08; env.ssao_enabled=true
	env.fog_enabled=true; env.adjustment_enabled=true; env.adjustment_saturation=1.15; env.adjustment_contrast=1.08
	var we=WorldEnvironment.new(); we.environment=env; add_child(we)
	sun=DirectionalLight3D.new(); sun.shadow_enabled=true; sun.directional_shadow_max_distance=170.0
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.shadow_blur=1.5
	sun.rotation_degrees=Vector3(-52,35,0); add_child(sun)
	cam=Camera3D.new(); cam.far=700.0; cam.fov=64.0; add_child(cam)
	world=Node3D.new(); add_child(world)

func smat(col,met=0.0,rg=.5,em=0.0):
	var m=StandardMaterial3D.new(); m.albedo_color=col; m.metallic=met; m.roughness=rg
	if em>0.0:
		m.emission_enabled=true; m.emission=col; m.emission_energy_multiplier=em
	return m

func cyl(tr,br,hh):
	var c=CylinderMesh.new(); c.top_radius=tr; c.bottom_radius=br; c.height=hh; c.radial_segments=24; return c

func mnode(m,mt):
	var n=MeshInstance3D.new(); n.mesh=m; n.material_override=mt; return n

func box(p,s,ps,mt):
	var b=BoxMesh.new(); b.size=s; var m=mnode(b,mt); m.position=ps; p.add_child(m); return m

func _o(x,z,r,k,col):
	var n
	match k:
		"c": n=mnode(cyl(.05,.6,1.1),smat(Color(1,.45,.1))); n.position.y=.55
		"p": n=mnode(cyl(1.1,1.1,5.0),smat(col,0,.4,2.5)); n.position.y=2.5
		"r":
			var sm=SphereMesh.new(); sm.radius=r; sm.height=r*1.4; n=mnode(sm,smat(col,0,.9)); n.position.y=r*.3
		"t": n=mnode(cyl(0,2.0,5.0),smat(col,0,.8)); n.position.y=2.5
		_: n=mnode(cyl(r,r,.6),smat(col,0,.8)); n.position.y=.3
	n.position.x=x; n.position.z=z; world.add_child(n); obs.append({"p":Vector3(x,0,z),"r":r})

func _far(x,z):
	if Vector2(x,z).distance_to(Vector2(0,-R*.75))<16.0: return false
	for g in gates:
		if Vector2(x,z).distance_to(Vector2(g.x,g.z))<10.0: return false
	return true

func _build_map():
	for c in world.get_children(): c.queue_free()
	obs.clear(); gates.clear(); gate_nodes.clear()
	var i=int(sv.map); R=60.0+float((i*37)%71)
	var gc=Color(GC[i]); var sk=Color(SK[i]); var night=sk.v<.3
	psm.sky_top_color=sk.darkened(.3); psm.sky_horizon_color=sk; psm.ground_horizon_color=sk; psm.ground_bottom_color=sk.darkened(.5)
	env.fog_light_color=sk; env.fog_density=.003; env.ambient_light_energy=(.5 if night else 1.0); env.glow_intensity=(1.4 if night else .7)
	sun.light_energy=(.3 if night else 1.2); sun.light_color=(Color(.6,.7,1.0) if night else Color(1,.95,.85))
	var gm=smat(gc.lightened(.5),0,.9); var nt=NoiseTexture2D.new(); nt.noise=FastNoiseLite.new(); nt.seamless=true
	gm.albedo_texture=nt; gm.uv1_triplanar=true; gm.uv1_scale=Vector3.ONE*.03
	var g=mnode(cyl(R,R,.4),gm); g.position.y=-.2; world.add_child(g)
	var wm=smat((Color(1,.2,.6) if night else sk.lightened(.3)),0,.5,(2.5 if night else 0.0))
	for k in 64:
		var a=k*TAU/64.0; var b=BoxMesh.new(); b.size=Vector3(TAU*R/64.0+.3,1.6,.8)
		var w=mnode(b,wm); w.position=Vector3(sin(a)*(R+.4),.8,cos(a)*(R+.4)); w.rotation.y=a; world.add_child(w)
	for k in 8:
		var a=PI+(k+1)*TAU/8.0; var gp=Vector3(sin(a)*R*.62,0,cos(a)*R*.62); gates.append(gp)
		var gmat=smat(Color(.2,1,.4,.3),0,.5,3.0); gmat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		var gn=mnode(cyl(4,4,9),gmat); gn.position=gp+Vector3(0,4.5,0); gn.visible=false; world.add_child(gn); gate_nodes.append(gn)
	var rng=RandomNumberGenerator.new(); rng.seed=i*7919+13
	var cc=[Color(.5,.5,.55),Color(.2,.6,.9),Color(.75,.45,.25),Color(.15,.5,.2),Color(.9,.2,.6)][i%5]
	match i%5:
		0:
			for k in 16: _o(sin(k*TAU/16.0)*R*.55,cos(k*TAU/16.0)*R*.55,.7,"c",cc)
			_o(0,0,R*.16,"i",cc)
		1:
			for k in 18: _o(sin(k*TAU/18.0)*R*.5,cos(k*TAU/18.0)*R*.5,1.1,"p",(Color(1,.2,.6) if k%2==0 else Color(.2,1,.9)))
			for k in 20: _o(sin(k*TAU/20.0)*R*.8,cos(k*TAU/20.0)*R*.8,.7,"c",cc)
		2,3:
			var rock=(i%5==2)
			for k in (24 if rock else 34):
				var a=rng.randf()*TAU; var d=12.0+rng.randf()*(R-26.0); var x=sin(a)*d; var z=cos(a)*d
				if _far(x,z): _o(x,z,(1.5+rng.randf()*2.5 if rock else 1.4),("r" if rock else "t"),cc)
		4:
			for sx in [-1,1]: _o(sx*R*.3,0,R*.2,"i",cc)
			for k in 10: _o(sin(k*TAU/10.0)*R*.72,cos(k*TAU/10.0)*R*.72,.7,"c",cc)

func mk_car(c):
	var n=Node3D.new(); var L=c.d[0]; var W=c.d[1]; var H=c.d[2]; var cu=sv.cust
	var paint=smat(Color.from_hsv((c.h if cu.h<0.0 else cu.h),.8,.9),.7,.25); paint.clearcoat_enabled=true; paint.clearcoat=1.0
	var glass=smat(Color(.08,.12,.18),.3,.05)
	box(n,Vector3(W,H*.5,L),Vector3(0,.35+H*.25,0),paint)
	box(n,Vector3(W*.82,H*.42,L*.45),Vector3(0,.35+H*.7,-L*.05),glass)
	if c.cl=="Muscle": box(n,Vector3(W*.3,.12,L*.18),Vector3(0,.35+H*.53,L*.28),paint)
	if c.cl=="Super" or cu.sp:
		box(n,Vector3(W*.9,.08,.5),Vector3(0,.35+H*.5+.4,-L*.46),paint)
		for sx in [-1,1]: box(n,Vector3(.08,.4,.2),Vector3(sx*W*.3,.35+H*.5+.2,-L*.46),paint)
	var rim=[Color(.1,.1,.1),Color(.85,.85,.9),Color(1,.75,.1)][int(cu.w)%3]
	for sx in [-1,1]:
		for sz in [-1,1]:
			var w=Node3D.new(); w.position=Vector3(sx*W*.5,.36,sz*L*.32); n.add_child(w)
			var t=mnode(cyl(.36,.36,.3),smat(Color(.05,.05,.05),0,.9)); t.rotation.z=PI/2; w.add_child(t)
			var r=mnode(cyl(.24,.24,.32),smat(rim,.9,.25)); r.rotation.z=PI/2; w.add_child(r)
		box(n,Vector3(.4,.15,.08),Vector3(sx*W*.3,.35+H*.35,L*.5),smat(Color(1,.95,.7),0,.3,4.0))
		box(n,Vector3(.4,.12,.08),Vector3(sx*W*.3,.35+H*.35,-L*.5),smat(Color(1,.1,.1),0,.3,3.0))
	var sl=SpotLight3D.new(); sl.position=Vector3(0,.8,L*.5); sl.rotation.y=PI; sl.spot_range=40.0; sl.spot_angle=35.0; sl.light_energy=3.0; n.add_child(sl)
	if cu.gl:
		var ol=OmniLight3D.new(); ol.position=Vector3(0,.2,0); ol.light_color=Color.from_hsv(fmod((c.h if cu.h<0.0 else cu.h)+.5,1.0),.9,1.0); ol.light_energy=3.0; ol.omni_range=6.0; n.add_child(ol)
	return n

func _spawn_car(i):
	if car: car.queue_free()
	car=mk_car(cars[i]); car.position=Vector3(0,0,-R*.75); add_child(car)
	smoke=CPUParticles3D.new(); smoke.emitting=false; smoke.amount=40; smoke.lifetime=.8; smoke.local_coords=false
	smoke.direction=Vector3.UP; smoke.spread=30.0; smoke.gravity=Vector3(0,.8,0); smoke.initial_velocity_min=.5; smoke.initial_velocity_max=1.5
	smoke.scale_amount_min=.6; smoke.scale_amount_max=1.4; smoke.position=Vector3(0,.3,-cars[i].d[0]*.5)
	var sm=SphereMesh.new(); sm.radius=.4; sm.height=.8; var mt=smat(Color(.9,.9,.9,.45)); mt.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; mt.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material=mt; smoke.mesh=sm; car.add_child(smoke)

func btn(p,t,cb,w=300,hh=72):
	var b=Button.new(); b.text=t; b.custom_minimum_size=Vector2(w,hh); b.add_theme_font_size_override("font_size",30); b.pressed.connect(cb); p.add_child(b); return b

func lab(p,t,s=28):
	var l=Label.new(); l.text=t; l.add_theme_font_size_override("font_size",s); l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size",8); l.add_theme_color_override("font_outline_color",Color.BLACK); p.add_child(l); return l

func panel():
	var v=VBoxContainer.new(); v.add_theme_constant_override("separation",10); ui.add_child(v); return v

func place(c):
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT,Control.PRESET_MODE_MINSIZE,30); c.grow_vertical=Control.GROW_DIRECTION_BOTH

func mk_touch(k,txt):
	var t=TouchScreenButton.new(); var gt=GradientTexture2D.new(); gt.width=160; gt.height=160; gt.fill=GradientTexture2D.FILL_RADIAL
	gt.fill_from=Vector2(.5,.5); gt.fill_to=Vector2(1,.5); var gr=Gradient.new(); gr.colors=PackedColorArray([Color(1,1,1,.5),Color(1,1,1,.06)]); gt.gradient=gr
	t.texture_normal=gt; t.passby_press=true
	t.pressed.connect(func(): inp[k]=true)
	t.released.connect(func(): inp[k]=false)
	var l=Label.new(); l.text=txt; l.position=Vector2(28,56); l.add_theme_font_size_override("font_size",28); t.add_child(l)
	ui.add_child(t); tbs[k]=t

func lay():
	var v=get_viewport().get_visible_rect().size
	tbs.l.position=Vector2(30,v.y-190); tbs.r.position=Vector2(230,v.y-190)
	tbs.g.position=Vector2(v.x-200,v.y-190); tbs.b.position=Vector2(v.x-390,v.y-170); tbs.n.position=Vector2(v.x-200,v.y-370)

func _ui():
	ui=CanvasLayer.new(); add_child(ui)
	menu=panel(); lab(menu,"DRIFT MASTER",64); lcoins=lab(menu,""); lsel=lab(menu,"",26); lres=lab(menu,"")
	btn(menu,"SCORE ATTACK",start.bind(0)); btn(menu,"TIME ATTACK",start.bind(1)); btn(menu,"FREE RIDE",start.bind(2)); btn(menu,"GARAGE",_to_garage)
	var hb=HBoxContainer.new(); menu.add_child(hb); btn(hb,"< MAP",chmap.bind(-1),148,60); btn(hb,"MAP >",chmap.bind(1),148,60); place(menu)
	garage=panel(); lgar=lab(garage,"",28)
	var a=HBoxContainer.new(); garage.add_child(a); btn(a,"< PREV",gcar.bind(-1),148,60); btn(a,"NEXT >",gcar.bind(1),148,60)
	bbuy=btn(garage,"SELECT",buysel,300,64)
	var u=HBoxContainer.new(); garage.add_child(u); btn(u,"ENGINE",upg.bind(0),148,60); btn(u,"TIRES",upg.bind(1),148,60); btn(u,"NITRO",upg.bind(2),148,60)
	var c=HBoxContainer.new(); garage.add_child(c); btn(c,"COLOR",cust.bind("h"),112,60); btn(c,"WHEELS",cust.bind("w"),112,60); btn(c,"WING",cust.bind("sp"),112,60); btn(c,"GLOW",cust.bind("gl"),112,60)
	btn(garage,"BACK",_to_menu,300,64); place(garage)
	hud=Label.new(); hud.add_theme_font_size_override("font_size",30); hud.add_theme_constant_override("outline_size",8); hud.add_theme_color_override("font_outline_color",Color.BLACK)
	hud.position=Vector2(24,16); ui.add_child(hud)
	mk_touch("l","<"); mk_touch("r",">"); mk_touch("g","GAS"); mk_touch("b","DRIFT"); mk_touch("n","NOS")
	get_viewport().size_changed.connect(lay); lay()

func _show(w):
	menu.visible=(w=="menu"); garage.visible=(w=="garage"); hud.visible=(w=="hud")
	for t in tbs.values(): t.visible=(w=="hud")
	lcoins.text="COINS %d"%sv.coins
	lsel.text="%s  |  %s"%[cars[sv.car].n,MAPN[sv.map]]
	if w=="garage": _gar()

func _to_garage():
	gi=sv.car; _spawn_car(gi); _show("garage")

func _to_menu():
	_spawn_car(sv.car); _show("menu")

func chmap(d):
	sv.map=posmod(sv.map+d,MAPN.size()); _build_map(); _spawn_car(sv.car); _save(); _show("menu")

func gcar(d):
	gi=posmod(gi+d,cars.size()); _spawn_car(gi); _gar()

func _gar():
	var c=cars[gi]; var own=sv.own.has(gi); var u=sv.up.get(str(gi),[0,0,0]); var st=stats(gi)
	lgar.text="%s  [%s]  %d/%d\nACC %d  TOP %d  GRIP %.1f\nENG %d  TYR %d  NOS %d\n%s"%[c.n,c.cl,gi+1,cars.size(),st.a,st.m,st.g,u[0],u[1],u[2],("OWNED" if own else "PRICE %d"%c.p)]
	bbuy.text=("SELECT" if own else "BUY %d"%c.p); lcoins.text="COINS %d"%sv.coins

func buysel():
	if sv.own.has(gi): sv.car=gi
	elif sv.coins>=cars[gi].p:
		sv.coins-=cars[gi].p; sv.own.append(gi); sv.car=gi
	_save(); _gar()

func upg(k):
	var key=str(gi); var u=sv.up.get(key,[0,0,0])
	if not sv.own.has(gi) or u[k]>=5: return
	var cost=400+int(u[k])*350
	if sv.coins<cost:
		lgar.text+="\nNeed %d coins"%cost; return
	sv.coins-=cost; u[k]=int(u[k])+1; sv.up[key]=u; _save(); _gar()

func cust(k):
	match k:
		"h": sv.cust.h=fmod(maxf(sv.cust.h,0.0)+.07,1.0)
		"w": sv.cust.w=(int(sv.cust.w)+1)%3
		_: sv.cust[k]=not sv.cust[k]
	_save(); _spawn_car(gi)

func start(m):
	mode=m; _build_map(); _spawn_car(sv.car); pos=Vector3(0,0,-R*.75); vel=Vector3.ZERO; h=0.0
	tot=0.0; cur=0.0; mult=1; dtm=0.0; idle=0.0; tleft=90.0; ttime=0.0; gate=0; nitro=1.0; shake=0.0
	if m==1: gate_nodes[0].visible=true
	cam.position=pos+Vector3(0,3.2,-7.0); playing=true; lres.text=""; _show("hud")

func _finish():
	playing=false
	if cur>0.0:
		tot+=cur; cur=0.0
	var r=0; var t=""; var key=str(sv.map)+"_"+str(mode)
	if mode==0:
		r=int(tot/8.0*(1.0+sv.map*.04))
		if tot>float(sv.best.get(key,0)):
			sv.best[key]=int(tot); t="NEW BEST!  "
		t+="Score %d"%int(tot)
	elif mode==1:
		r=int(maxf(80.0,800.0-ttime*6.0))
		if ttime<float(sv.best.get(key,9999.0)): sv.best[key]=ttime; t="NEW BEST!  "
		t+="Time %.1fs"%ttime
	sv.coins+=r; _save(); lres.text="%s   +%d coins"%[t,r]; _spawn_car(sv.car); _show("menu")

func _physics_process(dt):
	if not playing: return
	var st=stats(sv.car)
	var lf=inp.l or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var rt=inp.r or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	var gas=inp.g or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var brk=inp.b or Input.is_key_pressed(KEY_SPACE)
	var nit=inp.n or Input.is_key_pressed(KEY_SHIFT)
	var f=Vector3(sin(h),0,cos(h)); var rv=Vector3(-cos(h),0,sin(h))
	var fs=vel.dot(f); var lat=vel.dot(rv)
	nitro_on=nit and nitro>.02 and gas
	nitro=(maxf(0.0,nitro-dt*.35) if nitro_on else minf(1.0,nitro+dt*.08))
	var mx=st.m*(1.35 if nitro_on else 1.0); var ac=st.a*((1.0+st.n*.8) if nitro_on else 1.0)
	if gas and fs<mx: fs+=ac*dt
	elif not gas: fs=move_toward(fs,0.0,6.0*dt)
	if brk: fs=move_toward(fs,0.0,14.0*dt)
	fs*=1.0-.1*dt
	var s=(1.0 if lf else 0.0)-(1.0 if rt else 0.0)
	h+=s*st.t*clampf(fs/9.0,-1.0,1.0)*dt*(1.3 if brk else 1.0)
	lat*=exp(-st.g*(.2 if brk else 1.0)*dt)
	vel=f*fs+rv*lat; pos+=vel*dt
	var sp=vel.length(); var hit=false
	if pos.length()>R-2.5:
		var nn=pos.normalized(); pos=nn*(R-2.5); vel-=nn*vel.dot(nn)*1.6; hit=true
	for o in obs:
		var dd=pos-o.p; dd.y=0.0; var ds=dd.length()
		if ds<o.r+1.9:
			var nn=dd/maxf(ds,.01); pos=o.p+nn*(o.r+1.9); vel-=nn*vel.dot(nn)*1.5; vel*=.8; hit=true
	if hit and sp>8.0:
		cur=0.0; dtm=0.0; mult=1; shake=.4; Input.vibrate_handheld(50)
	var slip=absf(lat)/maxf(sp,1.0)
	if sp>12.0 and slip>.25:
		dtm+=dt; idle=0.0; mult=mini(1+int(dtm/1.5),6); cur+=sp*slip*dt*3.0*mult; smoke.emitting=true
	else:
		smoke.emitting=false; idle+=dt
		if idle>.7:
			tot+=cur; cur=0.0; dtm=0.0; mult=1
	car.position=pos; car.rotation.y=h; car.rotation.z=clampf(-lat*.004,-.1,.1)
	if mode==0:
		tleft-=dt
		if tleft<=0.0: _finish()
	elif mode==1:
		ttime+=dt
		var gp=gates[gate]
		if Vector2(pos.x-gp.x,pos.z-gp.z).length()<6.0:
			gate_nodes[gate].visible=false; gate+=1
			if gate>=gates.size(): _finish()
			else: gate_nodes[gate].visible=true

func _process(dt):
	var sp=vel.length()
	if playing:
		var f=Vector3(sin(h),0,cos(h)); var tg=pos-f*(7.0+sp*.03)+Vector3(0,3.2,0)
		cam.position=cam.position.lerp(tg,minf(1.0,dt*7.0))+Vector3(randf()-.5,randf()-.5,0)*shake*.3
		cam.look_at(pos+f*5.0+Vector3(0,.8,0))
		cam.fov=lerpf(cam.fov,64.0+sp*.45+(8.0 if nitro_on else 0.0),dt*4.0)
		shake=maxf(0.0,shake-dt)
		var info="FREE RIDE"
		if mode==0: info="TIME %d"%ceili(tleft)
		elif mode==1: info="GATE %d/8   %.1fs"%[gate,ttime]
		hud.text="%s\nSCORE %d  +%d  x%d\n%d km/h   NITRO %d%%"%[info,int(tot),int(cur),mult,int(sp*3.6),int(nitro*100)]
		if mode==2 and Input.is_key_pressed(KEY_ESCAPE): _finish()
	else:
		orbit+=dt*.35; var c=car.position
		cam.position=c+Vector3(sin(orbit)*7.5,2.6,cos(orbit)*7.5); cam.look_at(c+Vector3(0,.7,0))

func _selftest():
	for m in [0,1,2]:
		start(m); inp.g=true; inp.l=(m!=1); inp.b=(m==0)
		for k in 900:
			_physics_process(1.0/60.0); _process(1.0/60.0)
		print("mode ",m," tot ",int(tot)," speed ",int(vel.length())," pos ",pos)
		playing=false
	for i in MAPN.size():
		sv.map=i; _build_map()
	for i in cars.size(): _spawn_car(i)
	sv.map=3; start(0); tleft=.01; _physics_process(.02); print("finish -> ",lres.text," coins ",sv.coins)
	print("SELFTEST OK cars=",cars.size()," maps=",MAPN.size()); get_tree().quit()
