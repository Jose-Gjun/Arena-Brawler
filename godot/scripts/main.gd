extends Node2D
## Arena Brawler — Godot 4 port, ALPHA v0.3-godot vertical slice.
## PC-first: WASD + mouse. All tuning lives in the tables below.

const VERSION := "ALPHA v0.3-godot"
const W := 1280.0
const H := 720.0
const ARENA := Rect2(70, 90, 1140, 540)

const TUNE := {
	"player_hp": 100.0, "player_speed": 300.0, "player_radius": 20.0,
	"combo_damage": [12.0, 12.0, 14.0, 22.0], "combo_range": 92.0,
	"combo_arc": 1.9, "attack_cooldown": 0.32, "lunge": 260.0,
	"dash_speed": 820.0, "dash_time": 0.16, "dash_cooldown": 0.9,
	"parry_window": 0.28, "parry_cooldown": 0.7, "parry_heal": 4.0,
	"q_range": 300.0, "q_cooldown": 4.0, "r_damage": 34.0, "r_range": 170.0,
	"tempest_max": 100.0, "tempest_per_hit": 7.0, "tempest_decay": 4.0,
	"lava_damage": 6.0, "lava_tick": 0.8, "rooms_per_floor": 3,
	"attacker_cap": 2, "shop_heal_cost": 20, "shop_relic_cost": 35,
	"shop_reroll_cost": 15,
	"ex_cost": 100.0, "ex_cooldown": 12.0, "ex_click_damage": 38.0,
	"ex_q_range": 460.0, "ex_q_stun": 1.6, "ex_r_damage": 55.0, "ex_r_range": 260.0,
}
const ENEMY_TYPES := {
	"warrior": {"hp": 42.0, "speed": 150.0, "radius": 20.0, "damage": 12.0, "range": 58.0, "color": Color(0.85, 0.35, 0.3)},
	"ranger": {"hp": 30.0, "speed": 135.0, "radius": 18.0, "damage": 9.0, "range": 330.0, "color": Color(0.55, 0.8, 0.35)},
	"mage": {"hp": 28.0, "speed": 115.0, "radius": 18.0, "damage": 13.0, "range": 360.0, "color": Color(0.65, 0.4, 0.95)},
	"brute": {"hp": 340.0, "speed": 95.0, "radius": 42.0, "damage": 24.0, "range": 105.0, "color": Color(0.95, 0.55, 0.15)},
}
const BLESSINGS := [
	{"id": "mountain", "name": "MOUNTAIN", "desc": "Parry = shockwave", "color": Color(0.75, 0.65, 0.45)},
	{"id": "river", "name": "RIVER", "desc": "Dash leaves slow trail", "color": Color(0.3, 0.7, 0.95)},
	{"id": "fire", "name": "FIRE", "desc": "Finisher explodes", "color": Color(0.98, 0.5, 0.15)},
	{"id": "tech", "name": "TECH", "desc": "Q chains lightning", "color": Color(0.4, 0.95, 0.85)},
]

var state := "title" # title / play / pause / blessing / shop / dead
var rng := RandomNumberGenerator.new()
var font: Font

var floor_num := 1
var room_num := 1
var coins := 0
var kills := 0
var run_time := 0.0
var has_key := false
var key_holder := -1 # enemy index, or -2 crate, -3 none needed
var blessings_owned: Array = []
var blessing_choices: Array = []
var damage_bonus := 0.0
var cursed_used := false
var killer := ""
var shake := 0.0
var hitstop := 0.0
var message := ""
var message_t := 0.0
var volume := 0.8
var muted := false
var scores: Array = []

var player := {}
var enemies: Array = []
var projectiles: Array = []
var particles: Array = []
var slashes: Array = []
var crates: Array = []
var pickups: Array = []
var lava_rects: Array = []
var slow_trails: Array = []
var chest := {}
var door_open := false
var audio_players: Array = []
var sounds := {}

func _ready() -> void:
	rng.randomize()
	font = ThemeDB.fallback_font
	_make_sounds()
	_load_scores()
	reset_player()
	if "--smoke" in OS.get_cmdline_user_args() or "--smoke" in OS.get_cmdline_args():
		run_smoke_tests()
		get_tree().quit()

func reset_player() -> void:
	player = {
		"pos": Vector2(220, 360), "vel": Vector2.ZERO, "hp": TUNE.player_hp,
		"max_hp": TUNE.player_hp, "aim": Vector2.RIGHT, "combo": 0,
		"attack_cd": 0.0, "dash_cd": 0.0, "dash_t": 0.0, "parry_cd": 0.0,
		"parry_t": 0.0, "q_cd": 0.0, "tempest": 0.0, "hurt_flash": 0.0,
		"lava_t": 0.0, "walk": 0.0, "swing_t": 0.0, "ex_cd": 0.0, "meter_shake": 0.0,
	}

func start_run() -> void:
	play_sound("click")
	floor_num = 1
	room_num = 1
	coins = 0
	kills = 0
	run_time = 0.0
	blessings_owned.clear()
	damage_bonus = 0.0
	cursed_used = false
	reset_player()
	gen_room()
	state = "play"
	show_message("Floor 1 — clear the room!")

func show_message(t: String) -> void:
	message = t
	message_t = 2.6

# ---------- room generation ----------
func gen_room() -> void:
	enemies.clear()
	projectiles.clear()
	crates.clear()
	pickups.clear()
	lava_rects.clear()
	slow_trails.clear()
	door_open = false
	has_key = false
	player.pos = Vector2(ARENA.position.x + 90, ARENA.get_center().y)
	player.vel = Vector2.ZERO
	var is_boss_room: bool = floor_num % 5 == 0 and room_num == TUNE.rooms_per_floor
	# lava pools, never blocking the door lane
	if floor_num >= 2:
		for i in range(1 + (floor_num % 2)):
			var lx := rng.randf_range(ARENA.position.x + 300, ARENA.end.x - 260)
			var ly := rng.randf_range(ARENA.position.y + 60, ARENA.end.y - 140)
			if absf(ly + 40 - ARENA.get_center().y) < 90:
				ly += 150
			lava_rects.append(Rect2(lx, ly, rng.randf_range(110, 170), 74))
	# smashables spread out
	for i in range(4):
		crates.append({
			"pos": Vector2(rng.randf_range(ARENA.position.x + 220, ARENA.end.x - 120),
				rng.randf_range(ARENA.position.y + 60, ARENA.end.y - 60)),
			"hp": 14.0, "barrel": i % 2 == 1, "dead": false, "fade": 1.0,
		})
	# chest in last room of floor, key hidden in enemy or crate
	chest = {}
	key_holder = -3
	if room_num == TUNE.rooms_per_floor and not is_boss_room:
		chest = {"pos": Vector2(ARENA.end.x - 90, ARENA.position.y + 80), "opened": false, "fade": 1.0}
		key_holder = rng.randi_range(0, 5)
	if is_boss_room:
		spawn_enemy("brute", Vector2(ARENA.get_center().x + 260, ARENA.get_center().y))
		spawn_enemy("warrior", Vector2(ARENA.get_center().x + 120, ARENA.position.y + 130))
		spawn_enemy("mage", Vector2(ARENA.get_center().x + 120, ARENA.end.y - 130))
		show_message("BRUTE KING!")
		play_sound("roar", "sting")
	else:
		var count := mini(3 + floor_num + room_num, 8)
		for i in range(count):
			var kind := "warrior"
			var roll := rng.randf()
			if floor_num >= 2 and roll > 0.72:
				kind = "mage"
			elif roll > 0.45:
				kind = "ranger"
			var p := Vector2(rng.randf_range(ARENA.position.x + 420, ARENA.end.x - 90),
				rng.randf_range(ARENA.position.y + 70, ARENA.end.y - 70))
			spawn_enemy(kind, p)
		if key_holder >= enemies.size() + crates.size():
			key_holder = 0

