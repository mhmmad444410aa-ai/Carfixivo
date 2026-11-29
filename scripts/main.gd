extends Node2D

const BOARD := Rect2(40, 112, 1200, 472)
const COLORS := [Color("#e62d32"),Color("#f5a52a"),Color("#8fc73a"),Color("#25a5ea"),Color("#7947d9"),Color("#f15bb5")]
const INK := Color("#17314f")
const SAVE_PATH := "user://progress.cfg"
var images: Dictionary = {}
var sounds: Dictionary = {}
var audio: AudioStreamPlayer
var scene := "home"
var language := 0
var coins := 0
var completed := 0
var mission := 0
var selected_color := 3
var marks: Array[Vector2] = []
var bolts: Array[bool] = [false,false,false,false,false]
var wheel_phase := 0
var strips: Array[bool] = []
var finger_down := false
var dragging_wheel := false
var pointer := Vector2.ZERO
var sparkles: Array[Dictionary] = []
var buttons: Array[Dictionary] = []
var sound_on := true

func _ready() -> void:
    for n in ["garage","wheel","icon","paint_0","paint_1","paint_2","paint_3","paint_4","paint_5"]:
        images[n] = load("res://assets/" + n + ".png")
    for n in ["tap","reward","wash"]:
        sounds[n] = load("res://assets/" + n + ".wav")
    audio = AudioStreamPlayer.new()
    add_child(audio)
    load_progress()
    queue_redraw()

func tr3(en: String, ar: String, pt: String) -> String:
    return [en,ar,pt][language]

func save_progress() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("game","coins",coins)
    cfg.set_value("game","completed",completed)
    cfg.set_value("game","language",language)
    cfg.set_value("game","sound",sound_on)
    cfg.save(SAVE_PATH)

func load_progress() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) == OK:
        coins = maxi(0,int(cfg.get_value("game","coins",0)))
        completed = clampi(int(cfg.get_value("game","completed",0)),0,12)
        language = clampi(int(cfg.get_value("game","language",0)),0,2)
        sound_on = bool(cfg.get_value("game","sound",true))

func sfx(n: String) -> void:
    if sound_on and sounds.get(n) != null:
        audio.stream = sounds[n]
        audio.play()

func text_at(s: String, center: Vector2, font_size: int, tint: Color = Color.WHITE) -> void:
    var font := ThemeDB.fallback_font
    var size := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)
    draw_string(font,center-Vector2(size.x/2.0,-font_size*0.32),s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)

func plate(r: Rect2, c: Color, radius: int = 22) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = c
    style.set_corner_radius_all(radius)
    style.set_border_width_all(3)
    style.border_color = c.lightened(0.35)
    style.shadow_color = Color(0.04,0.11,0.2,0.35)
    style.shadow_size = 5
    draw_style_box(style,r)

func button(r: Rect2, label: String, action: String, c: Color = Color("#168cca")) -> void:
    plate(r,c)
    text_at(label,r.get_center(),27)
    buttons.append({"r":r,"action":action})

func img(n: String, r: Rect2) -> void:
    var t: Texture2D = images.get(n)
    if t != null:
        draw_texture_rect(t,r,false)

func header(title: String) -> void:
    plate(Rect2(30,16,1220,80),INK)
    text_at(title,Vector2(640,54),38)
    text_at("★ %d" % coins,Vector2(1118,54),26,Color("#ffdc62"))
    if scene != "home":
        button(Rect2(44,25,140,60),tr3("Back","رجوع","Voltar"),"home")

