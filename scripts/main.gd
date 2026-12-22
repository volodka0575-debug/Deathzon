extends Node
const WorldS = preload("res://scripts/world.gd")
const PlayerS = preload("res://scripts/player.gd")
const UI = preload("res://scripts/ui.gd")
const Sfx = preload("res://scripts/sfx.gd")

const INTRO = "ГЛАВА 1 · ТИХИЙ РАЙОН\n\nТы очнулся в городской больнице. Коридоры пусты, свет не горит, а за окнами бродят мёртвые.\n\nПо радио ты запомнил одно: эвакуационный вертолёт сядет на западной площадке, если запустить радиовышку. Но вышке нужно питание, а городская сеть мертва.\n\nНайди в больнице фонарик и биту, выбирайся и иди в участок шерифа: там оружие и ключ-карта от вышки. Потом собери три предохранителя и запусти три генератора в лесу на востоке.\n\nМертвецы идут на шум и свет. Карта: кнопка КАРТА или клавиша M."
const CH2 = "ГЛАВА 2 · БЕЛАЯ ТИШИНА\n\nВ РАЗРАБОТКЕ\n\nВертолёт уходит на север, но топливо кончается над заснеженными горами. Метель глушит звуки, мороз пробирает до костей, а мёртвые застыли в сугробах и просыпаются от тепла.\n\nПланируется: горный посёлок, обсерватория, холод и костры, новые враги."
const HELP = "УПРАВЛЕНИЕ\n\nТелефон: левый палец — движение, правая часть экрана — камера. Кнопки справа: удар/огонь, взять, бег, свет, перезарядка, бросок бутылки, лечение, смена оружия, карта.\n\nКлавиатура и мышь: WASD — движение, мышь — камера, ЛКМ — удар/огонь, E — взять, Shift — бег, F — фонарь, R — перезарядка, G — бросок, H — лечиться, Q — оружие, M — карта, Esc — пауза.\n\nМертвецы слышат шаги, бег и выстрелы, но только вблизи. Брошенная бутылка уводит их на звон."
const NOTES = [
    "Дневник медсестры: «Карантин объявили ночью. Всех, кто кашлял, увезли в подвал. Свет у нас только от дизеля, а топливо на исходе. Если выберешься, иди к шерифу, у него оружие».",
    "Записка шерифа: «Ключ-карта от вышки лежит в моём ящике. Предохранители я раздал надёжным людям: один остался в участке, один у лесника, один на заправке. Три генератора стоят в лесу на востоке. Запускать нужно все три».",
    "Листок: «Кто читает это, помни: мёртвые слышат шаги вблизи, а бег и выстрелы слышат гораздо дальше. Ходи тихо».",
    "Лесник: «Дробовик держу у стола, патроны рядом. Генераторы в лесу ставил сам: у каждого гнездо под предохранитель. Заведёшь движок, и он зашумит на весь лес, готовься отбиваться».",
    "Заправщик: «Предохранитель спрятал на ящике у колонок. Тут бродит здоровяк, голой битой его не взять. Нужен дробовик».",
    "Инструкция на пульте: «Вставить карту-ключ, дождаться связи. Вертолёт вылетает через 75 секунд после вызова. Площадка на западной окраине города»."
]

var scr = "menu"
var stage = 0
var call_t = 0.0
var wave_t = 0.0
var kills = 0
var fuse_got = 0
var gens_on = 0
var toast = ""
var toast_t = 0.0
var hurt_a = 0.0
var read_text = ""
var w = null
var player = null
var ui
var level = null
var load_p = 0.0

func _ready():
    randomize()
    ui = UI.new()
    ui.g = self
    var cl = CanvasLayer.new()
    add_child(cl)
    cl.add_child(ui)
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var amb = AudioStreamPlayer.new()
    amb.stream = Sfx.clip("amb")
    amb.volume_db = -22.0
    add_child(amb)
    amb.play()

func say(t, d = 3.5):
    toast = t
    toast_t = d