func spawn_enemy(kind: String, pos: Vector2) -> void:
	var base: Dictionary = ENEMY_TYPES[kind]
	var scale_hp := 1.0 + 0.12 * float(floor_num - 1)
	enemies.append({
		"kind": kind, "pos": pos, "vel": Vector2.ZERO, "hp": base.hp * scale_hp,
		"max_hp": base.hp * scale_hp, "radius": base.radius, "damage": base.damage,
		"speed": base.speed, "range": base.range, "color": base.color,
		"state": "chase", "timer": rng.randf_range(0.2, 0.9), "flash": 0.0,
		"slow_t": 0.0, "lava_t": 0.0, "walk": rng.randf() * 6.0, "dead": false,
		"fade": 1.0, "strafe_dir": 1.0 if rng.randf() > 0.5 else -1.0,
	})

func room_cleared() -> bool:
	for e in enemies:
		if not e.dead:
			return false
	return true

# ---------- input ----------
# Shift = EX super moves (Jose pick): FULL Tempest only, spends whole meter + cooldown. Rare, special.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if state == "title":
			start_run()
		elif state == "play":
			if shift_held(): try_ex("click")
			else: try_attack()
		elif state == "blessing":
			pick_blessing_at(event.position)
		elif state == "shop":
			shop_click(event.position)
		elif state == "dead":
			start_run()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_P:
				if state == "play":
					state = "pause"
				elif state == "pause":
					state = "play"
			KEY_ENTER, KEY_KP_ENTER:
				if state == "title" or state == "dead":
					start_run()
			KEY_E:
				if state == "play":
					if shift_held(): try_ex("parry")
					else: try_parry()
			KEY_SPACE:
				if state == "play":
					try_dash()
			KEY_Q:
				if state == "play":
					if shift_held(): try_ex("q")
					else: try_q()
			KEY_R:
				if state == "play":
					if shift_held(): try_ex("r")
					else: try_r()
			KEY_F:
				if state == "pause" or state == "dead":
					copy_feedback()
			KEY_M:
				muted = not muted
			KEY_EQUAL, KEY_KP_ADD:
				volume = clampf(volume + 0.1, 0.0, 1.0)
				play_sound("click")
			KEY_MINUS, KEY_KP_SUBTRACT:
				volume = clampf(volume - 0.1, 0.0, 1.0)
				play_sound("click")
			KEY_1, KEY_2, KEY_3, KEY_4:
				var idx: int = event.keycode - KEY_1
				if state == "blessing" and idx < blessing_choices.size():
					choose_blessing(idx)
				elif state == "shop":
					shop_buy(idx)
			KEY_5:
				if state == "shop":
					leave_shop()

func copy_feedback() -> void:
	var text := "Arena Brawler %s feedback: floor %d, kills %d, time %ds. Fun/Meh/Boring: " % [VERSION, floor_num, kills, int(run_time)]
	DisplayServer.clipboard_set(text)
	show_message("Feedback copied — paste it to Jose!")

# ---------- combat ----------
func aim_dir() -> Vector2:
	var d: Vector2 = get_global_mouse_position() - player.pos
	return d.normalized() if d.length() > 4.0 else player.aim

func try_attack() -> void:
	if player.attack_cd > 0.0 or player.dash_t > 0.0:
		return
	player.aim = aim_dir()
	player.attack_cd = TUNE.attack_cooldown
	player.swing_t = 0.18
	player.vel += player.aim * TUNE.lunge
	var step: int = player.combo
	player.combo = (player.combo + 1) % 4
	slashes.append({"pos": player.pos, "dir": player.aim, "t": 0.16, "finisher": step == 3})
	play_sound("swing" if step % 2 == 0 else "swing2", "whoosh")
	var hit_any := false
	for e in enemies:
		if e.dead:
			continue
		var to_e: Vector2 = e.pos - player.pos
		if to_e.length() <= TUNE.combo_range + e.radius and absf(player.aim.angle_to(to_e.normalized())) <= TUNE.combo_arc * 0.5:
			var dmg: float = TUNE.combo_damage[step] + damage_bonus
			var kb: Vector2 = player.aim * (520.0 if step == 3 else 180.0)
			damage_enemy(e, dmg, kb)
			hit_any = true
	for c in crates:
		if not c.dead and player.pos.distance_to(c.pos) <= TUNE.combo_range + 18.0:
			c.hp -= TUNE.combo_damage[step]
			if c.hp <= 0.0:
				break_crate(c)
	if hit_any:
		hitstop = 0.045 if step == 3 else 0.025
		shake = maxf(shake, 7.0 if step == 3 else 3.5)
		if step == 3 and "fire" in blessings_owned:
			explode(player.pos + player.aim * 80.0, 120.0, 18.0)

func explode(at: Vector2, radius: float, dmg: float) -> void:
	spawn_particles(at, Color(1, 0.55, 0.15), 26, 320.0)
	play_sound("boom")
	shake = maxf(shake, 8.0)
	for e in enemies:
		if not e.dead and e.pos.distance_to(at) <= radius + e.radius:
			damage_enemy(e, dmg, (e.pos - at).normalized() * 380.0)

func try_parry() -> void:
	if player.parry_cd > 0.0:
		return
	player.parry_cd = TUNE.parry_cooldown
	player.parry_t = TUNE.parry_window
	player.aim = aim_dir()
	play_sound("parry_ready")
	if "mountain" in blessings_owned:
		# shockwave fires on successful parry, see on_parry_success
		pass

func on_parry_success() -> void:
	player.hp = minf(player.max_hp, player.hp + TUNE.parry_heal)
	player.tempest = minf(TUNE.tempest_max, player.tempest + 12.0)
	play_sound("parry", "clang")
	spawn_particles(player.pos, Color(0.5, 0.9, 1), 16, 260.0)
	if "mountain" in blessings_owned:
		for e in enemies:
			if not e.dead and e.pos.distance_to(player.pos) <= 150.0 + e.radius:
				damage_enemy(e, 10.0, (e.pos - player.pos).normalized() * 460.0)

func try_dash() -> void:
	if player.dash_cd > 0.0:
		return
	var move := input_dir()
	player.dash_t = TUNE.dash_time
	player.dash_cd = TUNE.dash_cooldown
	player.vel = (move if move != Vector2.ZERO else aim_dir()) * TUNE.dash_speed
	play_sound("dash", "whoosh")

func try_q() -> void:
	if player.q_cd > 0.0:
		return
	player.q_cd = TUNE.q_cooldown
	play_sound("pull", "zap")
	var chained: Array = []
	for e in enemies:
		if e.dead:
			continue
		var d: float = e.pos.distance_to(player.pos)
		if d <= TUNE.q_range:
			e.vel += (player.pos - e.pos).normalized() * 620.0
			damage_enemy(e, 6.0, Vector2.ZERO)
			chained.append(e)
	if "tech" in blessings_owned and chained.size() > 1:
		for i in range(chained.size() - 1):
			spawn_particles(chained[i].pos.lerp(chained[i + 1].pos, 0.5), Color(0.4, 0.95, 0.85), 8, 200.0)
			damage_enemy(chained[i + 1], 9.0, Vector2.ZERO)

