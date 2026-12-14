extends Node2D

const WHITE = Color("fff5dc")
const SEA = Color("64f4cf")
const GOLD = Color("ffc369")
const ROSE = Color("ff8299")
const BLUE = Color("8ec7dc")
const INK = Color("06162c")
const COLORS = [BLUE, GOLD, ROSE, SEA]
const BINS = [2.0,1.0,1.5,1.0,1.0,1.5,1.0,2.0]
const GOALS = [450,1050,1800,2700,3900,5400,7300,9800]
const NAMES = ["Sunlit Shelf","Amber Cove","The Narrows","Lantern Garden","Moon Drift","Riptide","Crown Trench","Heart of the Sea"]
const RULES = [
	"Aim and click to drop. Hit pegs to grow their value.",
	"The golden bay triples your haul and moves after each dive.",
	"The current changes direction each dive. Watch the arrows.",
	"Strike two different glowing rings to relight the garden.",
	"Every other row drifts sideways. Time your drop.",
	"Moving rows meet a reversing current. Watch the arrows.",
	"Light three rings and chase the moving golden bay.",
	"Light four rings amid drifting rows and currents. Find the golden bay!"]
const TINTS = ["144962","865032","175781","543a78","20566d","363873","713253","12635b"]
const NEED = [0,0,0,2,0,0,3,4]
const RINGS = [1,6,10,16,20,25,31,36,40,46,50,55,61,66]
var checkpoint = {}
var lit = []
var retries = 0
var paused_mode = ""
var drift = 0.0
var failed_save = false
var path = "user://voyage_v1"

const GIFTS = [
	["Rich soil","Growth adds 3 more"],
	["Moon jelly","Start with +0.5×"],
	["Gold rush","Gold pays 25 more"],
	["Double tide","Two extra pushes"],
	["Deep pockets","One extra pearl"],
	["Soft landing","All bays gain +0.5×"],
	["Reef heart","Every hit adds 4"],
	["Starfish","Stars add +0.5× more"],
	["Tide pool","Tide pegs pay 30 more"],
	["Sea glass","Plain pegs pay 10 more"]]
var face = SystemFont.new()
var title = SystemFont.new()
var pegs = []
var gifts = []
var choices = []
var mode = "aim"
var stage = 0
var score = 0
var total = 0
var best = 0
var left = 4
var aim = 621.0
var pos = Vector2.ZERO
var vel = Vector2.ZERO
var pushes = 2
var base = 0
var mult = 1.0
var accumulator = 0.0
var elapsed = 0.0
var time = 0.0
var delay = 0.0
var last = 0
var bay = -1
var effects = []
var trail = []
var muted = false
var testing = "--test" in OS.get_cmdline_user_args()

func _ready():
	face.font_names = ["Segoe UI","Arial","DejaVu Sans"]
	face.font_weight = 650
	title.font_names = ["Georgia","Liberation Serif","DejaVu Serif"]
	title.font_weight = 700
	if testing:
		seed(41)
	elif FileAccess.file_exists("user://record"):
		best = FileAccess.open("user://record", FileAccess.READ).get_32()
	reset()
	if testing:
		test_runs()
	else:
		load_game()
		if mode == "aim":
			mode = "map"

func reset():
	stage = 0
	retries = 0
	total = 0
	score = 0
	left = 4
	gifts.clear()
	pegs.clear()
	effects.clear()
	last = 0
	aim = 621
	for row in 9:
		var types = [1,2,3,0,0,0,0]
		if row%2 == 0:
			types.append(0)
		types.shuffle()
		for i in types.size():
			pegs.append({"id":pegs.size(),"p":Vector2(377.5+i*75+37.5*(row%2),185+row*58),"kind":types[i],"level":0,"hit":false,"pulse":0.0})
	begin_level()

func begin_level():
	score = 0
	left = capacity()
	lit.clear()
	last = 0
	drift = 0
	effects.clear()
	prepare()
	checkpoint = snapshot()
	mode = "map"

func capacity():
	return 4 + int(4 in gifts) + retries

const FIELDS = ["stage","total","score","left","last","gifts","pegs","lit","retries","choices","mode","drift","base","mult","pushes","aim"]

func snapshot():
	var data = {}
	for field in FIELDS:
		data[field] = get(field)
	return data.duplicate(true)