func _draw() -> void:
    buttons.clear()
    draw_rect(Rect2(0,0,1280,720),Color("#122e4e"))
    if scene == "home":
        header("Carfixivo")
        img("garage",BOARD)
        button(Rect2(40,610,288,80),tr3("Play","العب","Jogar"),"jobs",Color("#49a520"))
        button(Rect2(344,610,288,80),tr3("Wash","غسيل","Lavar"),"wash",Color("#0c9ccf"))
        button(Rect2(648,610,288,80),tr3("Tyres","إطارات","Pneus"),"wheel",Color("#df8121"))
        button(Rect2(952,610,288,80),tr3("Paint","طلاء","Pintar"),"paint",Color("#ab45cf"))
        button(Rect2(48,26,160,60),tr3("Settings","الإعدادات","Opções"),"settings")
    elif scene == "jobs":
        header(tr3("Workshop missions","مهام الورشة","Missões"))
        for i in range(12):
            var x := 72+(i%4)*292
            var y := 130+int(i/4)*176
            var unlocked := i<=completed
            var kind: String = [tr3("Wash","غسيل","Lavar"),tr3("Tyres","إطارات","Pneus"),tr3("Paint","طلاء","Pintar")][i%3]
            var label := "%02d · %s" % [i+1,kind] if unlocked else "%02d · 🔒" % (i+1)
            button(Rect2(x,y,260,140),label,"job_%d"%i if unlocked else "locked",Color("#2c94af") if unlocked else Color("#455b76"))
            if i<completed:
                text_at("★★★",Vector2(x+130,y+108),22,Color("#ffdb64"))
    elif scene == "settings":
        header(tr3("Settings","الإعدادات","Opções"))
        button(Rect2(260,185,760,85),"English / العربية / Português","language")
        button(Rect2(260,300,760,85),tr3("Sound: ","الصوت: ","Som: ")+("ON" if sound_on else "OFF"),"sound")
        text_at("Offline • No music • Preview",Vector2(640,490),26)
    elif scene == "wash":
        header(tr3("Car wash","غسيل السيارة","Lava-carros"))
        img("garage",BOARD)
        for p in marks:
            draw_circle(p+Vector2(3,4),28,Color(0.16,0.09,0.03,0.65))
            draw_circle(p,25,Color("#986337"))
            draw_circle(p+Vector2(-12,8),13,Color("#c09355"))
            draw_circle(p+Vector2(13,-10),11,Color("#7a4b2b"))
        if finger_down:
            draw_circle(pointer,40,Color(0.3,0.83,1.0,0.35))
            for k in range(6):
                var angle := float(k)*TAU/6.0
                draw_circle(pointer+Vector2.from_angle(angle)*30,7,Color(0.8,0.95,1.0,0.8))
        text_at(tr3("Swipe over every dirty spot","امسح بقع الأوساخ","Deslize sobre a sujeira")+"  %d"%marks.size(),Vector2(640,650),30)
    elif scene == "wheel":
        header(tr3("Tyre repair","إصلاح الإطار","Troca de pneu"))
        img("wheel",BOARD)
        for i in range(5):
            var p := bolt_pos(i)
            draw_circle(p,22,Color("#283948") if bolts[i] else Color("#9faebd"))
            draw_arc(p,19,0,TAU,32,Color("#ffffff"),3,true)
            if not bolts[i]:
                text_at("−",p,24,INK)
        if wheel_phase == 1:
            draw_arc(Vector2(420,348),68,0,TAU,48,Color("#ffda4a"),8,true)
            if dragging_wheel:
                draw_circle(pointer,65,Color("#222c3b"))
                draw_circle(pointer,36,Color("#9eb5c9"))
        text_at([tr3("Tap all five bolts","فك البراغي الخمسة","Solte os cinco parafusos"),tr3("Drag tyre to the hub","اسحب الإطار إلى المحور","Arraste o pneu ao eixo"),tr3("Tighten all five bolts","شد البراغي الخمسة","Aperte os cinco parafusos")][wheel_phase],Vector2(640,650),28)
    elif scene == "paint":
        header(tr3("Paint studio","استوديو الطلاء","Pintura"))
        img("garage",BOARD)
        var t: Texture2D = images.get("paint_%d"%selected_color)
        if t != null:
            var size := t.get_size()
            for i in range(strips.size()):
                if strips[i]:
                    var start := 0.265+float(i)*0.39/strips.size()
                    var width := 0.39/strips.size()
                    draw_texture_rect_region(t,Rect2(BOARD.position+Vector2(start*BOARD.size.x,0),Vector2(width*BOARD.size.x,BOARD.size.y)),Rect2(Vector2(start*size.x,0),Vector2(width*size.x,size.y)))
        for i in range(COLORS.size()):
            button(Rect2(305+i*112,613,92,78),"✓" if i==selected_color else "","color_%d"%i,COLORS[i])
        text_at(tr3("Choose & swipe","اختر ومرّر","Escolha e pinte"),Vector2(158,649),20)
    elif scene == "reward":
        header(tr3("Excellent work!","عمل رائع!","Excelente!"))
        img("garage",BOARD)
        plate(Rect2(365,205,550,265),Color("#1d588c"))
        text_at("★★★",Vector2(640,280),60,Color("#ffdc62"))
        text_at("+ 25",Vector2(640,355),48)
        button(Rect2(430,390,420,66),tr3("Next mission","المهمة التالية","Próxima missão"),"jobs",Color("#49a520"))
    for star in sparkles:
        draw_circle(star["p"],float(star["life"])*14.0,Color("#fff1a2"))