func try_r() -> void:
	if player.tempest < TUNE.tempest_max:
		show_message("Tempest not full!")
		return
	player.tempest = 0.0
	play_sound("spin", "whoosh")
	shake = maxf(shake, 9.0)
	slashes.append({"pos": player.pos, "dir": Vector2.RIGHT, "t": 0.3, "finisher": true, "spin": true})
	for e in enemies:
		if not e.dead and e.pos.distance_to(player.pos) <= TUNE.r_range + e.radius:
			damage_enemy(e, TUNE.r_damage + damage_bonus, (e.pos - player.pos).normalized() * 560.0)

func shift_held() -> bool:
	return Input.is_key_pressed(KEY_SHIFT)

func ex_ready() -> bool:
	return player.tempest >= TUNE.ex_cost and player.ex_cd <= 0.0

func try_ex(kind: String) -> bool:
	if not ex_ready():
		player.meter_shake = 0.35
		play_sound("deny")
		show_message("EX needs FULL Tempest!" if player.tempest < TUNE.ex_cost else "EX cooling down...")
		return false
	player.tempest = 0.0
	player.ex_cd = TUNE.ex_cooldown
	player.aim = aim_dir()
	shake = maxf(shake, 11.0)
	hitstop = maxf(hitstop, 0.06)
	spawn_particles(player.pos, Color(1, 0.82, 0.25), 34, 380.0)
	play_sound("sting", "win")
	match kind:
		"click":
			slashes.append({"pos": player.pos, "dir": player.aim, "t": 0.28, "finisher": true})
			player.vel += player.aim * 380.0
			for e in enemies:
				if e.dead: continue
				var to_e: Vector2 = e.pos - player.pos
				if to_e.length() <= 150.0 + e.radius and absf(player.aim.angle_to(to_e.normalized())) <= 1.25:
					damage_enemy(e, TUNE.ex_click_damage + damage_bonus, player.aim * 720.0)
		"parry":
			player.parry_t = 0.55
			player.parry_cd = TUNE.parry_cooldown
			slashes.append({"pos": player.pos, "dir": player.aim, "t": 0.3, "finisher": true, "spin": true})
			for e in enemies:
				if not e.dead and e.pos.distance_to(player.pos) <= 210.0 + e.radius:
					damage_enemy(e, 20.0, (e.pos - player.pos).normalized() * 640.0)
		"q":
			for e in enemies:
				if e.dead: continue
				if e.pos.distance_to(player.pos) <= TUNE.ex_q_range:
					e.vel += (player.pos - e.pos).normalized() * 900.0
					e.state = "recover"
					e.timer = TUNE.ex_q_stun
					damage_enemy(e, 14.0, Vector2.ZERO)
		"r":
			slashes.append({"pos": player.pos, "dir": Vector2.RIGHT, "t": 0.4, "finisher": true, "spin": true})
			for e in enemies:
				if not e.dead and e.pos.distance_to(player.pos) <= TUNE.ex_r_range + e.radius:
					damage_enemy(e, TUNE.ex_r_damage + damage_bonus, (e.pos - player.pos).normalized() * 760.0)
	player.tempest = 0.0 # EX spends the WHOLE meter, hits do not refund it
	return true

func input_dir() -> Vector2:
	var d := Vector2.ZERO
	if Input.is_key_pressed(KEY_A): d.x -= 1
	if Input.is_key_pressed(KEY_D): d.x += 1
	if Input.is_key_pressed(KEY_W): d.y -= 1
	if Input.is_key_pressed(KEY_S): d.y += 1
	return d.normalized() if d != Vector2.ZERO else Vector2.ZERO

func damage_enemy(e: Dictionary, dmg: float, kb: Vector2) -> void:
	if e.dead:
		return
	e.hp -= dmg
	e.flash = 0.12
	e.vel += kb
	player.tempest = minf(TUNE.tempest_max, player.tempest + TUNE.tempest_per_hit)
	spawn_particles(e.pos, e.color, 7, 220.0)
	play_sound("hit", "crunch")
	if e.hp <= 0.0:
		e.dead = true
		kills += 1
		coins += rng.randi_range(3, 8) + (40 if e.kind == "brute" else 0)
		spawn_particles(e.pos, e.color, 24, 300.0)
		var idx := enemies.find(e)
		if idx == key_holder:
			drop_pickup(e.pos, "key")
		elif rng.randf() < 0.22:
			drop_pickup(e.pos, "heart")

func damage_player(dmg: float, source: String) -> void:
	if player.dash_t > 0.0 or state != "play":
		return # dash i-frames
	player.hp -= dmg
	player.hurt_flash = 0.25
	shake = maxf(shake, 6.0)
	play_sound("hurt")
	if player.hp <= 0.0:
		player.hp = 0.0
		killer = source
		state = "dead"
		play_sound("death", "sting")
		save_score()

func break_crate(c: Dictionary) -> void:
	c.dead = true
	spawn_particles(c.pos, Color(0.75, 0.55, 0.3), 14, 240.0)
	play_sound("break")
	var idx := crates.find(c) + enemies.size()
	if idx == key_holder:
		drop_pickup(c.pos, "key")
	elif rng.randf() < 0.5:
		drop_pickup(c.pos, "coin")
	elif rng.randf() < 0.35:
		drop_pickup(c.pos, "heart")

func drop_pickup(pos: Vector2, kind: String) -> void:
	pickups.append({"pos": pos, "kind": kind, "t": 0.0})

func spawn_particles(pos: Vector2, color: Color, count: int, speed: float) -> void:
	for i in range(count):
		var a := rng.randf() * TAU
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(speed * 0.3, speed),
			"t": rng.randf_range(0.25, 0.55), "color": color, "size": rng.randf_range(2.5, 5.5)})

# ---------- update ----------
func _process(delta: float) -> void:
	if hitstop > 0.0:
		hitstop -= delta
		Engine.time_scale = 0.12
	else:
		Engine.time_scale = 1.0
	if message_t > 0.0:
		message_t -= delta
	shake = maxf(0.0, shake - delta * 34.0)
	if state == "play":
		run_time += delta
		update_player(delta)
		update_enemies(delta)
		update_projectiles(delta)
		update_world(delta)
		if room_cleared() and not door_open:
			door_open = true
			show_message("Room clear! Go east →")
			play_sound("clear")
	update_fx(delta)
	queue_redraw()

func update_player(delta: float) -> void:
	for k in ["attack_cd", "dash_cd", "parry_cd", "q_cd", "hurt_flash", "swing_t", "ex_cd", "meter_shake"]:
		player[k] = maxf(0.0, player[k] - delta)
	player.parry_t = maxf(0.0, player.parry_t - delta)
	player.tempest = maxf(0.0, player.tempest - TUNE.tempest_decay * delta)
	player.aim = aim_dir()
	if player.dash_t > 0.0:
		player.dash_t -= delta
		if "river" in blessings_owned:
			slow_trails.append({"pos": player.pos, "t": 2.2})
	else:
		var move := input_dir()
		player.vel = player.vel.lerp(move * TUNE.player_speed, 1.0 - exp(-14.0 * delta))
		if move != Vector2.ZERO:
			player.walk += delta * 11.0
	player.pos += player.vel * delta
	player.pos.x = clampf(player.pos.x, ARENA.position.x + 24, ARENA.end.x - 24)
	player.pos.y = clampf(player.pos.y, ARENA.position.y + 24, ARENA.end.y - 24)
	# lava with flashing breather: tick, then brief safe flash window
	if in_lava(player.pos) and player.dash_t <= 0.0:
		player.lava_t -= delta
		if player.lava_t <= 0.0:
			player.lava_t = TUNE.lava_tick
			damage_player(TUNE.lava_damage, "lava")
			play_sound("sizzle")
			spawn_particles(player.pos, Color(1, 0.45, 0.1), 10, 200.0)
	else:
		player.lava_t = 0.25
	# pickups
	for p in pickups:
		p.t += delta
		if player.pos.distance_to(p.pos) < 36.0 and not p.get("taken", false):
			p.taken = true
			match p.kind:
				"key":
					has_key = true
					show_message("Golden key!")
					play_sound("key", "jingle")
				"heart":
					player.hp = minf(player.max_hp, player.hp + 14.0)
					play_sound("heal")
				"coin":
					coins += rng.randi_range(4, 9)
					play_sound("coin")
	pickups = pickups.filter(func(p): return not p.get("taken", false))
	# chest
	if not chest.is_empty() and not chest.opened and player.pos.distance_to(chest.pos) < 52.0:
		if has_key:
			chest.opened = true
			has_key = false
			coins += 45
			player.hp = minf(player.max_hp, player.hp + 20.0)
			show_message("Chest! +45 coins, +20 HP")
			play_sound("chest", "unlock")
		else:
			show_message("Locked. Find the golden key!")
	# door east
	if door_open and player.pos.x > ARENA.end.x - 46 and absf(player.pos.y - ARENA.get_center().y) < 64:
		next_room()