func restore(data):
	var copy = data.duplicate(true)
	for field in FIELDS:
		set(field,copy[field])
	effects.clear()
	trail.clear()
	bay = -1

func save_game():
	if testing and path.begins_with("user:"):
		return
	var file = FileAccess.open(path,FileAccess.WRITE)
	failed_save = file == null
	if file:
		file.store_var([checkpoint,snapshot(),best,muted])
		file.close()

func load_game():
	if not FileAccess.file_exists(path):
		return
	var file = FileAccess.open(path,FileAccess.READ)
	if file:
		var data = file.get_var()
		if data is Array and data.size() == 4 and data[0] is Dictionary and data[1] is Dictionary and data[0].has_all(FIELDS) and data[1].has_all(FIELDS):
			checkpoint = data[0]
			restore(data[1])
			best = maxi(best,data[2])
			muted = data[3]

func retry():
	restore(checkpoint)
	retries = mini(retries+1,2)
	begin_level()
	save_game()

func dive_number():
	return capacity()-left-int(mode in ["fall","bank"])

func golden():
	return (stage+3*dive_number())%8 if stage in [1,6,7] else -1

func current():
	if stage not in [2,5,7]:
		return 0
	return 1 if dive_number()%2 == 0 else -1

func shift_rows(dt):
	if stage not in [4,5,7]:
		return
	drift += dt
	for row in [1,3,5,7]:
		var offset = 31*sin(drift*1.8+row)
		for col in 7:
			pegs[ceili(row*7.5)+col].p.x = 415+75*col+offset

func prepare():
	mode = "aim"
	bay = -1
	base = 0
	mult = 1.5 if 1 in gifts else 1.0
	pushes = 4 if 3 in gifts else 2
	trail.clear()
	for peg in pegs:
		peg.hit = false

func drop():
	mode = "fall"
	accumulator = 0.0
	left -= 1
	elapsed = 0
	pos = Vector2(aim,104)
	vel = Vector2.ZERO
	tone(420)

func steer(side):
	if mode == "fall" and pushes > 0:
		pushes -= 1
		vel.x = side*255
		vel.y = min(vel.y,75)
		tone(280)
		pop(pos,"«" if side < 0 else "»",SEA)

func pop(p,s,c):
	if not testing:
		effects.append([p,s,c,0.85])

func hit(peg):
	peg.hit = true
	peg.pulse = 1.0
	var points = 5 + peg.level*(8 if 0 in gifts else 5) + (4 if 6 in gifts else 0)
	peg.level = mini(4,peg.level+1)
	var extra = ""
	if NEED[stage] and peg.id in RINGS and peg.id not in lit:
		lit.append(peg.id)
		pop(peg.p+Vector2(0,42),"Lit!",GOLD)
	match peg.kind:
		0:
			if 9 in gifts:
				points += 10
		1: points += 45 if 2 in gifts else 20
		2:
			mult += 1.0 if 7 in gifts else 0.5
			extra = "  +1×" if 7 in gifts else "  +0.5×"
		3:
			if 8 in gifts:
				points += 30
			pushes += 1
			extra = "  +1 tide"
	base += points
	pop(peg.p,"+"+str(points)+extra,COLORS[peg.kind])
	tone(330*pow(2.0,[0,2,4,7,9,12,14,16][trail_notes%8]/12.0))
	trail_notes += 1

var trail_notes = 0

func step(dt):
	shift_rows(dt)
	elapsed += dt
	if pos.y > 300 and pos.y < 475:
		vel.x += current()*320*dt
	vel.y = minf(440,vel.y+760*dt)
	pos += vel*dt
	if pos.x < 351 or pos.x > 929:
		vel.x *= -0.82
		pos.x = clampf(pos.x,351,929)
	var row = roundi((pos.y-185)/58)
	for index in range(maxi(0,row*15/2),mini(pegs.size(),row*15/2+9)):
		var peg = pegs[index]
		var delta = pos-peg.p
		if delta.length_squared() >= 529 or peg.hit:
			continue
		var normal = delta.normalized()
		pos = peg.p+normal*23
		if vel.dot(normal)<0:
			vel = vel.bounce(normal)*0.74
		if abs(vel.x)<36:
			vel.x += 46 if normal.x>=0 else -46
		hit(peg)
	if pos.y >= 701 or elapsed > 14:
		bay = clampi(int((pos.x-340)/75),0,7)
		last = roundi(base*mult*landing(bay))
		score += last
		total += last
		mode = "bank"
		delay = 1.15
		tone(880)
		pop(Vector2(377.5+75*bay,678),"+"+str(last),GOLD)