func new_game(intro = true):
    if level != null:
        level.queue_free()
        level = null
    player = null
    scr = "loading"
    load_p = 0.0
    await get_tree().process_frame
    level = Node3D.new()
    add_child(level)
    w = WorldS.new()
    level.add_child(w)
    await w.build(self)
    player = PlayerS.new()
    level.add_child(player)
    player.setup(self, w)
    stage = 0
    call_t = 0.0
    wave_t = 0.0
    kills = 0
    fuse_got = 0
    gens_on = 0
    hurt_a = 0.0
    scr = "intro" if intro else "play"
    say("Найди фонарик и биту", 5.0)

func pause():
    if scr == "play":
        scr = "pause"

func resume():
    if scr == "pause":
        scr = "play"

func open_map():
    if scr == "play":
        scr = "map"
    elif scr == "map":
        scr = "play"

func action(id):
    match id:
        "ch1":
            new_game(true)
        "ch2":
            scr = "ch2"
        "help":
            scr = "help"
        "back":
            scr = "menu"
        "start":
            scr = "play"
        "resume":
            resume()
        "restart":
            new_game(false)
        "menu":
            scr = "menu"
        "close":
            scr = "play"
        "closemap":
            scr = "play"
        "quit":
            get_tree().quit()

func on_dead():
    scr = "dead"
    Sfx.play2d(self, "hit", 6.0)
    if OS.has_feature("mobile"):
        Input.vibrate_handheld(400)

func objective():
    match stage:
        0:
            return "Найди фонарик и биту, выберись из больницы"
        1:
            return "Иди в участок шерифа"
        2:
            return "Предохранители %d/3 · Генераторы %d/3" % [fuse_got, gens_on]
        3:
            return "Запусти радиовышку картой-ключом"
        4:
            return "Держись! До вылета: %d с" % int(call_t)
        5:
            return "Беги к площадке на западе!"
    return ""

func hint():
    if stage == 2:
        var k = "есть" if player.has["key"] else "нет"
        return "Предохранители: участок, дом лесника, заправка. Карта-ключ: " + k + ". Карта: M"
    if stage == 0:
        return "Фонарик: " + ("есть" if player.has["flash"] else "нет") + "  Бита: " + ("есть" if player.has["bat"] else "нет")
    return ""

func target_pos():
    match stage:
        1:
            return w.sheriff_pos
        2:
            var best = null
            var bd = 9999.0
            for it in w.items:
                var want = (it["k"] == "fuse" and player.fuses == 0) or (it["k"] == "gen" and it["st"] < 2 and (player.fuses > 0 or it["st"] == 1))
                if want:
                    var d = it["n"].position.distance_to(player.position)
                    if d < bd:
                        bd = d
                        best = it["n"].position
            return best
        3, 4:
            return w.radio_pos
        5:
            return w.heli_pos
    return null

func item_label(it):
    match it["k"]:
        "medkit":
            return "Взять аптечку"
        "battery":
            return "Взять батарейку"
        "ammo":
            return "Взять патроны"
        "shells":
            return "Взять патроны для дробовика"
        "bottle":
            return "Взять бутылку"
        "fuse":
            return "Взять предохранитель"
        "note":
            return "Прочитать записку"
        "pistol":
            return "Взять пистолет"
        "shotgun":
            return "Взять дробовик"
        "bat":
            return "Взять биту"
        "flashlight":
            return "Взять фонарик"
        "keycard":
            return "Взять карту-ключ"
        "gen":
            if it["st"] == 0:
                return "Вставить предохранитель" if player.fuses > 0 else "Генератор (нужен предохранитель)"
            if it["st"] == 1:
                return "Запустить генератор"
            return "Генератор работает"
        "radio":
            return "Вставить карту-ключ" if stage == 3 else "Пульт вышки"
    return ""