func in_lava(pos: Vector2) -> bool:
	for r in lava_rects:
		if r.has_point(pos):
			return true
	return false

func next_room() -> void:
	if room_num < TUNE.rooms_per_floor:
		room_num += 1
		gen_room()
		show_message("Floor %d · Room %d" % [floor_num, room_num])
	elif floor_num % 5 == 0:
		state = "shop"
		play_sound("win", "clear")
	else:
		open_blessing()

func open_blessing() -> void:
	var pool := BLESSINGS.duplicate()
	pool.shuffle()
	blessing_choices = pool.slice(0, 3)
	state = "blessing"

func choose_blessing(idx: int) -> void:
	var b: Dictionary = blessing_choices[idx]
	blessings_owned.append(b.id)
	show_message(b.name + " blessing!")
	play_sound("blessing")
	floor_num += 1
	room_num = 1
	gen_room()
	state = "play"

func pick_blessing_at(pos: Vector2) -> void:
	for i in range(blessing_choices.size()):
		if blessing_card_rect(i).has_point(pos):
			choose_blessing(i)
			return

func blessing_card_rect(i: int) -> Rect2:
	return Rect2(190 + i * 310, 250, 280, 220)

# ---------- shop ----------
func shop_buy(idx: int) -> bool:
	match idx:
		0:
			if coins >= TUNE.shop_heal_cost and player.hp < player.max_hp:
				coins -= TUNE.shop_heal_cost
				player.hp = minf(player.max_hp, player.hp + 45.0)
				play_sound("buy", "heal")
				return true
		1:
			if coins >= TUNE.shop_relic_cost:
				coins -= TUNE.shop_relic_cost
				damage_bonus += 3.0
				show_message("Relic: +3 damage")
				play_sound("buy", "chest")
				return true
		2:
			if coins >= TUNE.shop_reroll_cost:
				coins -= TUNE.shop_reroll_cost
				var pool := BLESSINGS.duplicate()
				pool.shuffle()
				blessings_owned.append(pool[0].id)
				show_message("Blessing: " + pool[0].name)
				play_sound("buy", "blessing")
				return true
		3:
			if not cursed_used:
				cursed_used = true
				coins += 30
				player.max_hp -= 15.0
				player.hp = minf(player.hp, player.max_hp)
				show_message("Cursed bargain: +30 coins, -15 max HP")
				play_sound("curse", "sting")
				return true
	play_sound("deny")
	return false

func leave_shop() -> void:
	floor_num += 1
	room_num = 1
	gen_room()
	state = "play"
	show_message("Floor %d" % floor_num)

func shop_click(pos: Vector2) -> void:
	for i in range(4):
		if shop_card_rect(i).has_point(pos):
			shop_buy(i)
			return
	if Rect2(540, 560, 200, 54).has_point(pos):
		leave_shop()

func shop_card_rect(i: int) -> Rect2:
	return Rect2(90 + i * 285, 270, 260, 210)

# ---------- enemies ----------
func update_enemies(delta: float) -> void:
	var attackers := 0
	for e in enemies:
		if e.state == "windup":
			attackers += 1
	for e in enemies:
		if e.dead:
			e.fade = maxf(0.0, e.fade - delta * 0.9)
			continue
		e.flash = maxf(0.0, e.flash - delta)
		e.slow_t = maxf(0.0, e.slow_t - delta)
		for t in slow_trails:
			if e.pos.distance_to(t.pos) < 46.0:
				e.slow_t = 0.4
		if in_lava(e.pos):
			e.lava_t -= delta
			if e.lava_t <= 0.0:
				e.lava_t = TUNE.lava_tick
				damage_enemy(e, TUNE.lava_damage, Vector2.ZERO)
				if e.dead:
					continue
		var to_player: Vector2 = player.pos - e.pos
		var dist := to_player.length()
		var dir := to_player.normalized()
		var speed: float = e.speed * (0.45 if e.slow_t > 0.0 else 1.0)
		e.timer -= delta
		match e.state:
			"chase":
				if e.kind == "warrior" or e.kind == "brute":
					if dist > e.range:
						e.vel = e.vel.lerp(dir * speed, 1.0 - exp(-6.0 * delta))
						e.walk += delta * 9.0
					elif attackers < TUNE.attacker_cap or e.kind == "brute":
						e.state = "windup"
						e.timer = 0.55 if e.kind == "brute" else 0.42
						attackers += 1
						e.vel = Vector2.ZERO
					else:
						# wait their turn, circle slowly at range (no mirroring: fixed strafe dir)
						var side: Vector2 = dir.orthogonal() * e.strafe_dir
						e.vel = e.vel.lerp(side * speed * 0.45, 1.0 - exp(-5.0 * delta))
				else:
					# ranged: hold a range band, strafe, back off if crowded
					var want := 280.0
					var radial := Vector2.ZERO
					if dist < want - 50:
						radial = -dir
					elif dist > want + 60:
						radial = dir
					var side: Vector2 = dir.orthogonal() * e.strafe_dir * 0.55
					e.vel = e.vel.lerp((radial + side).normalized() * speed if (radial + side) != Vector2.ZERO else Vector2.ZERO,
						1.0 - exp(-5.0 * delta))
					e.walk += delta * 8.0
					if e.timer <= 0.0 and dist < e.range + 120.0:
						e.state = "windup"
						e.timer = 0.5
						e.vel = Vector2.ZERO
			"windup":
				e.vel = e.vel.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
				if e.timer <= 0.0:
					enemy_strike(e, dir, dist)
					e.state = "recover"
					e.timer = 0.85 if e.kind == "brute" else 0.65
			"recover":
				e.vel = e.vel.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
				if e.timer <= 0.0:
					e.state = "chase"
					e.timer = rng.randf_range(1.1, 1.9) if e.kind in ["ranger", "mage"] else 0.0
					if rng.randf() < 0.3:
						e.strafe_dir *= -1.0
		e.pos += e.vel * delta
		e.pos.x = clampf(e.pos.x, ARENA.position.x + e.radius, ARENA.end.x - e.radius)
		e.pos.y = clampf(e.pos.y, ARENA.position.y + e.radius, ARENA.end.y - e.radius)