func landing(i):
	return (3.0 if i == golden() else BINS[i])+(0.5 if 5 in gifts else 0)

func settle():
	if score >= GOALS[stage] and lit.size() >= NEED[stage]:
		if stage == GOALS.size()-1:
			mode = "won"
		else:
			mode = "draft"
			choices.clear()
			for i in GIFTS.size():
				if i not in gifts:
					choices.append(i)
			choices.shuffle()
			choices.resize(3)
	elif left == 0:
		mode = "lost"
	else:
		prepare()
	best = maxi(best,total)
	save_game()

func pick(i):
	gifts.append(choices[i])
	stage += 1
	retries = 0
	tone(660)
	begin_level()
	save_game()

func _input(e):
	if e is InputEventMouseMotion and mode == "aim" and abs(e.position.x-640)<300:
		aim = clampf(e.position.x,354,926)
	var key = e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var click = e is InputEventMouseButton and e.button_index == 1 and e.pressed
	if key == KEY_M:
		muted = not muted
	if key == KEY_ESCAPE and mode in ["aim","fall","bank","map","pause"]:
		if mode == "pause":
			mode = paused_mode
		else:
			paused_mode = mode
			mode = "pause"
		return
	var action = key in [KEY_ENTER,KEY_SPACE] or (click and Rect2(485,555,310,62).has_point(e.position))
	if mode == "pause":
		if action:
			mode = paused_mode
		return
	if mode == "map":
		if action:
			prepare()
			save_game()
		return
	if mode == "draft":
		for i in 3:
			if key == KEY_1+i or (click and card(i).has_point(e.position)):
				pick(i)
				return
	elif mode in ["lost","won"]:
		if key == KEY_R or action:
			if mode == "lost":
				retry()
			else:
				reset()
				save_game()
	elif mode == "aim":
		if click and abs(e.position.x-640)<300:
			aim = clampf(e.position.x,354,926)
			drop()
		elif key == KEY_SPACE:
			drop()
	elif mode == "fall":
		if click:
			steer(-1 if e.position.x < 640 else 1)
		elif key in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT]:
			steer(-1 if key in [KEY_A,KEY_LEFT] else 1)

func _process(dt):
	time += dt
	if mode == "aim":
		shift_rows(dt)
		aim = clampf(aim+Input.get_axis("ui_left","ui_right")*310*dt,354,926)
	elif mode == "fall":
		trail.push_front(pos)
		if trail.size()>14:
			trail.pop_back()
		accumulator += minf(dt,0.1)
		while accumulator >= 1.0/240 and mode == "fall":
			accumulator -= 1.0/240
			step(1.0/240)
	elif mode == "bank":
		delay -= dt
		if delay <= 0:
			settle()
	for peg in pegs:
		peg.pulse = maxf(0,peg.pulse-dt*2)
	for fx in effects:
		fx[3] -= dt
		fx[0].y -= dt*54
	while effects.size() and effects[0][3]<=0:
		effects.pop_front()
	queue_redraw()

func tone(freq):
	if muted or testing:
		return
	var sound = AudioStreamWAV.new()
	sound.mix_rate = 22050
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes = PackedByteArray()
	bytes.resize(13230)
	for i in 6615:
		var t = i/22050.0
		bytes.encode_s16(i*2,int(6200*sin(TAU*freq*t)*exp(-16*t)*minf(1,t*180)))
	sound.data = bytes
	var player = AudioStreamPlayer.new()
	add_child(player)
	player.stream = sound
	player.finished.connect(player.queue_free)
	player.play()

func label(x,y,s,size,c=WHITE,serif=false):
	var f = title if serif else face
	draw_string(f,Vector2(round(x-f.get_string_size(s,0,-1,size).x/2),y),s,0,-1,size,c)

func box(r,c,b=Color.TRANSPARENT,radius=14):
	var style = StyleBoxFlat.new()
	style.bg_color = c
	style.border_color = b
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	draw_style_box(style,r)

func glow(p,r,c):
	for i in range(5,0,-1):
		draw_circle(p,r*i/5,Color(c,0.055))

