extends Node2D
const State = preload("res://scripts/workshop_state.gd")
const C = [Color("#e34337"),Color("#f3be3e"),Color("#6acb57"),Color("#32a7e9"),Color("#a260e2"),Color("#ed62af")]
const CAR_BOX = Rect2(342,190,596,420)
const HUB = Vector2(585,365)
const TRAY = Vector2(1015,445)
const WHEEL_SIZE = Vector2(280,230)
const OLD_TYRE_TINT = Color(0.69,0.63,0.55,1.0)
const NEW_TYRE_TINT = Color.WHITE
var job = State.new()
var textures: Dictionary = {}
var sound: AudioStreamPlayer
var sfx: Dictionary = {}
var screen := "home"
var coins := 0
var unlocked := 0
var language := 0
var colour := 0
var mission := 0
var tool := 0
var down := false
var pointer := Vector2.ZERO
var last := Vector2.ZERO
var dragging := false
var wheel_pos := HUB
var paint_texture: ImageTexture
var paint_image: Image
var source_image: Image
var mask_image: Image
var cells: Array[Vector2] = []
var hitboxes: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var clock := 0.0
var shift := 0.0
var reward_wait := 0.0
var selected_kind := "wash"
var sound_enabled := true
var capture_mode := false
var paint_dirty := false
var paint_upload_elapsed := 0.0
var brush_elapsed := 0.0
var active_pointer := -1
var ui_cache: Dictionary = {}
var paint_mask: PackedByteArray = PackedByteArray()
func _ready() -> void:
    for n in ["car","tyre","hub","foam"]:
        textures[n] = load("res://assets/layered/"+n+".png")
    for i in range(6):
        textures["car_%d"%i] = load("res://assets/layered/car_%d.png"%i)
        textures["dirt_%d"%i] = load("res://assets/layered/dirt_%d.png"%i)
    for n in ["garage","wash","wheel","paint"]:
        textures["bay_"+n] = load("res://assets/layered/bay_"+n+".jpg")
    for n in ["spray","sponge","wrench","paint","water","play"]:
        textures["tool_"+n] = load("res://assets/tools/"+n+".svg")
    for n in ["tap","wash","reward"]:
        sfx[n] = load("res://assets/"+n+".wav")
    source_image = textures["car"].get_image()
    mask_image = source_image.duplicate()
    source_image.convert(Image.FORMAT_RGBA8)
    paint_mask.resize(source_image.get_width()*source_image.get_height())
    for y in range(source_image.get_height()):
        for x in range(source_image.get_width()):
            var q = source_image.get_pixel(x,y)
            if q.a>.5 and q.r>q.g*1.35 and q.r>q.b*1.15 and q.s>.37 and (q.h<.065 or q.h>.94):
                paint_mask[y*source_image.get_width()+x]=1
    sound = AudioStreamPlayer.new()
    add_child(sound)
    load_progress()
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture="):
            capture_mode = true
            capture_all(arg.trim_prefix("--capture="))
    queue_redraw()
func t(en: String, ar: String, pt: String) -> String:
    return [en,ar,pt][language]
func load_progress() -> void:
    var cfg = ConfigFile.new()
    if cfg.load("user://layered_progress.cfg") == OK:
        coins = int(cfg.get_value("game","coins",0))
        unlocked = clampi(int(cfg.get_value("game","unlocked",0)),0,24)
        language = clampi(int(cfg.get_value("game","language",0)),0,2)
        sound_enabled = bool(cfg.get_value("game","sound",true))
        colour = clampi(int(cfg.get_value("game","colour",0)),0,5)
func save_progress() -> void:
    if capture_mode:
        return
    var cfg = ConfigFile.new()
    cfg.set_value("game","coins",coins)
    cfg.set_value("game","unlocked",unlocked)
    cfg.set_value("game","language",language)
    cfg.set_value("game","sound",sound_enabled)
    cfg.set_value("game","colour",colour)
    cfg.save("user://layered_progress.cfg")
func play_sfx(n: String) -> void:
    if sound_enabled and sfx.has(n):
        sound.stream = sfx[n]
        sound.play()