func _process(delta: float) -> void:
    if sparkles.is_empty():
        return
    for i in range(sparkles.size()-1,-1,-1):
        sparkles[i]["life"] = float(sparkles[i]["life"])-delta*2.0
        if sparkles[i]["life"]<=0:
            sparkles.remove_at(i)
    queue_redraw()

func bolt_pos(i: int) -> Vector2:
    return Vector2(420,348)+Vector2.from_angle(float(i)*TAU/5.0)*48.0

func start_job(kind: String, id: int = -1) -> void:
    scene = kind
    mission = id
    finger_down = false
    dragging_wheel = false
    marks.clear()
    strips.clear()
    bolts.assign([false,false,false,false,false])
    wheel_phase = 0
    var difficulty := int(maxi(0,id)/3)
    if kind == "wash":
        for i in range(6+int(difficulty)*2):
            marks.append(Vector2(410+(i%4)*105,270+int(i/4)*86))
    elif kind == "paint":
        for i in range(6+int(difficulty)):
            strips.append(false)
    queue_redraw()

func finish_job() -> void:
    if scene == "reward":
        return
    coins += 25
    if mission == completed:
        completed = mini(12,completed+1)
    scene = "reward"
    finger_down = false
    dragging_wheel = false
    save_progress()
    sfx("reward")
    queue_redraw()

func action(a: String) -> void:
    sfx("tap")
    if a.begins_with("job_"):
        var id := int(a.trim_prefix("job_"))
        if id<=completed:
            start_job(["wash","wheel","paint"][id%3],id)
    elif a.begins_with("color_"):
        selected_color = int(a.trim_prefix("color_"))
        strips.fill(false)
    elif a in ["wash","wheel","paint"]:
        start_job(a)
    elif a == "language":
        language = (language+1)%3
        save_progress()
    elif a == "sound":
        sound_on = not sound_on
        save_progress()
    elif a != "locked":
        scene = a
    queue_redraw()

func interact(p: Vector2) -> void:
    if scene == "wash":
        for i in range(marks.size()-1,-1,-1):
            if marks[i].distance_to(p)<52:
                sparkles.append({"p":marks[i],"life":1.0})
                marks.remove_at(i)
                sfx("wash")
        if marks.is_empty():
            finish_job()
    elif scene == "paint" and p.y>220 and p.y<545 and p.x>358 and p.x<828:
        var i := clampi(int((p.x-358)/470*strips.size()),0,strips.size()-1)
        if not strips[i]:
            strips[i] = true
            sparkles.append({"p":p,"life":1.0})
        if not strips.has(false):
            finish_job()
    queue_redraw()

func press(p: Vector2) -> void:
    pointer = p
    for b in buttons:
        if b["r"].has_point(p):
            action(b["action"])
            return
    finger_down = true
    if scene == "wheel":
        if wheel_phase == 1 and p.x>650 and BOARD.has_point(p):
            dragging_wheel = true
        elif wheel_phase != 1:
            for i in range(5):
                if bolt_pos(i).distance_to(p)<27:
                    bolts[i] = true
                    sfx("tap")
            if not bolts.has(false):
                if wheel_phase == 0:
                    wheel_phase = 1
                else:
                    finish_job()
    else:
        interact(p)
    queue_redraw()

func release(p: Vector2) -> void:
    if scene == "wheel" and wheel_phase == 1 and dragging_wheel and p.distance_to(Vector2(420,348))<110:
        wheel_phase = 2
        bolts.fill(false)
        sfx("tap")
    finger_down = false
    dragging_wheel = false
    queue_redraw()

func _input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            press(get_global_mouse_position())
        else:
            release(get_global_mouse_position())
    elif event is InputEventMouseMotion and finger_down:
        var end := get_global_mouse_position()
        var start := pointer
        pointer = end
        var steps := maxi(1,ceili(start.distance_to(end)/22.0))
        for i in range(1,steps+1):
            if scene in ["wash","paint"]:
                interact(start.lerp(end,float(i)/steps))
        queue_redraw()