func star(p,r,c,n=4):
	var pts = PackedVector2Array()
	for j in n*2:
		pts.append(p+Vector2.UP.rotated(j*PI/n)*r*(1 if j%2==0 else 0.42))
	draw_colored_polygon(pts,c)

func ocean():
	for i in 100:
		draw_rect(Rect2(0,i*8,1280,8),Color(TINTS[stage]).lerp(Color("040e22"),pow(i/100.0,0.65)))
	for i in 10:
		var x = i*151
		draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+50,0),Vector2(x-210,740)]),Color(SEA,0.025))
	for i in 90:
		var p = Vector2((i*379)%1280,800-fmod(i*179+time*(7+i%13),810))
		draw_circle(p,1+i%4,Color(BLUE,0.24),false,1,true)
	for side in [0,1]:
		for i in 22:
			var p = Vector2(side*1280+(1-2*side)*i*15,820)
			var h = 45+fmod(i*71,155)*(1-i/24.0)
			var c = [Color("0c3950"),Color("135065"),Color("08283d")][i%3]
			for j in 9:
				var q = p+Vector2(5*sin(j*0.6+i+time*0.8),-h/9)
				draw_line(p,q,c,6,true)
				draw_line(q,q+Vector2(13 if j%2 else -13,-17),c,5,true)
				p = q

func pearl(p):
	glow(p,40,SEA)
	draw_circle(p,13,SEA)
	draw_circle(p+Vector2(0,-2),11,Color("c8fff4"))
	draw_circle(p+Vector2(-3,-5),6,Color.WHITE)

func board():
	box(Rect2(334,40,612,720),Color("071d34"),Color("39778a"),30)
	box(Rect2(341,47,598,706),Color("09273e"),Color("104056"),24)
	if current():
		draw_rect(Rect2(342,300,596,175),Color(SEA,0.06))
		for j in 8:
			label(378+j*74+8*sin(time*3),397,"»" if current()>0 else "«",32,Color(SEA,0.6))
	for i in 8:
		var x = 377.5+75*i
		var c = GOLD if i == golden() else [BLUE,SEA,GOLD][int(BINS[i]*2)-2]
		if i == golden():
			star(Vector2(x,690),9,GOLD)
			glow(Vector2(x,725),42,GOLD)
		box(Rect2(x-34,701,68,48),c if bay==i else Color(c,0.12),Color(c,0.38),10)
		label(x,733,"%.1f×"%landing(i),20,INK if bay==i else c)
	for peg in pegs:
		var p = peg.p
		var c = COLORS[peg.kind]
		if NEED[stage] and peg.id in RINGS:
			if peg.id in lit:
				star(p+Vector2(16,-14),7,SEA)
			else:
				draw_circle(p,20+sin(time*4),GOLD,false,2.5,true)
		if peg.hit:
			draw_circle(p,7,Color(c,0.4),false,2,true)
		else:
			if peg.kind:
				glow(p,26,c)
			draw_circle(p+Vector2(0,4),13,INK)
			draw_circle(p,12,c)
			draw_circle(p+Vector2(0,-2),9,c.lightened(0.24))
			match peg.kind:
				0: draw_circle(p+Vector2(-3,-4),3,WHITE)
				1: star(p,9,INK)
				2: star(p,10,INK,5)
				3: label(p.x,p.y+6,"»",20,INK)
		for j in peg.level:
			draw_circle(p+Vector2((j-(peg.level-1)*0.5)*6,18),2.2,SEA)
		if peg.pulse>0:
			draw_circle(p,12+32*(1-peg.pulse),Color(c,peg.pulse),false,2,true)
	if mode == "aim":
		draw_line(Vector2(360,104),Vector2(920,104),Color(BLUE,0.24),2)
		for i in 4:
			draw_circle(Vector2(aim,127+i*10),2,SEA)
		pearl(Vector2(aim,104+sin(time*3)*2))
		label(640,76,"A I M    •    C L I C K   T O   D R O P",15,SEA)
	elif mode == "fall":
		for i in trail.size():
			draw_circle(trail[i],10-i*0.6,Color(SEA,0.19))
		pearl(pos)
		label(640,76,"‹    A      •      PUSH      •      D    ›",16,SEA)
	for fx in effects:
		label(fx[0].x,fx[0].y-12,fx[1],19,Color(fx[2],minf(1,fx[3]*3)))