func enemy_strike(e: Dictionary, dir: Vector2, dist: float) -> void:
	match e.kind:
		"warrior", "brute":
			e.vel += dir * (430.0 if e.kind == "brute" else 360.0)
			spawn_particles(e.pos + dir * e.radius, Color(0.8, 0.7, 0.55), 8, 180.0)
			play_sound("swing")
			if dist <= e.range + 46.0:
				if player.parry_t > 0.0:
					on_parry_success()
					e.state = "recover"
					e.timer = 1.1
				else:
					damage_player(e.damage, e.kind)
		"ranger":
			var magic := floor_num >= 3
			fire_projectile(e, dir, magic, 430.0)
		"mage":
			fire_projectile(e, dir, true, 340.0)
			if floor_num >= 4:
				fire_projectile(e, dir.rotated(0.22), true, 340.0)
				fire_projectile(e, dir.rotated(-0.22), true, 340.0)

func fire_projectile(e: Dictionary, dir: Vector2, magic: bool, speed: float) -> void:
	projectiles.append({"pos": e.pos + dir * (e.radius + 6), "vel": dir * speed,
		"magic": magic, "friendly": false, "damage": e.damage, "t": 3.0, "kind": e.kind})
	play_sound("shoot")

func update_projectiles(delta: float) -> void:
	for p in projectiles:
		p.t -= delta
		p.pos += p.vel * delta
		if p.friendly:
			for e in enemies:
				if not e.dead and p.t > 0.0 and e.pos.distance_to(p.pos) < e.radius + 8.0:
					damage_enemy(e, p.damage + 8.0, p.vel.normalized() * 300.0)
					p.t = 0.0
		else:
			if p.t > 0.0 and player.pos.distance_to(p.pos) < TUNE.player_radius + 7.0:
				if player.parry_t > 0.0:
					on_parry_success()
					if p.magic:
						p.friendly = true
						play_sound("zap")
						p.vel = aim_dir() * 620.0
						p.t = 2.0
					else:
						p.t = 0.0 # wooden arrow breaks
						spawn_particles(p.pos, Color(0.8, 0.65, 0.4), 8, 180.0)
				elif player.dash_t > 0.0:
					pass # slips past during i-frames
				else:
					damage_player(p.damage, p.kind)
					p.t = 0.0
		if not ARENA.grow(30).has_point(p.pos):
			p.t = 0.0
	projectiles = projectiles.filter(func(p): return p.t > 0.0)

func update_world(delta: float) -> void:
	for c in crates:
		if c.dead:
			c.fade = maxf(0.0, c.fade - delta * 0.9)
	if not chest.is_empty() and chest.opened:
		chest.fade = maxf(0.0, chest.fade - delta * 0.8)
	for t in slow_trails:
		t.t -= delta
	slow_trails = slow_trails.filter(func(t): return t.t > 0.0)

func update_fx(delta: float) -> void:
	for p in particles:
		p.t -= delta
		p.pos += p.vel * delta
		p.vel *= exp(-4.0 * delta)
	particles = particles.filter(func(p): return p.t > 0.0)
	for s in slashes:
		s.t -= delta
	slashes = slashes.filter(func(s): return s.t > 0.0)