func label_at(value: String, p: Vector2, size: int, color: Color = Color.WHITE) -> void:
    var font = ThemeDB.fallback_font
    var w = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
    draw_string_outline(font,p+Vector2(-w*.5,size*.34),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,5,Color("#162b40"))
    draw_string(font,p+Vector2(-w*.5,size*.34),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
func panel(r: Rect2, c: Color, radius: int = 22) -> void:
    var key = str(c)+":"+str(radius)
    if ui_cache.has(key):
        draw_style_box(ui_cache[key],r)
        return
    var st = StyleBoxFlat.new()
    st.bg_color = c
    st.set_corner_radius_all(radius)
    st.set_border_width_all(3)
    st.border_color = c.lightened(.35)
    st.shadow_color = Color(0.03,0.08,0.17,.65)
    st.shadow_size = 6
    st.shadow_offset = Vector2(0,5)
    ui_cache[key]=st
    draw_style_box(st,r)
func image_at(n: String,r: Rect2,mod: Color = Color.WHITE) -> void:
    if textures.has(n) and textures[n] != null:
        draw_texture_rect(textures[n],r,false,mod)
func btn(r: Rect2,name: String,action: String,c: Color,icon: String = "") -> void:
    panel(r,c)
    if icon != "":
        var icon_size = minf(r.size.y-18,64)
        if name.is_empty():
            image_at(icon,Rect2(r.get_center()-Vector2.ONE*icon_size*.5,Vector2.ONE*icon_size))
        else:
            image_at(icon,Rect2(r.position+Vector2(12,(r.size.y-icon_size)*.5),Vector2.ONE*icon_size))
            label_at(name,r.get_center()+Vector2(icon_size*.38,0),25)
    else:
        label_at(name,r.get_center(),27)
    hitboxes.append({"r":r,"a":action})
func bar() -> void:
    panel(Rect2(20,14,1240,78),Color("#163b5e"))
    if screen != "home":
        btn(Rect2(32,25,120,54),t("Back","رجوع","Voltar"),"home",Color("#db772c"))
    var titles = {"home":"CARFIXIVO","wash":t("CAR WASH","غسيل السيارة","LAVA-CARROS"),"wheel":t("TYRE SHOP","إصلاح الإطارات","PNEUS"),"paint":t("PAINT STUDIO","استوديو الطلاء","PINTURA"),"jobs":t("WORKSHOP MAP","خريطة الورشة","OFICINA"),"settings":t("SETTINGS","الإعدادات","OPÇÕES"),"reward":t("GREAT WORK!","عمل رائع!","PARABÉNS!")}
    label_at(titles.get(screen,"CARFIXIVO"),Vector2(640,54),38)
    panel(Rect2(1034,25,210,54),Color("#244c75"))
    label_at("★  %d"%coins,Vector2(1140,52),30,Color("#ffdf70"))
func car_rect() -> Rect2:
    return Rect2(CAR_BOX.position+Vector2(0,shift),CAR_BOX.size)
func car_alpha(p: Vector2) -> bool:
    var r = car_rect()
    if not r.has_point(p):
        return false
    var u = (p-r.position)/r.size
    var x = clampi(int(u.x*source_image.get_width()),0,source_image.get_width()-1)
    var y = clampi(int(u.y*source_image.get_height()),0,source_image.get_height()-1)
    return source_image.get_pixel(x,y).a > .7
func paintable(p: Vector2) -> bool:
    if not car_alpha(p):
        return false
    var u = (p-car_rect().position)/car_rect().size
    var q = source_image.get_pixel(clampi(int(u.x*source_image.get_width()),0,source_image.get_width()-1),clampi(int(u.y*source_image.get_height()),0,source_image.get_height()-1))
    return q.r > q.g*1.35 and q.r > q.b*1.15 and q.s>.37 and (q.h<.065 or q.h>.94)
func start_job(kind: String, idx: int = -1) -> void:
    screen = kind
    selected_kind = kind
    mission = idx
    tool = 0
    down = false
    dragging = false
    shift = 0.0
    reward_wait = 0.0
    paint_dirty = false
    brush_elapsed = 0.0
    sparks.clear()
    wheel_pos = HUB
    cells.clear()
    if kind == "wash":
        var candidates: Array[Vector2] = []
        for y in range(255,570,55):
            for x in range(410,900,62):
                var p = Vector2(x,y)
                if car_alpha(p) and paintable(p):
                    candidates.append(p)
        job.reset(kind,candidates.size())
        job.marks.assign(candidates)
    elif kind == "paint":
        if colour==0: colour=3
        for y in range(210,610,29):
            for x in range(342,938,29):
                var p = Vector2(x,y)
                if paintable(p):
                    cells.append(p)
        job.reset(kind,cells.size())
        paint_image = source_image.duplicate()
        paint_texture = ImageTexture.create_from_image(paint_image)
    else:
        job.reset(kind)
    queue_redraw()
func bolt_pos(i: int) -> Vector2:
    var angle = i*TAU/5.0-PI/2
    return HUB+Vector2(0,-40)+Vector2(cos(angle)*34,sin(angle)*23)
func _draw() -> void:
    hitboxes.clear()
    var bay = screen if screen in ["wash","wheel","paint"] else "garage"
    image_at("bay_"+bay,Rect2(0,0,1280,720))
    if screen == "home":
        image_at("car_%d"%colour,Rect2(235,190+shift,650,458))
        panel(Rect2(940,118,306,548),Color("#172f49"),28)
        btn(Rect2(957,140,272,110),t("PLAY","العب","JOGAR"),"jobs",Color("#3d8a49"),"tool_play")
        btn(Rect2(957,268,272,110),t("WASH","غسيل","LAVAR"),"wash",Color("#247da6"),"tool_spray")
        btn(Rect2(957,396,272,110),t("TYRES","إطارات","PNEUS"),"wheel",Color("#a96d32"),"tool_wrench")
        btn(Rect2(957,524,272,110),t("PAINT","طلاء","PINTAR"),"paint",Color("#7854ab"),"tool_paint")
        btn(Rect2(34,110,180,56),t("Settings","الإعدادات","Opções"),"settings",Color("#24577a"))
    elif screen == "jobs":
        panel(Rect2(68,112,1144,578),Color("#173c60"))
        for i in range(24):
            var r = Rect2(87+(i%6)*184,132+int(i/6)*137,167,119)
            var open = i<=unlocked
            var kind = ["spray","wrench","paint"][i%3]
            btn(r,"%02d"% (i+1),"job_%d"%i if open else "locked",Color("#237bb6") if open else Color("#46566b"),"tool_"+kind if open else "")
            if not open:
                var lock = r.get_center()+Vector2(0,29)
                draw_arc(lock-Vector2(0,7),9,PI,TAU,20,Color("#c0d0e0"),4,true)
                draw_rect(Rect2(lock-Vector2(13,5),Vector2(26,18)),Color("#c0d0e0"))
                draw_circle(lock+Vector2(0,3),3,Color("#46566b"))
            if i<unlocked:
                label_at("★",r.get_center()+Vector2(42,35),24,Color("#ffdb62"))
    elif screen == "settings":
        panel(Rect2(260,155,760,430),Color("#193d5c"))
        btn(Rect2(305,210,670,85),["English","العربية","Português"][language],"language",Color("#297fa8"))
        btn(Rect2(305,323,670,85),t("Sound","الصوت","Som")+(" ✓" if sound_enabled else " ✕"),"sound",Color("#297fa8"))
        label_at(t("Offline • Sound effects only","بدون إنترنت • مؤثرات فقط","Offline • Efeitos sonoros"),Vector2(640,490),26)
    elif screen == "wash":
        image_at("car_0",car_rect())
        for i in range(job.marks.size()):
            var p = job.marks[i]
            var cleaned = job.cleaned[i]
            if job.phase == 0 and not cleaned:
                image_at("dirt_%d"%(i%6),Rect2(p-Vector2(43,43),Vector2(86,86)))
            elif job.phase == 1:
                image_at("foam" if cleaned else "dirt_%d"%(i%6),Rect2(p-Vector2(42,42),Vector2(84,84)))
            elif job.phase == 2 and not cleaned:
                image_at("foam",Rect2(p-Vector2(42,42),Vector2(84,84)))
        var instructions = [t("1. Rinse the mud","١. اشطف الطين","1. Enxágue"),t("2. Scrub with sponge","٢. افرك بالإسفنجة","2. Esfregue"),t("3. Rinse off foam","٣. أزل الرغوة","3. Retire a espuma")]
        hint(instructions[mini(job.phase,2)])
        for i in range(3):
            var n = ["spray","sponge","water"][i]
            var r = Rect2(1057,190+i*127,146,112)
            btn(r,"", "tool_%d"%i,Color("#2f9dd0") if tool==i else Color("#294960"),"tool_"+n)
            if job.phase==i: draw_circle(r.position+Vector2(125,18),9,Color("#7fe65a"))
        if down:
            var n = ["spray","sponge","water"][tool]
            image_at("tool_"+n,Rect2(pointer+Vector2(10,0),Vector2(122,122)))
            if tool!=1:
                for i in range(8):
                    var pos = pointer+Vector2(sin(clock*16+i)*38,cos(clock*19+i)*36)
                    draw_circle(pos,4+float(i%3),Color(.60,.91,1,.76))
        progress()
    elif screen == "wheel":
        image_at("car_0",Rect2(160,155,520,365),Color(.60,.64,.7,1))
        draw_circle(HUB,179,Color("#18364d"))
        draw_arc(HUB,179,0,TAU,100,Color("#87a9bf"),4,true)
        draw_arc(HUB,167,0,TAU,100,Color("#3c6079"),2,true)
        panel(Rect2(860,565,355,66),Color("#243f53"),18)
        label_at(t("TYRE RACK","حامل الإطارات","SUPORTE"),Vector2(1037,598),24)
        image_at("hub",Rect2(HUB-Vector2(139,139),Vector2(278,278)))
        if job.tyre_installed:
            image_at("tyre",Rect2((wheel_pos if dragging else HUB)-WHEEL_SIZE*.5,WHEEL_SIZE),OLD_TYRE_TINT if job.phase<2 else NEW_TYRE_TINT)
        elif dragging:
            image_at("tyre",Rect2(wheel_pos-WHEEL_SIZE*.5,WHEEL_SIZE),NEW_TYRE_TINT)
        else:
            image_at("tyre",Rect2(TRAY-WHEEL_SIZE*.5,WHEEL_SIZE),NEW_TYRE_TINT)
        if job.phase==2 and not dragging:
            label_at(t("NEW TYRE","إطار جديد","PNEU NOVO"),Vector2(TRAY.x,TRAY.y-138),23,Color("#9bf1c8"))
        if job.phase in [0,3]:
            for i in range(5):
                var p = bolt_pos(i)
                var fitted = (job.phase==0 and not job.bolts[i]) or (job.phase==3 and job.bolts[i])
                draw_circle(p,8,Color("#222a34"))
                if fitted:
                    var hex = PackedVector2Array()
                    for j in range(6):
                        hex.append(p+Vector2.from_angle(j*TAU/6)*7)
                    draw_colored_polygon(hex,Color("#e1e8ed"))
                    draw_circle(p-Vector2(2,2),2,Color.WHITE)
                else:
                    draw_arc(p,10,0,TAU,24,Color("#b4c6d4"),2,true)
                if not job.bolts[i]:
                    draw_arc(p,13,0,TAU,24,Color("#ffdb62"),2,true)
            if down:
                image_at("tool_wrench",Rect2(pointer+Vector2(-16,0),Vector2(105,105)))
        var texts = [t("Unscrew the five bolts","فك البراغي الخمسة","Solte os parafusos"),t("Drag old tyre to the tray","اسحب الإطار إلى الحامل","Retire o pneu"),t("Drag tyre onto the hub","ركّب الإطار على المحور","Encaixe o pneu"),t("Tighten the five bolts","شد البراغي الخمسة","Aperte os parafusos")]
        hint(texts[mini(job.phase,3)])
        if job.phase in [1,2]:
            draw_arc(TRAY if job.phase==1 else HUB,140,0,TAU,80,Color("#ffe36c"),7,true)
        progress()
    elif screen == "paint":
        if paint_texture != null:
            draw_texture_rect(paint_texture,car_rect(),false)
        panel(Rect2(1035,183,190,420),Color("#192f48"),25)
        for i in range(6):
            var r = Rect2(1050+(i%2)*84,207+int(i/2)*124,76,100)
            btn(r,"✓" if colour==i else "","color_%d"%i,C[i])
        hint(t("Choose a colour and spray the body","اختر لونًا ورش هيكل السيارة","Escolha a cor e pinte"))
        if down:
            image_at("tool_paint",Rect2(pointer+Vector2(4,4),Vector2(115,115)))
            for i in range(9):
                draw_circle(pointer+Vector2.from_angle(clock*8+i*2.4)*float(10+i*3),5,Color(C[colour],.55))
        progress()
    elif screen == "reward":
        image_at("car_%d"%colour,car_rect())
        panel(Rect2(342,177,596,375),Color("#224d79"),32)
        label_at("★ ★ ★",Vector2(640,260),70,Color("#ffdb68"))
        label_at("+ 25",Vector2(640,355),54,Color("#f8e3a0"))
        btn(Rect2(425,432,430,78),t("Next job","المهمة التالية","Próxima"),"jobs",Color("#48a335"),"tool_play")
    bar()
    for s in sparks:
        var p = s["p"]
        var age = float(s["age"])
        var q = p+Vector2(s["vx"]*age,-age*70)
        draw_circle(q,maxf(1,8*(1-age)),Color(1,.86,.32,1-age))
func hint(value: String) -> void:
    panel(Rect2(280,108,720,65),Color("#1f4569"))
    label_at(value,Vector2(640,141),27)
func progress() -> void:
    var r = Rect2(32,568,250,28)
    panel(r,Color("#27445c"),14)
    if job.progress()>0:
        panel(Rect2(r.position,Vector2(r.size.x*job.progress(),r.size.y)),Color("#60c54c"),14)
    label_at("%d%%"%roundi(job.progress()*100),Vector2(157,582),18)
func burst(p: Vector2) -> void:
    for i in range(5):
        sparks.append({"p":p,"age":0.0,"vx":float(i-2)*48})
func finish() -> void:
    if screen=="reward" or reward_wait>0:
        return
    reward_wait = .55
    down = false
    dragging = false
    burst(Vector2(640,390))
    play_sfx("reward")
func _process(delta: float) -> void:
    clock += delta
    if down and screen=="paint" and reward_wait<=0:
        brush_elapsed += delta
        if brush_elapsed>=.055:
            brush_elapsed=0.0
            paint_brush(pointer)
    paint_upload_elapsed += delta
    if paint_dirty and paint_upload_elapsed>=.033 and paint_texture!=null:
        paint_texture.update(paint_image)
        paint_dirty=false
        paint_upload_elapsed=0.0
    if screen=="home" or screen=="reward":
        shift = sin(clock*2.1)*3.0
    else:
        shift = 0.0
    for i in range(sparks.size()-1,-1,-1):
        sparks[i]["age"] += delta
        if sparks[i]["age"]>=1:
            sparks.remove_at(i)
    if reward_wait>0:
        reward_wait -= delta
        if reward_wait<=0:
            coins += 25
            if mission==unlocked: unlocked=mini(24,unlocked+1)
            screen="reward"
            save_progress()
    queue_redraw()
func paint_brush(p: Vector2) -> void:
    if job.done or reward_wait>0 or not paintable(p):
        return
    var changed = false
    for i in range(cells.size()):
        if p.distance_to(cells[i])<52 and job.paint_hit(i):
            changed = true
    var u = (p-car_rect().position)/car_rect().size
    var center = Vector2(u.x*source_image.get_width(),u.y*source_image.get_height())
    var radius = 44
    for y in range(maxi(0,int(center.y)-radius),mini(source_image.get_height(),int(center.y)+radius)):
        for x in range(maxi(0,int(center.x)-radius),mini(source_image.get_width(),int(center.x)+radius)):
            if Vector2(x,y).distance_to(center)>radius: continue
            var old = source_image.get_pixel(x,y)
            if paint_mask[y*source_image.get_width()+x]!=0:
                var current = paint_image.get_pixel(x,y)
                var target = Color.from_hsv(C[colour].h,old.s,old.v,old.a)
                paint_image.set_pixel(x,y,current.lerp(target,.72))
    paint_dirty=true
    if changed: burst(p)
    if job.done: finish()
func work(p: Vector2) -> void:
    if reward_wait>0 or job.done: return
    if screen=="wash":
        if not car_alpha(p): return
        var old_phase = job.phase
        for i in range(job.marks.size()):
            if p.distance_to(job.marks[i])<50 and job.wash_hit(i,tool):
                burst(job.marks[i])
                play_sfx("wash")
                if old_phase!=job.phase: break
        if job.done: finish()
    elif screen=="paint":
        paint_brush(p)
    elif screen=="wheel":
        if dragging:
            wheel_pos=p
        elif job.phase in [0,3]:
            var closest = -1
            var distance = 22.0
            for i in range(5):
                var d = p.distance_to(bolt_pos(i))
                if d<distance and not job.bolts[i]:
                    closest=i
                    distance=d
            if closest>=0 and job.bolt_hit(closest):
                burst(bolt_pos(closest))
                play_sfx("tap")
            if job.done: finish()
func action(a: String) -> void:
    down=false
    dragging=false
    play_sfx("tap")
    if a.begins_with("job_"):
        var id = int(a.trim_prefix("job_"))
        if id<=unlocked: start_job(["wash","wheel","paint"][id%3],id)
    elif a.begins_with("tool_"):
        tool=int(a.trim_prefix("tool_"))
    elif a.begins_with("color_"):
        var new_colour = int(a.trim_prefix("color_"))
        if new_colour==colour or job.done or reward_wait>0:
            return
        colour=new_colour
        if screen=="paint":
            paint_image=source_image.duplicate()
            paint_dirty=true
            job.paint_cells.fill(false)
    elif a in ["wash","wheel","paint"]:
        start_job(a)
    elif a=="language":
        language=(language+1)%3
        save_progress()
    elif a=="sound":
        sound_enabled=not sound_enabled
        save_progress()
    elif a!="locked":
        screen=a
        down=false
        dragging=false
        reward_wait=0
# Hit testing uses the same logical viewport rectangles as drawing, even before the next frame.
func action_at(p: Vector2) -> String:
    if screen!="home" and Rect2(32,25,120,54).has_point(p): return "home"
    if screen=="home":
        if Rect2(34,110,180,56).has_point(p): return "settings"
        for i in range(4):
            if Rect2(957,140+i*128,272,110).has_point(p):
                return ["jobs","wash","wheel","paint"][i]
    elif screen=="jobs":
        for i in range(24):
            if Rect2(87+(i%6)*184,132+int(i/6)*137,167,119).has_point(p):
                return "job_%d"%i if i<=unlocked else "locked"
    elif screen=="settings":
        if Rect2(305,210,670,85).has_point(p): return "language"
        if Rect2(305,323,670,85).has_point(p): return "sound"
    elif screen=="wash":
        for i in range(3):
            if Rect2(1057,190+i*127,146,112).has_point(p): return "tool_%d"%i
    elif screen=="paint":
        for i in range(6):
            if Rect2(1050+(i%2)*84,207+int(i/2)*124,76,100).has_point(p): return "color_%d"%i
    elif screen=="reward":
        if Rect2(425,432,430,78).has_point(p): return "jobs"
    return ""
func press(p: Vector2) -> void:
    pointer=p
    last=p
    var command = action_at(p)
    if not command.is_empty():
        action(command)
        return
    if reward_wait>0: return
    down=true
    if screen=="wheel":
        if job.phase==1 and p.distance_to(HUB)<150:
            dragging=true
        elif job.phase==2 and p.distance_to(TRAY)<150:
            dragging=true
    work(p)
func move(p: Vector2) -> void:
    pointer=p
    if not down: return
    var steps = clampi(ceili(last.distance_to(p)/28),1,24)
    for i in range(1,steps+1):
        work(last.lerp(p,float(i)/steps))
    last=p
func release(p: Vector2) -> void:
    if dragging and screen=="wheel":
        if job.phase==1 and p.distance_to(TRAY)<145:
            job.remove_tyre()
            burst(TRAY)
        elif job.phase==2 and p.distance_to(HUB)<145:
            job.install_tyre()
            burst(HUB)
        wheel_pos=HUB if job.tyre_installed else TRAY
    dragging=false
    down=false
func _input(e: InputEvent) -> void:
    if e is InputEventScreenTouch:
        if e.pressed and active_pointer==-1:
            active_pointer=e.index
            press(e.position)
        elif not e.pressed and e.index==active_pointer:
            release(e.position)
            active_pointer=-1
    elif e is InputEventScreenDrag and e.index==active_pointer:
        move(e.position)
    elif active_pointer==-1 and e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
        if e.pressed: press(e.position)
        else: release(e.position)
    elif active_pointer==-1 and e is InputEventMouseMotion:
        move(e.position)
func capture_all(dir: String) -> void:
    await get_tree().process_frame
    for n in ["home","wash","wheel","paint","jobs"]:
        if n in ["wash","wheel","paint"]: start_job(n)
        else: screen=n
        queue_redraw()
        await get_tree().create_timer(.3).timeout
        await RenderingServer.frame_post_draw
        var error = get_viewport().get_texture().get_image().save_png(dir+"/"+n+".png")
        if error!=OK:
            get_tree().quit(6)
            return
    get_tree().quit()