func _draw():
	ocean()
	board()
	star(Vector2(167,60),19,GOLD)
	label(167,123,"Pearlfall",54,WHITE,true)
	label(167,166,"%d / 8    %s"%[stage+1,NAMES[stage]],19,SEA)
	box(Rect2(36,202,262,249),Color(INK,0.78),Color(BLUE,0.24),22)
	label(167,242,"REEF SCORE",16,BLUE)
	label(167,300,str(score),51,GOLD,true)
	label(167,330,"of "+str(GOALS[stage]),20)
	box(Rect2(62,350,210,10),Color("244157"))
	if score:
		box(Rect2(62,350,210*minf(1,float(score)/GOALS[stage]),10),SEA)
	label(167,398,"PEARLS LEFT",15,BLUE)
	for i in capacity():
		var p = Vector2(167+(i-(capacity()-1)*0.5)*31,424)
		draw_circle(p,9,WHITE if i<left else Color(BLUE,0.23))
	label(167,489,"R E L I C S",16,SEA)
	if gifts.is_empty():
		label(167,548,"Clear a reef to pick one",18,BLUE)
	for i in gifts.size():
		label(167,520+i*28,GIFTS[gifts[i]][0],21,WHITE,true)
	label(167,740,"Run  %d     •     Best  %d"%[total,best],17,WHITE)
	label(1113,87,"THIS DIVE",17,SEA)
	label(1113,145,"%d × %.1f"%[base,mult],41,WHITE,true)
	label(1113,184,"Last haul   +%d"%last,19,GOLD)
	box(Rect2(980,220,266,120),Color(INK,0.7),Color(SEA,0.32))
	label(1113,261,"Tide pushes   %d"%pushes,23,SEA)
	label(1113,292,"A / D or click either",17)
	label(1113,315,"half during a dive",17)
	for i in 4:
		var p = Vector2(1005,393+44*i)
		draw_circle(p,10,COLORS[i])
		if i==1: star(p,8,INK)
		if i==2: star(p,9,INK,5)
		if i==3: label(p.x,p.y+5,"»",17,INK)
		draw_string(face,p+Vector2(24,6),["All hits  +%d"%(9 if 6 in gifts else 5),"Gold  +%d bonus"%(45 if 2 in gifts else 20),"Star  +%.1f×"%(1 if 7 in gifts else 0.5),"Tide  +1 push"][i],0,-1,18,COLORS[i])
	label(1113,592,"Each hit grows a peg.",18)
	label(1113,620,"+%d per dot on future dives."%(8 if 0 in gifts else 5),17,SEA)
	label(1113,662,"Land in a bay to multiply",16,BLUE)
	label(1113,684,"your dive score.",16,BLUE)
	if NEED[stage]:
		label(640,787,"Rings lit   %d / %d"%[lit.size(),NEED[stage]],20,GOLD)
	else:
		label(640,787,RULES[stage],16,WHITE)
	label(1113,770,"Esc   /   Pause",15,BLUE)
	label(1113,740,"M   /   Sound "+("off" if muted else "on"),16)
	if mode in ["draft","won","lost","map","pause"]:
		overlay()
	if failed_save:
		label(640,30,"Save unavailable • progress is temporary",16,ROSE)

func card(i):
	return Rect2(207+i*294,363,278,154)