# ---------- scores ----------
func save_score() -> void:
	scores.append({"floor": floor_num, "kills": kills, "time": int(run_time)})
	scores.sort_custom(func(a, b): return a.floor * 1000 + a.kills > b.floor * 1000 + b.kills)
	scores = scores.slice(0, 10)
	var f := FileAccess.open("user://scores.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(scores))

func _load_scores() -> void:
	if FileAccess.file_exists("user://scores.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("user://scores.json"))
		if parsed is Array:
			scores = parsed

# ---------- audio: synthesized in code, no files ----------
func _make_sounds() -> void:
	var defs := {
		"swing": [700.0, 0.08, 0.25, true], "hit": [180.0, 0.09, 0.5, true],
		"hurt": [110.0, 0.16, 0.55, false], "dash": [500.0, 0.12, 0.3, true],
		"parry": [1250.0, 0.18, 0.45, false], "parry_ready": [900.0, 0.07, 0.25, false],
		"shoot": [620.0, 0.09, 0.3, true], "pull": [240.0, 0.2, 0.4, false],
		"spin": [420.0, 0.35, 0.45, true], "boom": [70.0, 0.3, 0.7, true],
		"break": [300.0, 0.12, 0.45, true], "coin": [1500.0, 0.09, 0.3, false],
		"key": [1700.0, 0.22, 0.4, false], "chest": [880.0, 0.3, 0.45, false],
		"heal": [660.0, 0.25, 0.35, false], "clear": [990.0, 0.25, 0.4, false],
		"blessing": [780.0, 0.35, 0.4, false], "curse": [140.0, 0.4, 0.5, false],
		"deny": [160.0, 0.12, 0.35, false],
		"swing2": [520.0, 0.1, 0.25, true], "crunch": [90.0, 0.14, 0.6, true],
		"clang": [2100.0, 0.22, 0.4, false], "zap": [1800.0, 0.16, 0.4, true],
		"sizzle": [3200.0, 0.3, 0.22, true], "jingle": [2300.0, 0.3, 0.35, false],
		"unlock": [1040.0, 0.32, 0.45, false], "buy": [1320.0, 0.18, 0.4, false],
		"sting": [196.0, 0.55, 0.55, false], "roar": [82.0, 0.7, 0.75, true],
		"death": [220.0, 0.8, 0.55, false], "win": [1175.0, 0.5, 0.45, false],
		"click": [950.0, 0.05, 0.3, false], "whoosh": [380.0, 0.18, 0.35, true],
	}
	for name in defs:
		var d: Array = defs[name]
		sounds[name] = _tone(d[0], d[1], d[2], d[3])
	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		audio_players.append(p)

func _tone(freq: float, dur: float, vol: float, noisy: bool) -> AudioStreamWAV:
	var rate := 22050
	var frames := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames)
	var r := RandomNumberGenerator.new()
	r.seed = int(freq)
	for i in range(frames):
		var t := float(i) / rate
		var env := 1.0 - float(i) / frames
		var s := sin(TAU * freq * (1.0 - 0.4 * t / dur) * t)
		if noisy:
			s = s * 0.5 + r.randf_range(-0.7, 0.7)
		data[i] = int(clampf(128.0 + s * env * vol * 110.0, 1.0, 254.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func play_sound(name: String, layer: String = "") -> void:
	_play_one(name)
	if layer != "":
		_play_one(layer)

func _play_one(name: String) -> void:
	if muted or not sounds.has(name):
		return
	for p in audio_players:
		if not p.playing:
			p.stream = sounds[name]
			p.pitch_scale = rng.randf_range(0.92, 1.08) # repeats never sound robotic
			p.volume_db = linear_to_db(maxf(volume, 0.01))
			p.play()
			return

# ---------- drawing ----------
func _draw() -> void:
	var off := Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake)) if shake > 0.2 else Vector2.ZERO
	draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0.05, 0.06, 0.09))
	draw_set_transform(off, 0, Vector2.ONE)
	# dungeon floor tiles
	for x in range(int(ARENA.position.x), int(ARENA.end.x), 64):
		for y in range(int(ARENA.position.y), int(ARENA.end.y), 64):
			var c := Color(0.13, 0.15, 0.2) if ((x / 64 + y / 64) % 2 == 0) else Color(0.11, 0.13, 0.18)
			draw_rect(Rect2(x, y, 64, 64), c)
	draw_rect(ARENA, Color(0.45, 0.5, 0.62), false, 5)
	# lava
	for r in lava_rects:
		draw_rect(r, Color(0.85, 0.3, 0.05))
		draw_rect(r.grow(-8), Color(1, 0.55, 0.1))
		draw_rect(Rect2(r.position + Vector2(14, r.size.y * 0.42), Vector2(r.size.x - 28, 12)), Color(1, 0.8, 0.25))
	# river slow trails
	for t in slow_trails:
		draw_circle(t.pos, 42, Color(0.3, 0.7, 0.95, 0.18 * clampf(t.t, 0, 1)))
	# door east
	var door := Rect2(ARENA.end.x - 8, ARENA.get_center().y - 62, 16, 124)
	draw_rect(door, Color(0.3, 0.95, 0.55) if door_open else Color(0.4, 0.3, 0.2))
	if door_open:
		draw_string(font, door.position + Vector2(-64, -12), "EXIT →", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.5, 1, 0.65))
	# crates / barrels
	for c in crates:
		if c.fade <= 0.0:
			continue
		var col := Color(0.6, 0.42, 0.24, c.fade)
		if c.barrel:
			draw_circle(c.pos, 20, col)
			draw_arc(c.pos, 20, 0, TAU, 24, Color(0.35, 0.24, 0.14, c.fade), 4)
			draw_arc(c.pos, 12, 0, TAU, 20, Color(0.35, 0.24, 0.14, c.fade), 3)
		else:
			draw_rect(Rect2(c.pos - Vector2(20, 20), Vector2(40, 40)), col)
			draw_rect(Rect2(c.pos - Vector2(20, 20), Vector2(40, 40)), Color(0.35, 0.24, 0.14, c.fade), false, 4)
			draw_line(c.pos - Vector2(20, 20), c.pos + Vector2(20, 20), Color(0.35, 0.24, 0.14, c.fade), 3)
	# chest
	if not chest.is_empty() and chest.fade > 0.0:
		var a: float = chest.fade
		draw_rect(Rect2(chest.pos - Vector2(30, 22), Vector2(60, 44)), Color(0.55, 0.36, 0.16, a))
		draw_rect(Rect2(chest.pos - Vector2(30, 22), Vector2(60, 16)), Color(0.95, 0.75, 0.25, a))
		draw_circle(chest.pos, 8, Color(1, 0.85, 0.3, a))
		if not chest.opened and not has_key:
			draw_string(font, chest.pos + Vector2(-26, -34), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 0.85, 0.4, a))
	# pickups
	for p in pickups:
		var bob := sin(p.t * 6.0) * 4.0
		match p.kind:
			"key":
				draw_circle(p.pos + Vector2(0, bob), 10, Color(1, 0.85, 0.25))
				draw_rect(Rect2(p.pos + Vector2(8, bob - 3), Vector2(16, 6)), Color(1, 0.85, 0.25))
			"heart":
				draw_circle(p.pos + Vector2(-7, bob), 9, Color(0.95, 0.3, 0.4))
				draw_circle(p.pos + Vector2(7, bob), 9, Color(0.95, 0.3, 0.4))
				draw_colored_polygon(PackedVector2Array([p.pos + Vector2(-15, bob + 3), p.pos + Vector2(15, bob + 3), p.pos + Vector2(0, bob + 20)]), Color(0.95, 0.3, 0.4))
			"coin":
				draw_circle(p.pos + Vector2(0, bob), 10, Color(1, 0.8, 0.25))
				draw_arc(p.pos + Vector2(0, bob), 10, 0, TAU, 20, Color(0.8, 0.6, 0.1), 3)
	# enemies then player (y-sort-ish)
	var draw_list: Array = []
	for e in enemies:
		draw_list.append({"y": e.pos.y, "e": e})
	draw_list.sort_custom(func(a, b): return a.y < b.y)
	for item in draw_list:
		draw_fighter(item.e.pos, item.e.radius, item.e.color, (player.pos - item.e.pos).normalized(),
			item.e.walk, item.e.flash, item.e.fade, item.e.kind, item.e.state == "windup")
		if not item.e.dead and item.e.hp < item.e.max_hp:
			var w: float = item.e.radius * 2.0
			draw_rect(Rect2(item.e.pos + Vector2(-w / 2, -item.e.radius - 18), Vector2(w, 6)), Color(0, 0, 0, 0.55))
			draw_rect(Rect2(item.e.pos + Vector2(-w / 2, -item.e.radius - 18), Vector2(w * clampf(item.e.hp / item.e.max_hp, 0, 1), 6)), Color(0.95, 0.35, 0.3))
	if state != "title":
		var pcol := Color(0.15, 0.75, 0.7)
		if player.hurt_flash > 0.0 and int(Time.get_ticks_msec() / 70) % 2 == 0:
			pcol = Color(1, 0.4, 0.35)
		draw_fighter(player.pos, TUNE.player_radius, pcol, player.aim, player.walk, 0.0, 1.0, "hero", player.parry_t > 0.0)
		if player.parry_t > 0.0:
			draw_arc(player.pos, 40, player.aim.angle() - 1.1, player.aim.angle() + 1.1, 24, Color(0.55, 0.9, 1), 6)
	# projectiles: magic = glowing orb, wooden = arrow line
	for p in projectiles:
		if p.magic:
			draw_circle(p.pos, 11, Color(0.4, 0.85, 1) if p.friendly else Color(0.85, 0.4, 1))
			draw_circle(p.pos, 5, Color.WHITE)
		else:
			var d: Vector2 = p.vel.normalized()
			draw_line(p.pos - d * 16, p.pos + d * 10, Color(0.85, 0.7, 0.45), 4)
			draw_circle(p.pos + d * 12, 4, Color(0.9, 0.9, 0.9))
	# slash trails
	for s in slashes:
		var a := clampf(s.t / 0.16, 0.0, 1.0)
		if s.get("spin", false):
			draw_arc(s.pos, TUNE.r_range * 0.8, 0, TAU, 48, Color(1, 0.8, 0.3, a * 0.8), 12)
		else:
			var base: float = s.dir.angle()
			draw_arc(s.pos, TUNE.combo_range * 0.85, base - 0.95, base + 0.95, 28,
				Color(1, 0.75, 0.25, a) if s.finisher else Color(0.85, 0.95, 1, a), 10 if s.finisher else 7)
	for p in particles:
		draw_circle(p.pos, p.size, Color(p.color, clampf(p.t * 2.0, 0, 1)))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_hud()
	match state:
		"title": draw_title()
		"pause": draw_pause()
		"blessing": draw_blessing()
		"shop": draw_shop()
		"dead": draw_dead()