func use_item(it):
    var k = it["k"]
    var p = player
    match k:
        "medkit":
            p.med += 1
            say("Аптечка +1")
        "battery":
            p.batt = minf(100.0, p.batt + 60.0)
            say("Фонарь подзаряжен")
        "ammo":
            p.res += 8
            say("Патроны +8")
        "shells":
            p.sres += 6
            say("Патроны для дробовика +6")
        "bottle":
            p.bottles += 1
            say("Бутылка. Брось её, чтобы отвлечь мертвецов")
        "fuse":
            p.fuses += 1
            fuse_got += 1
            say("Предохранитель %d/3. Отнеси его на генератор в лесу" % fuse_got, 4.5)
        "note":
            read_text = NOTES[it["id"]]
            scr = "read"
        "bat":
            p.give_weapon("bat")
            say("Бейсбольная бита")
        "flashlight":
            p.has["flash"] = true
            p.torch = true
            say("Фонарик! Включить и выключить: F", 4.0)
        "pistol":
            p.give_weapon("pistol")
            p.mag = 8
            p.res += 8
            say("Пистолет. Смена оружия: Q", 4.0)
        "shotgun":
            p.give_weapon("shotgun")
            p.smag = 4
            say("Дробовик! Сильный, но очень громкий", 4.0)
        "keycard":
            p.has["key"] = true
            say("Карта-ключ от радиовышки")
        "gen":
            if stage < 2:
                say("Сначала добудь оружие и предохранители")
            elif it["st"] == 0:
                if p.fuses > 0:
                    p.fuses -= 1
                    w.gen_set(it, 1)
                    say("Предохранитель вставлен. Теперь запусти генератор", 4.0)
                else:
                    say("Нужен предохранитель")
            elif it["st"] == 1:
                w.gen_set(it, 2)
                gens_on += 1
                w.gen_horde(it["n"].position)
                if gens_on >= 3:
                    stage = 3
                    w.power_on()
                    say("Все генераторы работают! Иди к радиовышке в городе", 6.0)
                else:
                    say("Генератор запущен: %d/3. Он очень шумный!" % gens_on, 4.0)
            else:
                say("Уже работает")
            return
        "radio":
            if stage < 3:
                say("На вышке нет питания: запусти все три генератора")
            elif stage == 3:
                if p.has["key"]:
                    stage = 4
                    call_t = 75.0
                    wave_t = 8.0
                    w.noise(p.position, 40.0, null)
                    say("Вызов отправлен! Продержись 75 секунд!", 5.0)
                else:
                    say("Нужна карта-ключ из участка шерифа")
            else:
                say("Вертолёт уже вызван")
            return
    Sfx.play2d(self, "pick", 0.0)
    w.items.erase(it)
    it["n"].queue_free()

func stage_tick(dt):
    if stage == 0:
        if player.has["flash"] and not w.hosp_rect.has_point(Vector2(player.position.x, player.position.z)):
            stage = 1
            say("Теперь иди в участок шерифа (карта: M)", 5.0)
    elif stage == 1:
        if player.position.distance_to(w.sheriff_pos) < 10.0:
            stage = 2
            say("Найди пистолет, карту-ключ и предохранитель", 5.0)
    elif stage == 4:
        call_t -= dt
        wave_t -= dt
        if wave_t <= 0.0:
            wave_t = 14.0
            w.wave()
        if call_t <= 0.0:
            stage = 5
            w.heli()
            say("Вертолёт вылетел! Беги к площадке на западе!", 6.0)
    elif stage == 5:
        if player.position.distance_to(w.heli_pos) < 6.0:
            scr = "win"
            Sfx.play2d(self, "pick", 0.0)

func _process(dt):
    toast_t = maxf(0.0, toast_t - dt)
    hurt_a = maxf(0.0, hurt_a - dt)
    var want = scr == "play" and not ui.touch_mode
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE
    if scr == "play":
        ui.frame()
        player.tick(dt, ui)
        if scr == "play":
            w.tick(dt)
            stage_tick(dt)
        ui.pr.clear()
    ui.queue_redraw()

func _notification(what):
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        if scr == "play":
            pause()
        elif scr == "pause":
            resume()
        elif scr == "map":
            scr = "play"
    elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
        pause()