func overlay():
	draw_rect(Rect2(0,0,1280,800),Color(INK,0.93))
	star(Vector2(640,182),34,GOLD,5)
	if mode == "draft":
		label(640,270,"Reef cleared",52,WHITE,true)
		label(640,315,"Choose a relic for the rest of the run",21,SEA)
		for i in 3:
			var r = card(i)
			var x = r.get_center().x
			box(r,Color("104058"),GOLD if r.has_point(get_local_mouse_position()) else SEA)
			label(x,403,str(i+1),18,GOLD)
			label(x,450,GIFTS[choices[i]][0],28,WHITE,true)
			label(x,488,GIFTS[choices[i]][1],17,BLUE)
		label(640,584,"Next target   %d   •   Peg growth carries over"%GOALS[stage+1],20)
	else:
		var button = "Dive in"
		if mode == "map":
			label(640,110,"Pearlfall",66,WHITE,true)
			label(640,245,"R E S T O R E   T H E   E I G H T   R E E F S",17,SEA)
			for i in 8:
				var p = Vector2(325+i*90,310+16*sin(i*1.6))
				if i:
					draw_line(p,Vector2(p.x-90,310+16*sin((i-1)*1.6)),Color(BLUE,0.45),2)
				var c = GOLD if i==stage else (SEA if i<stage else BLUE)
				draw_circle(p,22,INK)
				draw_circle(p,22,c,false,2,true)
				if i<stage:
					star(p,13,SEA)
				else:
					label(p.x,p.y+7,str(i+1),19,c)
				if i==stage:
					glow(p,45,GOLD)
			label(640,411,NAMES[stage],44,WHITE,true)
			label(640,457,RULES[stage],21,SEA)
			label(640,507,"%d / %d points     •     %d pearls left"%[score,GOALS[stage],left],22,GOLD)
			if score or left < capacity():
				button = "Continue"
			label(640,673,"A / D to steer     •     Esc to pause     •     Autosaves after each dive",17,BLUE)
		elif mode == "pause":
			label(640,280,"Paused",50,WHITE,true)
			label(640,345,RULES[stage],20,SEA)
			label(640,405,"Click to drop. Push left or right with A / D. The landing bay multiplies your haul.",18)
			label(640,466,"Close the game to leave. Your last completed dive is saved.",17,BLUE)
			button = "Resume"
		else:
			if mode == "won":
				for i in 48:
					star(Vector2((i*157)%1280,fmod(i*53+time*46,800)),4+i%7,Color(GOLD,0.36))
				label(640,277,"All eight reefs restored",50,WHITE,true)
				label(640,341,"The heart beats again. Light returns to the shallows.",22,SEA)
				button = "New voyage"
			else:
				label(640,277,"Out of pearls",50,WHITE,true)
				label(640,341,"Retry with %d pearls. Your relics and starting board are safe."%mini(capacity()+1,6+int(4 in gifts)),20,SEA)
				button = "Retry reef"
			var rings = "    •    %d / %d rings"%[lit.size(),NEED[stage]] if NEED[stage] else ""
			label(640,414,"%s    •    %d / %d points"%[NAMES[stage],score,GOALS[stage]]+rings,21)
			label(640,480,"Voyage   %d      •      Best   %d"%[total,best],24,GOLD)
		box(Rect2(485,555,310,62),SEA)
		label(640,594,button+"    [Enter]",21,INK)

func test_runs():
	var clears = [0,0,0,0,0,0,0,0]
	for run in (0 if "--quick" in OS.get_cmdline_user_args() else 50):
		reset()
		while mode not in ["won","lost"]:
			if mode == "draft":
				pick(0)
			prepare()
			aim = randf_range(375,905)
			drop()
			while mode == "fall":
				step(1.0/240)
			settle()
			if mode in ["draft","won"]:
				clears[stage] += 1
	print("Random run clears: ",clears)
	test_campaign()

func press(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_input(event)

func test_campaign():
	reset()
	path = OS.get_environment("TEMP").path_join("pearlfall-%d.tmp"%OS.get_process_id())
	press(KEY_ENTER)
	press(KEY_SPACE)
	press(KEY_A)
	press(KEY_ESCAPE)
	if mode != "pause" or pushes != 1:
		get_tree().quit(1)
		return
	press(KEY_ESCAPE)
	while mode == "fall":
		step(1.0/240)
	settle()
	var expected = snapshot()
	reset()
	load_game()
	var valid = not failed_save and expected == snapshot()
	retry()
	valid = valid and left == 5 and total == 0 and pegs == checkpoint.pegs
	for turn in 300:
		match mode:
			"map": press(KEY_ENTER)
			"aim":
				aim = randf_range(375,905)
				press(KEY_SPACE)
				while mode == "fall":
					step(1.0/240)
				settle()
			"lost": press(KEY_R)
			"draft": press(KEY_1)
			"won": break
		if turn%5 == 0:
			expected = snapshot()
			reset()
			load_game()
			for field in FIELDS:
				if expected[field] != get(field):
					print("Mismatch: ",field)
			valid = valid and expected == snapshot()
	valid = valid and mode == "won" and gifts.size() == 7 and lit.size() >= 4
	print("Campaign, retry and save checks: ",valid," / ",mode)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	get_tree().quit(0 if valid else 1)