func draw_fighter(pos: Vector2, radius: float, color: Color, facing: Vector2, walk: float, flash: float, alpha: float, kind: String, windup: bool) -> void:
	if alpha <= 0.0:
		return
	var col := Color(color, alpha)
	if flash > 0.0:
		col = Color(1, 1, 1, alpha)
	# shadow
	draw_ellipse_shadow(pos + Vector2(0, radius * 0.95), radius)
	var bob := sin(walk) * 3.0
	var body := pos + Vector2(0, bob - radius * 0.35)
	var side: Vector2 = facing.orthogonal()
	# legs
	var leg_swing := sin(walk) * radius * 0.45
	draw_line(body + Vector2(0, radius * 0.55), body + side * radius * 0.4 + facing * leg_swing + Vector2(0, radius * 0.95), col.darkened(0.35), 7)
	draw_line(body + Vector2(0, radius * 0.55), body - side * radius * 0.4 - facing * leg_swing + Vector2(0, radius * 0.95), col.darkened(0.35), 7)
	# cloak for hero / cape for brute
	if kind == "hero":
		draw_colored_polygon(PackedVector2Array([
			body - facing * 6 + side * radius * 0.75, body - facing * 6 - side * radius * 0.75,
			body - facing * radius * 1.7 + Vector2(sin(walk * 0.7) * 5, radius * 0.8)]), Color(0.05, 0.5, 0.48, alpha))
	# torso
	draw_circle(body, radius * 0.82, col)
	draw_arc(body, radius * 0.82, 0, TAU, 28, col.darkened(0.4), 3)
	# head
	var head := body + Vector2(0, -radius * 0.95)
	draw_circle(head, radius * 0.52, Color(0.96, 0.8, 0.65, alpha))
	if kind == "mage":
		draw_colored_polygon(PackedVector2Array([head + Vector2(-radius * 0.6, -2), head + Vector2(radius * 0.6, -2), head + Vector2(0, -radius * 1.25)]), col)
	elif kind == "brute":
		draw_line(head + Vector2(-radius * 0.5, -radius * 0.3), head + Vector2(-radius * 0.85, -radius * 0.75), Color(0.9, 0.85, 0.7, alpha), 6)
		draw_line(head + Vector2(radius * 0.5, -radius * 0.3), head + Vector2(radius * 0.85, -radius * 0.75), Color(0.9, 0.85, 0.7, alpha), 6)
	elif kind == "ranger":
		draw_arc(head, radius * 0.58, PI, TAU, 18, col.darkened(0.15), 8)
	else:
		draw_arc(head, radius * 0.54, PI * 0.95, PI * 2.05, 18, col.darkened(0.2), 7)
	# eyes toward facing
	draw_circle(head + facing * radius * 0.28 + side * radius * 0.2, 3.2, Color(0.1, 0.1, 0.12, alpha))
	draw_circle(head + facing * radius * 0.28 - side * radius * 0.2, 3.2, Color(0.1, 0.1, 0.12, alpha))
	# weapon arm: raised high on windup = telegraph, no red boxes
	var hand := body + side * radius * 0.85 + facing * radius * 0.35
	if windup:
		hand = body + Vector2(0, -radius * 1.55) + side * radius * 0.4
		draw_circle(body, radius * 1.25, Color(1, 0.85, 0.3, 0.16 * alpha))
	draw_line(body + side * radius * 0.55, hand, col.darkened(0.2), 7)
	var tip := hand + (facing if not windup else Vector2(0.4, -1).normalized()) * radius * 1.25
	draw_line(hand, tip, Color(0.88, 0.9, 0.95, alpha), 5)
	draw_line(body - side * radius * 0.55, body - side * radius * 1.0 + facing * radius * 0.2, col.darkened(0.2), 7)

func draw_ellipse_shadow(pos: Vector2, radius: float) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		pts.append(pos + Vector2(cos(a) * radius * 0.95, sin(a) * radius * 0.32))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))

func text(t: String, pos: Vector2, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, t, align, -1, size, color)

func center_text(t: String, y: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, W, size, color)

func draw_hud() -> void:
	if state == "title":
		return
	# HP bar
	draw_rect(Rect2(28, 24, 300, 24), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(30, 26, 296 * clampf(player.hp / player.max_hp, 0, 1), 20), Color(0.35, 0.9, 0.45))
	text("HP %d/%d" % [int(player.hp), int(player.max_hp)], Vector2(38, 43), 19, Color.WHITE)
	# Tempest bar
	var mshake := rng.randf_range(-5, 5) if player.meter_shake > 0.0 else 0.0
	draw_rect(Rect2(28 + mshake, 54, 300, 15), Color(0, 0, 0, 0.6))
	var full: bool = player.tempest >= TUNE.tempest_max
	var tcol := Color(1, 0.82, 0.25) if full else Color(0.95, 0.6, 0.2)
	if full and player.ex_cd <= 0.0:
		draw_rect(Rect2(26 + mshake, 52, 304, 19), Color(1, 0.82, 0.25, 0.35 + 0.2 * sin(Time.get_ticks_msec() / 120.0)))
	draw_rect(Rect2(30 + mshake, 56, 296 * clampf(player.tempest / TUNE.tempest_max, 0, 1), 11), tcol)
	var ex_label := "Tempest"
	if full and player.ex_cd <= 0.0:
		ex_label = "SHIFT EX READY!"
	elif player.ex_cd > 0.0:
		ex_label = "EX cooldown %ds" % int(ceil(player.ex_cd))
	text(ex_label, Vector2(338, 67), 18, tcol if full and player.ex_cd <= 0.0 else Color(0.55, 0.58, 0.65))
	text("Floor %d · Room %d/%d" % [floor_num, room_num, TUNE.rooms_per_floor], Vector2(980, 42), 24, Color.WHITE)
	text("Coins %d%s" % [coins, "  KEY" if has_key else ""], Vector2(980, 72), 21, Color(1, 0.85, 0.35))
	# room pips minimap
	for i in range(TUNE.rooms_per_floor):
		var c := Color(0.4, 0.95, 0.6) if i + 1 < room_num else (Color(1, 0.85, 0.3) if i + 1 == room_num else Color(0.3, 0.33, 0.4))
		draw_rect(Rect2(980 + i * 44, 86, 36, 22), c)
	# cooldown pips
	var cds := [["E parry", player.parry_cd], ["SPACE dash", player.dash_cd], ["Q pull", player.q_cd]]
	for i in range(cds.size()):
		var ready: bool = cds[i][1] <= 0.0
		text(cds[i][0], Vector2(28 + i * 150, 700), 18, Color(0.6, 1, 0.7) if ready else Color(0.45, 0.48, 0.55))
	if not blessings_owned.is_empty():
		text("Blessings: " + ", ".join(blessings_owned), Vector2(520, 700), 18, Color(0.75, 0.85, 1))
	if message_t > 0.0:
		center_text(message, 120, 30, Color(1, 0.92, 0.6))

func panel() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0.03, 0.04, 0.07, 0.82))

func draw_title() -> void:
	panel()
	center_text("ARENA BRAWLER", 210, 84, Color(0.35, 0.95, 0.88))
	center_text(VERSION + " · Godot 4", 262, 28, Color(1, 0.85, 0.35))
	draw_fighter(Vector2(W / 2, 400), 34, Color(0.15, 0.75, 0.7), Vector2.RIGHT, Time.get_ticks_msec() / 160.0, 0, 1, "hero", false)
	center_text("WASD move · Mouse aim · Click combo", 520, 26, Color.WHITE)
	center_text("E parry · SPACE dash · Q pull · R Tempest", 552, 26, Color(0.8, 0.87, 1))
	center_text("SHIFT + move = EX super (full Tempest only!)", 588, 24, Color(1, 0.85, 0.35))
	center_text("Click or ENTER to fight", 640, 34, Color(0.55, 1, 0.65))

func draw_pause() -> void:
	panel()
	center_text("PAUSED", 170, 56, Color.WHITE)
	center_text("Done: combat, dungeon, blessings, shop, boss", 260, 24, Color(0.7, 1, 0.75))
	center_text("In progress: Godot art + sound polish", 300, 24, Color(1, 0.9, 0.6))
	center_text("Not done: hub, online leaderboard, controller", 340, 24, Color(1, 0.65, 0.6))
	center_text("Sound: %s · Volume %d%%  (M mute, +/- volume)" % ["OFF" if muted else "ON", int(volume * 100)], 420, 24, Color.WHITE)
	center_text("F = copy feedback · ESC = resume", 470, 24, Color(0.8, 0.87, 1))

func draw_blessing() -> void:
	panel()
	center_text("CHOOSE A BLESSING", 170, 48, Color(1, 0.88, 0.45))
	for i in range(blessing_choices.size()):
		var b: Dictionary = blessing_choices[i]
		var r := blessing_card_rect(i)
		draw_rect(r, Color(0.1, 0.12, 0.18))
		draw_rect(r, b.color, false, 5)
		draw_circle(r.get_center() + Vector2(0, -42), 36, b.color)
		draw_string(font, Vector2(r.position.x, r.position.y + 140), "%d  %s" % [i + 1, b.name], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 32, Color.WHITE)
		draw_string(font, Vector2(r.position.x, r.position.y + 182), b.desc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 21, Color(0.85, 0.9, 1))

func draw_shop() -> void:
	panel()
	center_text("REST STOP — SHOP", 150, 50, Color(0.55, 1, 0.7))
	center_text("Coins: %d" % coins, 200, 28, Color(1, 0.85, 0.35))
	var items := [
		["1  HEAL", "+45 HP", "%d coins" % TUNE.shop_heal_cost, Color(0.4, 0.95, 0.5)],
		["2  RELIC", "+3 damage", "%d coins" % TUNE.shop_relic_cost, Color(0.95, 0.75, 0.3)],
		["3  BLESSING", "Random verb change", "%d coins" % TUNE.shop_reroll_cost, Color(0.5, 0.8, 1)],
		["4  CURSED", "+30 coins, -15 max HP", "once only", Color(0.9, 0.4, 0.85)],
	]
	for i in range(4):
		var r := shop_card_rect(i)
		draw_rect(r, Color(0.1, 0.12, 0.18))
		draw_rect(r, items[i][3], false, 5)
		draw_string(font, Vector2(r.position.x, r.position.y + 66), items[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 30, Color.WHITE)
		draw_string(font, Vector2(r.position.x, r.position.y + 116), items[i][1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 21, Color(0.85, 0.9, 1))
		draw_string(font, Vector2(r.position.x, r.position.y + 162), items[i][2], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 21, Color(1, 0.85, 0.4))
	draw_rect(Rect2(540, 560, 200, 54), Color(0.15, 0.5, 0.3))
	draw_string(font, Vector2(540, 596), "5  NEXT FLOOR", HORIZONTAL_ALIGNMENT_CENTER, 200, 24, Color.WHITE)

func draw_dead() -> void:
	panel()
	center_text("YOU DIED", 190, 72, Color(0.98, 0.4, 0.35))
	center_text("Killed by: %s" % killer, 262, 28, Color.WHITE)
	center_text("Floor %d · Kills %d · Time %ds" % [floor_num, kills, int(run_time)], 308, 26, Color(0.85, 0.9, 1))
	var tip := "Tip: parry magic, dash through danger."
	if killer == "lava":
		tip = "Tip: dash across lava — no burn mid-dash."
	elif killer == "brute":
		tip = "Tip: bait the Brute swing, then punish."
	center_text(tip, 352, 24, Color(1, 0.9, 0.6))
	center_text("BEST RUNS", 430, 26, Color(1, 0.85, 0.35))
	for i in range(mini(scores.size(), 5)):
		center_text("%d. Floor %d · %d kills · %ds" % [i + 1, scores[i].floor, scores[i].kills, scores[i].time], 468 + i * 32, 22, Color.WHITE)
	center_text("Click / ENTER retry · F copy feedback", 668, 26, Color(0.55, 1, 0.65))

# ---------- smoke tests: godot --headless -- --smoke ----------
func run_smoke_tests() -> void:
	var counts := [0, 0]
	var check := func(name: String, ok: bool) -> void:
		counts[1] += 1
		if ok:
			counts[0] += 1
		print("SMOKE %s: %s" % ["PASS" if ok else "FAIL", name])
	start_run()
	check.call("run starts, enemies spawn", state == "play" and enemies.size() > 0)
	check.call("spawns spread (not all one spot)", enemies[0].pos.distance_to(enemies[enemies.size() - 1].pos) > 40.0)
	# combo damage + finisher knockback
	var e: Dictionary = enemies[0]
	e.pos = player.pos + Vector2(60, 0)
	var hp0: float = e.hp
	damage_enemy(e, 12.0, Vector2(520, 0))
	check.call("damage + knockback", e.hp < hp0 and e.vel.x > 400.0)
	# dash i-frames
	player.dash_t = 0.16
	var php: float = player.hp
	damage_player(20.0, "test")
	check.call("dash i-frames block damage", player.hp == php)
	player.dash_t = 0.0
	damage_player(10.0, "test")
	check.call("damage lands without dash", player.hp == php - 10.0)
	# parry reflect magic / break wood
	player.parry_t = 0.28
	projectiles = [{"pos": player.pos, "vel": Vector2(-300, 0), "magic": true, "friendly": false, "damage": 10.0, "t": 2.0, "kind": "mage"}]
	update_projectiles(0.016)
	check.call("parry reflects magic", projectiles.size() == 1 and projectiles[0].friendly)
	projectiles = [{"pos": player.pos, "vel": Vector2(-300, 0), "magic": false, "friendly": false, "damage": 10.0, "t": 2.0, "kind": "ranger"}]
	update_projectiles(0.016)
	check.call("parry breaks wooden arrow", projectiles.is_empty())
	# lava
	lava_rects = [Rect2(player.pos - Vector2(40, 40), Vector2(80, 80))]
	check.call("lava detection on drawn lava", in_lava(player.pos) and not in_lava(player.pos + Vector2(300, 0)))
	lava_rects.clear()
	# Q pull + tech chain
	blessings_owned.append("tech")
	enemies[1].pos = player.pos + Vector2(200, 0)
	player.q_cd = 0.0
	try_q()
	check.call("Q pulls enemy in", enemies[1].vel.x < -100.0)
	# blessings exist
	check.call("4 blessing mutations defined", BLESSINGS.size() == 4)
	# shop
	coins = 100
	player.hp = 50.0
	check.call("shop heal buys", shop_buy(0) and player.hp == 95.0 and coins == 80)
	check.call("shop relic buys", shop_buy(1) and damage_bonus == 3.0)
	var maxhp0: float = player.max_hp
	check.call("cursed bargain once", shop_buy(3) and player.max_hp == maxhp0 - 15.0 and not shop_buy(3))
	coins = 0
	check.call("shop denies broke player", not shop_buy(1))
	# R needs full tempest
	player.tempest = 50.0
	try_r()
	check.call("R blocked when not full", player.tempest == 50.0)
	player.tempest = 100.0
	var target: Dictionary = enemies[0]
	for en in enemies:
		if not en.dead:
			target = en
			break
	target.pos = player.pos + Vector2(80, 0)
	var ehp: float = target.hp
	try_r()
	check.call("R spin damages + spends", target.hp < ehp and player.tempest < 50.0)
	# boss floor gen
	floor_num = 5
	room_num = 3
	gen_room()
	var has_brute := false
	for en in enemies:
		if en.kind == "brute":
			has_brute = true
	check.call("boss on floor 5", has_brute)
	# key/chest floor
	floor_num = 1
	room_num = 3
	gen_room()
	check.call("chest + hidden key holder", not chest.is_empty() and key_holder >= 0)
	# EX: full meter only, spends all, cooldown blocks refill
	floor_num = 1
	room_num = 1
	gen_room()
	player.ex_cd = 0.0
	player.tempest = 99.0
	check.call("EX blocked at 99%", not try_ex("click") and player.tempest == 99.0)
	player.tempest = 100.0
	enemies[0].pos = player.pos + aim_dir() * 70.0
	var ex_hp: float = enemies[0].hp
	check.call("EX fires at 100% and drains to 0", try_ex("click") and player.tempest == 0.0 and enemies[0].hp < ex_hp)
	player.tempest = 100.0
	check.call("EX blocked on cooldown even refilled", not try_ex("q") and player.tempest == 100.0)
	# audio generated
	check.call("synthesized sounds generated", sounds.size() >= 18)
	print("SMOKE RESULT: %d/%d passed" % [counts[0], counts[1]])
