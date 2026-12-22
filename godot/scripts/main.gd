extends Node2D
## Arena Brawler - Godot 4 port, ALPHA v0.8.1-godot: death overlay/input, EX tap, boss HP chunk.
## PC-first: WASD + mouse. All tuning lives in the tables below.

const VERSION := "ALPHA v0.8.1-godot"
const W := 1280.0
const H := 720.0
const ARENA := Rect2(70, 90, 1140, 540)

const TUNE := {
	"player_hp": 100.0, "player_speed": 300.0, "player_radius": 20.0,
	"combo_damage": [12.0, 12.0, 14.0, 22.0], "combo_range": 92.0,
	"combo_arc": 1.9, "attack_cooldown": 0.32, "lunge": 260.0,
	"dash_speed": 820.0, "dash_time": 0.16, "dash_cooldown": 0.9,
	"parry_window": 0.28, "parry_cooldown": 0.7, "parry_heal": 4.0,
	"q_range": 300.0, "q_cooldown": 4.0, "q_time": 0.45, "q_stagger": 0.55, "r_damage": 34.0, "r_range": 170.0,
	"tempest_max": 100.0, "tempest_per_hit": 7.0, "tempest_decay": 4.0,
	"lava_damage": 6.0, "lava_tick": 0.8, "rooms_per_floor": 3,
	"attacker_cap": 2, "shop_heal_cost": 20, "shop_relic_cost": 35,
	"shop_reroll_cost": 15,
	"cleave_damage": 30.0, "cleave_range": 122.0, "cleave_arc": 2.7,
	"cleave_cooldown": 1.6, "cleave_windup": 0.22, "cleave_knockback": 780.0,
	"ex_cost": 100.0, "ex_cooldown": 12.0, "ex_click_damage": 38.0,
	"ex_q_range": 460.0, "ex_q_stun": 1.6, "ex_r_damage": 55.0, "ex_r_range": 260.0,
	"thorn_spike_tele": 0.78, "thorn_spike_active": 0.42, "thorn_spike_damage": 18.0,
	"thorn_lance_damage": 22.0, "thorn_shard_damage": 14.0, "thorn_scream_damage": 16.0,
	"thorn_phase2_at": 0.45, "input_buffer": 0.12, "hurt_invuln": 0.8,
	"death_click_delay": 1.4, "shift_tap_window": 0.25, "particle_cap": 220,
}
const ENEMY_TYPES := {
	"warrior": {"hp": 42.0, "speed": 150.0, "radius": 20.0, "damage": 12.0, "range": 58.0, "color": Color(0.85, 0.35, 0.3)},
	"ranger": {"hp": 30.0, "speed": 135.0, "radius": 18.0, "damage": 9.0, "range": 330.0, "color": Color(0.55, 0.8, 0.35)},
	"mage": {"hp": 28.0, "speed": 115.0, "radius": 18.0, "damage": 13.0, "range": 360.0, "color": Color(0.65, 0.4, 0.95)},
	"brute": {"hp": 340.0, "speed": 95.0, "radius": 42.0, "damage": 24.0, "range": 105.0, "color": Color(0.95, 0.55, 0.15)},
	# Original boss: pale bone-lance dancer, plum coat + ivory lance. Floor 10/20.
	"thorn": {"hp": 430.0, "speed": 128.0, "radius": 34.0, "damage": 18.0, "range": 150.0, "color": Color(0.42, 0.24, 0.52)},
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
var fx: Node2D
var time_global := 0.0
var boss_banner_t := 0.0
var fade_t := 0.0
var dmg_dir := Vector2.ZERO
var dmg_dir_t := 0.0
var aim_override := Vector2.ZERO
var ghosts: Array = []
var wind_streaks: Array = []
var heal_sparkles: Array = []
var cam_kick := 0.0
var parry_flash_t := 0.0
var parry_flash_dir := Vector2.RIGHT
var q_gathered: Array = []
var q_thumped := true
var ghost_timer := 0.0
var cracks: Array = []
var bone_spikes: Array = [] # {pos,t,active,hit} crack telegraph -> eruption
var scream_rings: Array = [] # {pos,r,t,hit} phase-2 shockwave
var boss_name := "BRUTE KING"
var test_mode := false # BOSS TEST: jump to boss, no score saved
var title_note := ""
var boss_color := Color(1.25, 0.72, 0.3)
var shot_dir := ""
var buffer_action := "" # input buffer: click during dash/cooldown/Q is not eaten
var buffer_t := 0.0
var dead_t := 0.0 # death click-through guard
var shift_tap_t := 0.0 # brief Shift tap still counts as EX modifier
var overlay: Node2D # top layer: death recap + boss HP bar over all world FX
var phase2_adds_spawned := false
# perf overlay + quality A/B toggles (F6 glow, F7 lights, F8 particles)
var perf_fps := 60.0
var perf_worst_ms := 16.7
var perf_window_ms := 0.0
var perf_window_t := 0.0
var perf_last_usec := 0
var glow_on := true
var lights_on := true
var particle_level := 2 # 0 off, 1 low, 2 high
var sounds := {}

func _ready() -> void:
	rng.randomize()
	font = ThemeDB.fallback_font
	if OS.has_feature("web"):
		# Web default: no bloom, low particles. First load must not lag by default.
		glow_on = false
		particle_level = 1
	fx = preload("res://scripts/fx.gd").new()
	add_child(fx)
	fx.setup()
	fx.apply_quality(glow_on, lights_on, particle_level)
	overlay = preload("res://scripts/overlay.gd").new()
	overlay.z_index = 50 # above lava shader (1), embers (6), GPU bursts (30)
	overlay.game = self
	add_child(overlay)
	_make_sounds()
	_load_scores()
	reset_player()
	if "--smoke" in OS.get_cmdline_user_args() or "--smoke" in OS.get_cmdline_args():
		run_smoke_tests()
		get_tree().quit()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shot_dir = a.trim_prefix("--shots=")
	if shot_dir != "":
		_run_screenshots()

func reset_player() -> void:
	player = {
		"pos": Vector2(220, 360), "vel": Vector2.ZERO, "hp": TUNE.player_hp,
		"max_hp": TUNE.player_hp, "aim": Vector2.RIGHT, "combo": 0,
		"attack_cd": 0.0, "dash_cd": 0.0, "dash_t": 0.0, "parry_cd": 0.0,
		"parry_t": 0.0, "q_cd": 0.0, "tempest": 0.0, "hurt_flash": 0.0,
		"lava_t": 0.0, "walk": 0.0, "swing_t": 0.0, "ex_cd": 0.0, "meter_shake": 0.0,
		"q_t": 0.0, "dash_dir": Vector2.RIGHT, "cleave_cd": 0.0, "cleave_t": 0.0, "cleave_dir": Vector2.RIGHT, "hurt_invuln_t": 0.0,
	}

func start_run() -> void:
	play_sound("click")
	test_mode = false
	title_note = ""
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
	show_message("Floor 1 - clear the room!")

func title_button_rect(i: int) -> Rect2:
	return Rect2(190 + i * 310, 548, 280, 72)

func start_boss_test(kind: String) -> void:
	play_sound("click")
	test_mode = true
	title_note = ""
	floor_num = 10 if kind == "thorn" else 5
	room_num = TUNE.rooms_per_floor
	coins = 60
	kills = 0
	run_time = 0.0
	blessings_owned = ["fire"]
	damage_bonus = 0.0
	cursed_used = false
	reset_player()
	player.tempest = TUNE.tempest_max # EX testable right away
	gen_room()
	state = "play"
	show_message("BOSS TEST - %s | full Tempest | no score" % boss_name)

func back_to_title(note: String) -> void:
	test_mode = false
	title_note = note
	state = "title"
	enemies.clear()
	projectiles.clear()
	bone_spikes.clear()
	scream_rings.clear()
	play_sound("click")

func show_message(t: String) -> void:
	message = t
	message_t = 2.6

# ---------- room generation ----------
func gen_room() -> void:
	fade_t = 0.45
	enemies.clear()
	projectiles.clear()
	crates.clear()
	pickups.clear()
	lava_rects.clear()
	slow_trails.clear()
	bone_spikes.clear()
	scream_rings.clear()
	door_open = false
	has_key = false
	phase2_adds_spawned = false
	buffer_action = ""
	buffer_t = 0.0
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
		var bk := boss_kind_for_floor(floor_num)
		spawn_enemy(bk, Vector2(ARENA.get_center().x + 260, ARENA.get_center().y))
		# Vesper is the stage: no adds in boss test phase 1, none for her at all
		# until phase 2. Brute keeps one add in a normal run only.
		if bk == "brute" and not test_mode:
			spawn_enemy("warrior", Vector2(ARENA.get_center().x + 120, ARENA.position.y + 130))
		if bk == "thorn":
			boss_name = "VESPER THORN"
			boss_color = Color(0.92, 0.82, 1.25)
			show_message("VESPER THORN - the Pale Dancer!")
			play_sound("bone_scream", "sting")
		else:
			boss_name = "BRUTE KING"
			boss_color = Color(1.25, 0.72, 0.3)
			show_message("BRUTE KING!")
			play_sound("roar", "sting")
		boss_banner_t = 2.4
	else:
		# Floor 1 is learnable: fewer, melee-first, no mage sniping room 1.
		var count := mini(3 + floor_num + room_num, 8)
		if floor_num == 1:
			count = 2 + room_num # 3 / 4 / 5
		for i in range(count):
			var kind := "warrior"
			var roll := rng.randf()
			if floor_num >= 2 and roll > 0.72:
				kind = "mage"
			elif roll > 0.45 and not (floor_num == 1 and room_num == 1):
				kind = "ranger"
			var p := Vector2(rng.randf_range(ARENA.position.x + 420, ARENA.end.x - 90),
				rng.randf_range(ARENA.position.y + 70, ARENA.end.y - 70))
			spawn_enemy(kind, p)
		if key_holder >= enemies.size() + crates.size():
			key_holder = 0

func boss_kind_for_floor(f: int) -> String:
	# Brute King floor 5/15/25..., Vesper Thorn floor 10/20/30...
	return "thorn" if (f / 5) % 2 == 0 else "brute"

func spawn_enemy(kind: String, pos: Vector2) -> void:
	var base: Dictionary = ENEMY_TYPES[kind]
	var scale_hp := 1.0 + 0.12 * float(floor_num - 1)
	var dmg_scale := 0.55 if floor_num == 1 else (0.75 if floor_num == 2 else 1.0)
	var spd_scale := 0.85 if floor_num == 1 else 1.0
	if kind in ["brute", "thorn"]:
		dmg_scale = 1.0
		spd_scale = 1.0
	enemies.append({
		"kind": kind, "pos": pos, "vel": Vector2.ZERO, "hp": base.hp * scale_hp,
		"max_hp": base.hp * scale_hp, "radius": base.radius, "damage": base.damage * dmg_scale,
		"speed": base.speed * spd_scale, "range": base.range, "color": base.color,
		"state": "chase", "timer": rng.randf_range(0.7, 1.4) if floor_num == 1 else rng.randf_range(0.2, 0.9), "flash": 0.0,
		"slow_t": 0.0, "lava_t": 0.0, "walk": rng.randf() * 6.0, "dead": false,
		"fade": 1.0, "strafe_dir": 1.0 if rng.randf() > 0.5 else -1.0,
		"stagger_t": 0.0, "spiral_t": 0.0, "gather_off": Vector2.ZERO,
		"ghost_hp": base.hp * scale_hp, "hp_flash_t": 0.0,
		"phase": 1, "move_idx": 0, "move_cd": 1.4, "attack_kind": "", "lock_dir": Vector2.LEFT, "hit_done": false,
	})

func room_cleared() -> bool:
	for e in enemies:
		if not e.dead:
			return false
	return true

# ---------- input ----------
# Shift = EX super moves (Jose pick): FULL Tempest only, spends whole meter + cooldown. Rare, special.
func toggle_pause() -> void:
	if state == "play":
		state = "pause"
	elif state == "pause":
		state = "play"

func _input(event: InputEvent) -> void:
	# Shift tap tolerance: releasing Shift opens a short EX window, so a quick
	# Shift tap + move still fires EX (full-Tempest rule unchanged).
	if event is InputEventKey and not event.echo:
		var scode: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if scode == KEY_SHIFT and not event.pressed:
			shift_tap_t = TUNE.shift_tap_window
	# Esc/P handled here, not _unhandled_input: on web the embed ate it before.
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code == KEY_ESCAPE or code == KEY_P:
			toggle_pause()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if state == "play":
			if shift_held(): try_ex("click") # Shift+RMB = EX cleave, full Tempest only
			else: try_cleave()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if state == "title":
			if title_button_rect(1).has_point(event.position):
				start_boss_test("thorn")
			elif title_button_rect(2).has_point(event.position):
				start_boss_test("brute")
			else:
				start_run()
		elif state == "play":
			if shift_held(): try_ex("click")
			else: try_attack()
		elif state == "blessing":
			pick_blessing_at(event.position)
		elif state == "shop":
			shop_click(event.position)
		elif state == "dead":
			death_confirm() # guarded: no click-through restart
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				if state == "dead":
					death_confirm() # Enter covered by same delay as click
				elif state == "title":
					start_run()
			KEY_F6:
				glow_on = not glow_on
				fx.apply_quality(glow_on, lights_on, particle_level)
				show_message("Glow %s (F6)" % ("ON" if glow_on else "OFF"))
			KEY_F7:
				lights_on = not lights_on
				fx.apply_quality(glow_on, lights_on, particle_level)
				show_message("Lights %s (F7)" % ("ON" if lights_on else "OFF"))
			KEY_F8:
				particle_level = (particle_level + 1) % 3
				fx.apply_quality(glow_on, lights_on, particle_level)
				show_message("Particles %s (F8)" % ["OFF", "LOW", "HIGH"][particle_level])
			KEY_B:
				if state == "title":
					start_boss_test("thorn")
			KEY_G:
				if state == "title":
					start_boss_test("brute")
			KEY_E:
				if state == "play":
					if shift_held(): try_ex("parry")
					else: try_parry()
			KEY_SPACE:
				if state == "dead":
					death_confirm()
				elif state == "play":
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

func death_input_ready() -> bool:
	return state == "dead" and dead_t >= TUNE.death_click_delay

func death_confirm() -> void:
	# One deliberate input AFTER the delay. Early click/Enter/Space is ignored,
	# never buffered into a restart. Test deaths return to title, no score.
	if not death_input_ready():
		return
	if test_mode:
		back_to_title("Boss test over - no score saved.")
	else:
		start_run()

func copy_feedback() -> void:
	var text := "Arena Brawler %s%s feedback: floor %d, kills %d, time %ds. Fun/Meh/Boring: " % [VERSION, " BOSS TEST" if test_mode else "", floor_num, kills, int(run_time)]
	DisplayServer.clipboard_set(text)
	show_message("Feedback copied - paste it to Jose!")

# ---------- combat ----------
func aim_dir() -> Vector2:
	if aim_override != Vector2.ZERO:
		return aim_override
	var d: Vector2 = get_global_mouse_position() - player.pos
	return d.normalized() if d.length() > 4.0 else player.aim

func can_attack() -> bool:
	return player.attack_cd <= 0.0 and player.dash_t <= 0.0 and player.q_t <= 0.0 and player.cleave_t <= 0.0

func buffer_input(action: String) -> void:
	buffer_action = action
	buffer_t = TUNE.input_buffer

func try_attack() -> bool:
	if not can_attack():
		buffer_input("attack") # no eaten clicks
		return false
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
	return true

func try_cleave() -> bool:
	# RMB heavy cleave: slow wind-up, then one wide arc. Not spammy.
	if player.cleave_cd > 0.0 or player.q_t > 0.0 or player.dash_t > 0.0 or player.cleave_t > 0.0:
		buffer_input("cleave")
		return false
	player.cleave_cd = TUNE.cleave_cooldown
	player.cleave_t = TUNE.cleave_windup
	player.cleave_dir = aim_dir()
	player.aim = player.cleave_dir
	player.vel *= 0.25 # brief slow while winding up
	play_sound("cleave_wind")
	return true

func _cleave_strike() -> void:
	var dir: Vector2 = player.cleave_dir
	slashes.append({"pos": player.pos, "dir": dir, "t": 0.30, "finisher": true, "wide": true})
	play_sound("cleave", "thump") # deep falling whoosh + thud
	shake = maxf(shake, 8.0)
	hitstop = maxf(hitstop, 0.05)
	cracks.append({"pos": player.pos + dir * 78.0, "dir": dir, "t": 0.7})
	spawn_particles(player.pos + dir * 84.0, Color(0.82, 0.72, 0.55), 30, 340.0)
	for e in enemies:
		if e.dead:
			continue
		var to_e: Vector2 = e.pos - player.pos
		if to_e.length() <= TUNE.cleave_range + e.radius and absf(dir.angle_to(to_e.normalized())) <= TUNE.cleave_arc * 0.5:
			e.spiral_t = 0.0 # gather-break: shatters grouping / charges
			e.state = "recover"
			e.timer = maxf(e.timer, 0.4)
			e.stagger_t = maxf(e.stagger_t, 0.35)
			damage_enemy(e, TUNE.cleave_damage + damage_bonus, dir * TUNE.cleave_knockback)
	for c in crates:
		if not c.dead and player.pos.distance_to(c.pos) <= TUNE.cleave_range + 18.0:
			c.hp -= TUNE.cleave_damage
			if c.hp <= 0.0:
				break_crate(c)

func explode(at: Vector2, radius: float, dmg: float) -> void:
	spawn_particles(at, Color(1, 0.55, 0.15), 26, 320.0)
	play_sound("boom")
	shake = maxf(shake, 8.0)
	for e in enemies:
		if not e.dead and e.pos.distance_to(at) <= radius + e.radius:
			damage_enemy(e, dmg, (e.pos - at).normalized() * 380.0)

func try_parry() -> void:
	if player.parry_cd > 0.0 or player.q_t > 0.0:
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
	parry_flash_t = 0.24
	parry_flash_dir = player.aim
	play_sound("parry", "clang")
	spawn_particles(player.pos + player.aim * 52.0, Color(0.6, 1.05, 1.3), 18, 300.0)
	for i in range(7):
		heal_sparkles.append({"pos": player.pos + Vector2(rng.randf_range(-26, 26), rng.randf_range(-6, 18)),
			"t": rng.randf_range(0.45, 0.8), "vel": Vector2(rng.randf_range(-14, 14), rng.randf_range(-78, -48))})
	if "mountain" in blessings_owned:
		for e in enemies:
			if not e.dead and e.pos.distance_to(player.pos) <= 150.0 + e.radius:
				damage_enemy(e, 10.0, (e.pos - player.pos).normalized() * 460.0)

func try_dash() -> bool:
	if player.dash_cd > 0.0 or player.q_t > 0.0:
		buffer_input("dash")
		return false
	# Dash-cancel recovery: dash out of swing recovery / cleave wind-up.
	if player.cleave_t > 0.0:
		player.cleave_t = 0.0
		player.cleave_cd = minf(player.cleave_cd, 0.5)
	player.attack_cd = 0.0
	player.swing_t = 0.0
	var move := input_dir()
	player.dash_dir = move if move != Vector2.ZERO else aim_dir()
	player.aim = player.dash_dir
	player.dash_t = TUNE.dash_time
	player.dash_cd = TUNE.dash_cooldown
	player.vel = player.dash_dir * TUNE.dash_speed
	cam_kick = 1.0
	ghost_timer = 0.0
	_spawn_ghost()
	play_sound("dash_low") # low falling whoosh: nothing like Q's rising suck
	return true

func _spawn_ghost() -> void:
	ghosts.append({"pos": player.pos, "aim": player.dash_dir, "walk": player.walk, "t": 0.46, "max_t": 0.46})

func start_vortex(range_: float, stagger: float) -> Array:
	# Q silhouette: hero roots in place, world spirals INTO the hero.
	player.q_t = TUNE.q_time
	player.vel = Vector2.ZERO
	player.aim = aim_dir()
	q_thumped = false
	q_gathered.clear()
	wind_streaks.clear()
	for i in range(28):
		wind_streaks.append({"angle": rng.randf() * TAU, "radius": rng.randf_range(90.0, range_),
			"spin": rng.randf_range(5.5, 9.0), "shrink": rng.randf_range(430.0, 640.0)})
	var chained: Array = []
	var slot := 0
	for e in enemies:
		if e.dead:
			continue
		if e.pos.distance_to(player.pos) <= range_:
			e.spiral_t = TUNE.q_time
			e.stagger_t = maxf(e.stagger_t, stagger)
			e.gather_off = Vector2((slot % 3 - 1) * 44.0, (slot / 3) * 38.0 - 12.0)
			slot += 1
			e.vel += (player.pos - e.pos).normalized() * 300.0
			chained.append(e)
			q_gathered.append(e)
	return chained

func try_q() -> void:
	if player.q_cd > 0.0 or player.dash_t > 0.0:
		return
	player.q_cd = TUNE.q_cooldown
	play_sound("vacuum") # rising suck, pitch climbs — opposite of dash
	var chained := start_vortex(TUNE.q_range, TUNE.q_stagger)
	for e in chained:
		damage_enemy(e, 6.0, Vector2.ZERO)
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
	return Input.is_key_pressed(KEY_SHIFT) or shift_tap_t > 0.0

func ex_ready() -> bool:
	return player.tempest >= TUNE.ex_cost and player.ex_cd <= 0.0

func try_ex(kind: String) -> bool:
	shift_tap_t = 0.0 # tap window consumed by the attempt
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
			play_sound("vacuum")
			for e in start_vortex(TUNE.ex_q_range, TUNE.ex_q_stun):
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
	if e.kind in ["brute", "thorn"]:
		e.ghost_hp = maxf(e.get("ghost_hp", e.hp), e.hp) # chunk shown on boss bar
		e.hp_flash_t = 0.35
	e.hp -= dmg
	e.flash = 0.12
	e.vel += kb
	player.tempest = minf(TUNE.tempest_max, player.tempest + TUNE.tempest_per_hit)
	spawn_particles(e.pos, e.color, 7, 220.0)
	play_sound("hit", "crunch")
	if e.kind == "thorn" and e.phase == 1 and e.hp > 0.0 and e.hp <= e.max_hp * TUNE.thorn_phase2_at:
		thorn_phase2(e)
	if e.hp <= 0.0:
		e.dead = true
		kills += 1
		coins += rng.randi_range(3, 8) + (55 if e.kind in ["brute", "thorn"] else 0)
		spawn_particles(e.pos, e.color, 24, 300.0)
		var idx := enemies.find(e)
		if idx == key_holder:
			drop_pickup(e.pos, "key")
		elif rng.randf() < 0.22:
			drop_pickup(e.pos, "heart")

func damage_player(dmg: float, source: String) -> void:
	if player.dash_t > 0.0 or state != "play":
		return # dash i-frames
	if source != "lava" and player.hurt_invuln_t > 0.0:
		return # fair hits: no chain-delete after one mistake
	player.hp -= dmg
	if source != "lava":
		player.hurt_invuln_t = TUNE.hurt_invuln
	player.hurt_flash = 0.25
	dmg_dir_t = 0.7
	var nearest := 1e9
	for e in enemies:
		if not e.dead and e.pos.distance_to(player.pos) < nearest:
			nearest = e.pos.distance_to(player.pos)
			dmg_dir = (e.pos - player.pos).normalized()
	shake = maxf(shake, 6.0)
	play_sound("hurt")
	if player.hp <= 0.0:
		player.hp = 0.0
		killer = source
		dead_t = 0.0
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
	if particle_level == 0:
		return
	var n := count if particle_level == 2 else maxi(2, count / 2)
	# No double spawn: CPU sparks for hits, pooled GPU burst only for big moments.
	if fx and count >= 22:
		fx.burst(pos, color, n, speed)
		n = maxi(3, n / 3)
	var room: int = TUNE.particle_cap - particles.size()
	if room <= 0:
		return
	n = mini(n, room)
	for i in range(n):
		var a := rng.randf() * TAU
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(speed * 0.3, speed),
			"t": rng.randf_range(0.25, 0.55), "color": color, "size": rng.randf_range(2.5, 5.5)})

# ---------- update ----------
func _process(delta: float) -> void:
	# Perf overlay data: real frame time, worst in the last second.
	var now_usec := Time.get_ticks_usec()
	if perf_last_usec > 0:
		var ms := float(now_usec - perf_last_usec) / 1000.0
		if ms > 0.0 and ms < 1000.0:
			perf_fps = lerpf(perf_fps, 1000.0 / ms, 0.08)
			perf_window_ms = maxf(perf_window_ms, ms)
			perf_window_t += delta
			if perf_window_t >= 1.0:
				perf_worst_ms = perf_window_ms
				perf_window_ms = 0.0
				perf_window_t = 0.0
	perf_last_usec = now_usec
	if state == "dead":
		dead_t += delta
	shift_tap_t = maxf(0.0, shift_tap_t - delta)
	for e in enemies:
		if e.get("hp_flash_t", 0.0) > 0.0:
			e.hp_flash_t = maxf(0.0, e.hp_flash_t - delta)
		elif e.get("ghost_hp", e.hp) > e.hp:
			e.ghost_hp = maxf(e.hp, e.ghost_hp - e.max_hp * 0.55 * delta)
	if overlay:
		overlay.queue_redraw()
	time_global += delta
	boss_banner_t = maxf(0.0, boss_banner_t - delta)
	fade_t = maxf(0.0, fade_t - delta)
	dmg_dir_t = maxf(0.0, dmg_dir_t - delta)
	if fx:
		var mood := Color(0.74, 0.79, 0.96)
		if "fire" in blessings_owned: mood = Color(0.78, 0.62, 0.62)
		elif "river" in blessings_owned: mood = Color(0.55, 0.72, 0.92)
		elif "tech" in blessings_owned: mood = Color(0.55, 0.85, 0.82)
		var hurt := 0.0
		if state == "play" and player.hp < player.max_hp * 0.32:
			hurt = 1.0 - player.hp / (player.max_hp * 0.32)
		var chest_pos := Vector2.ZERO
		var chest_on := false
		if not chest.is_empty() and not chest.opened:
			chest_pos = chest.pos
			chest_on = true
		fx.sync(delta, player.pos if not player.is_empty() else Vector2(640, 400),
			[Vector2(ARENA.position.x + 450, ARENA.position.y - 18), Vector2(ARENA.end.x - 450, ARENA.position.y - 18)],
			lava_rects, chest_pos, chest_on, hurt, mood)
	if hitstop > 0.0:
		hitstop -= delta
		Engine.time_scale = 0.12
	else:
		Engine.time_scale = 1.0
	if message_t > 0.0:
		message_t -= delta
	shake = maxf(0.0, shake - delta * 34.0)
	cam_kick = maxf(0.0, cam_kick - delta * 5.5)
	parry_flash_t = maxf(0.0, parry_flash_t - delta)
	if state == "play":
		run_time += delta
		update_player(delta)
		update_enemies(delta)
		update_projectiles(delta)
		update_boss_hazards(delta)
		update_world(delta)
		if room_cleared() and not door_open:
			door_open = true
			show_message("Room clear! Go east >>")
			play_sound("clear")
	update_fx(delta)
	queue_redraw()

func update_player(delta: float) -> void:
	for k in ["attack_cd", "dash_cd", "parry_cd", "q_cd", "hurt_flash", "swing_t", "ex_cd", "meter_shake", "cleave_cd"]:
		player[k] = maxf(0.0, player[k] - delta)
	player.parry_t = maxf(0.0, player.parry_t - delta)
	player.hurt_invuln_t = maxf(0.0, player.hurt_invuln_t - delta)
	# Fire buffered input the moment it becomes legal.
	if buffer_t > 0.0:
		# Hold the buffer through dash/Q so a click at dash start still lands.
		if player.dash_t <= 0.0 and player.q_t <= 0.0:
			buffer_t -= delta
		if buffer_t <= 0.0:
			buffer_action = ""
		elif buffer_action == "attack" and can_attack():
			buffer_action = ""
			buffer_t = 0.0
			try_attack()
		elif buffer_action == "cleave" and player.cleave_cd <= 0.0 and player.q_t <= 0.0 and player.dash_t <= 0.0 and player.cleave_t <= 0.0:
			buffer_action = ""
			buffer_t = 0.0
			try_cleave()
		elif buffer_action == "dash" and player.dash_cd <= 0.0 and player.q_t <= 0.0:
			buffer_action = ""
			buffer_t = 0.0
			try_dash()
	if player.cleave_t > 0.0:
		player.cleave_t -= delta
		if player.cleave_t <= 0.0:
			_cleave_strike()
	if not test_mode: # boss test holds full Tempest so EX stays testable
		player.tempest = maxf(0.0, player.tempest - TUNE.tempest_decay * delta)
	if player.q_t <= 0.0:
		player.aim = aim_dir()
	if player.q_t > 0.0:
		# Vacuum pose: feet planted, hero does NOT move — enemies come to hero.
		player.q_t -= delta
		player.vel = player.vel.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))
		if player.q_t <= 0.07 and not q_thumped:
			q_thumped = true
			if not q_gathered.is_empty():
				play_sound("thump")
				shake = maxf(shake, 5.0)
				hitstop = maxf(hitstop, 0.035)
				spawn_particles(player.pos + player.aim * 78.0, Color(0.75, 0.95, 1.0), 22, 260.0)
	if player.dash_t > 0.0:
		player.dash_t -= delta
		ghost_timer -= delta
		if ghost_timer <= 0.0:
			ghost_timer = 0.02
			_spawn_ghost()
		if "river" in blessings_owned:
			slow_trails.append({"pos": player.pos, "t": 2.2})
	elif player.q_t > 0.0:
		pass # rooted: no move input during vortex
	else:
		var move := input_dir()
		var spd: float = TUNE.player_speed * (0.28 if player.cleave_t > 0.0 else 1.0)
		player.vel = player.vel.lerp(move * spd, 1.0 - exp(-14.0 * delta))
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
	if test_mode:
		back_to_title("Boss test clear! No score saved.")
		return
	if room_num < TUNE.rooms_per_floor:
		room_num += 1
		gen_room()
		show_message("Floor %d | Room %d" % [floor_num, room_num])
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
		if e.spiral_t > 0.0:
			# Vacuum: spiral inward to a gather point in front of the hero.
			e.spiral_t -= delta
			var gather: Vector2 = player.pos + player.aim * 82.0 + e.gather_off
			var to_g: Vector2 = gather - e.pos
			var tang: Vector2 = to_g.normalized().orthogonal() * 330.0
			e.vel = to_g.normalized() * 640.0 + tang
			e.walk += delta * 19.0
			e.pos += e.vel * delta
			e.pos.x = clampf(e.pos.x, ARENA.position.x + e.radius, ARENA.end.x - e.radius)
			e.pos.y = clampf(e.pos.y, ARENA.position.y + e.radius, ARENA.end.y - e.radius)
			continue
		if e.stagger_t > 0.0:
			e.stagger_t -= delta
			e.vel = e.vel.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
			e.pos += e.vel * delta
			e.pos.x = clampf(e.pos.x, ARENA.position.x + e.radius, ARENA.end.x - e.radius)
			e.pos.y = clampf(e.pos.y, ARENA.position.y + e.radius, ARENA.end.y - e.radius)
			continue
		if e.kind == "thorn":
			update_thorn(e, delta, dir, dist, speed)
			e.pos += e.vel * delta
			e.pos.x = clampf(e.pos.x, ARENA.position.x + e.radius, ARENA.end.x - e.radius)
			e.pos.y = clampf(e.pos.y, ARENA.position.y + e.radius, ARENA.end.y - e.radius)
			continue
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


# ---------- Vesper Thorn: original bone-lance dancer boss ----------
# Cycle: bone spikes -> bone shards -> lance thrust -> (phase2 scream). Telegraphs first, always.
func update_thorn(e: Dictionary, delta: float, dir: Vector2, dist: float, speed: float) -> void:
	var fast: float = 1.22 if e.phase == 2 else 1.0
	match e.state:
		"chase":
			# Dancer footwork: hold mid range, circle with fixed strafe (no mirroring).
			var want := 265.0
			var radial := Vector2.ZERO
			if dist < want - 55.0: radial = -dir
			elif dist > want + 70.0: radial = dir
			var side: Vector2 = dir.orthogonal() * e.strafe_dir * 0.72
			var mv: Vector2 = radial + side
			e.vel = e.vel.lerp(mv.normalized() * speed * fast if mv != Vector2.ZERO else Vector2.ZERO, 1.0 - exp(-5.0 * delta))
			e.walk += delta * 10.0 * fast
			e.move_cd -= delta * fast
			if e.move_cd <= 0.0:
				thorn_choose_move(e, dir, dist)
		"thorn_windup":
			e.vel = e.vel.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
			if e.timer <= 0.0:
				thorn_release(e, dir)
		"thorn_lance":
			e.vel = e.lock_dir * 980.0
			e.walk += delta * 22.0
			spawn_particles(e.pos + Vector2(0, -14), Color(0.92, 0.86, 0.72), 2, 120.0)
			if not e.hit_done and player.pos.distance_to(e.pos) < e.radius + TUNE.player_radius + 16.0:
				e.hit_done = true
				if player.parry_t > 0.0:
					on_parry_success()
					e.state = "recover"; e.timer = 1.0
				else:
					damage_player(TUNE.thorn_lance_damage, "Vesper Thorn")
			if e.timer <= 0.0 and e.state == "thorn_lance":
				e.state = "recover"; e.timer = 0.75
		"recover":
			e.vel = e.vel.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
			if e.timer <= 0.0:
				e.state = "chase"
				e.move_cd = rng.randf_range(0.85, 1.35) / fast
				if rng.randf() < 0.45: e.strafe_dir *= -1.0
		_:
			e.state = "chase"

func thorn_choose_move(e: Dictionary, dir: Vector2, dist: float) -> void:
	var cycle: Array = ["spikes", "shards", "lance", "spikes_ring", "shards", "lance"]
	if e.phase == 2:
		cycle = ["spikes", "scream", "shards", "lance", "spikes_ring", "scream", "lance"]
	e.attack_kind = cycle[e.move_idx % cycle.size()]
	e.move_idx += 1
	e.lock_dir = dir
	e.state = "thorn_windup"
	match e.attack_kind:
		"spikes", "spikes_ring":
			e.timer = 0.5
			play_sound("bone_crack")
			show_message("Bone spikes - move!")
		"shards":
			e.timer = 0.48
			play_sound("bone_rattle")
		"lance":
			e.timer = 0.58
			play_sound("lance_wind")
			show_message("Lance thrust - dash!")
		"scream":
			e.timer = 0.62
			play_sound("bone_scream")

func thorn_release(e: Dictionary, dir: Vector2) -> void:
	match e.attack_kind:
		"spikes":
			start_bone_spikes(e, false)
			e.state = "recover"; e.timer = 0.8
		"spikes_ring":
			start_bone_spikes(e, true)
			e.state = "recover"; e.timer = 0.9
		"shards":
			var n: int = 7 if e.phase == 2 else 5
			for i in range(n):
				var a := lerpf(-0.42, 0.42, float(i) / float(maxi(n - 1, 1)))
				fire_bone_shard(e, dir.rotated(a))
			play_sound("shard_throw")
			e.state = "recover"; e.timer = 0.8
		"lance":
			e.lock_dir = dir
			e.hit_done = false
			e.state = "thorn_lance"; e.timer = 0.34
			play_sound("lance_whoosh")
			shake = maxf(shake, 4.0)
		"scream":
			thorn_scream(e)
			e.state = "recover"; e.timer = 1.0

func start_bone_spikes(e: Dictionary, ring: bool) -> void:
	# Crack telegraphs first (no red boxes); damage only on eruption.
	if ring:
		for i in range(9):
			var a := TAU * float(i) / 9.0
			var pos: Vector2 = player.pos + Vector2(cos(a), sin(a) * 0.78) * 132.0
			_add_spike(pos)
		_add_spike(player.pos)
	else:
		var dir: Vector2 = (player.pos - e.pos).normalized()
		for i in range(6):
			_add_spike(e.pos + dir * (95.0 + i * 78.0) + dir.orthogonal() * sin(float(i) * 1.7) * 26.0)
		_add_spike(player.pos + player.vel * 0.35)
	play_sound("bone_crack")

func _add_spike(pos: Vector2) -> void:
	pos.x = clampf(pos.x, ARENA.position.x + 34, ARENA.end.x - 34)
	pos.y = clampf(pos.y, ARENA.position.y + 34, ARENA.end.y - 34)
	bone_spikes.append({"pos": pos, "t": TUNE.thorn_spike_tele, "active": false, "hit": false, "seed": rng.randf() * 10.0})

func fire_bone_shard(e: Dictionary, dir: Vector2) -> void:
	projectiles.append({"pos": e.pos + dir * (e.radius + 10) + Vector2(0, -18), "vel": dir * 470.0,
		"magic": true, "friendly": false, "damage": TUNE.thorn_shard_damage, "t": 3.0, "kind": "thorn", "shard": true})

func thorn_phase2(e: Dictionary) -> void:
	e.phase = 2
	e.speed *= 1.18
	e.state = "recover"; e.timer = 0.9
	e.move_cd = 0.7
	show_message("VESPER THORN SCREAMS!")
	shake = maxf(shake, 11.0)
	hitstop = maxf(hitstop, 0.07)
	spawn_particles(e.pos + Vector2(0, -30), Color(0.94, 0.88, 0.74), 42, 380.0)
	thorn_scream(e)
	# Adds only now, at the edges, staggered - phase 1 is Vesper alone.
	if not phase2_adds_spawned:
		phase2_adds_spawned = true
		spawn_enemy("warrior", Vector2(ARENA.end.x - 90, ARENA.position.y + 90))
		spawn_enemy("mage", Vector2(ARENA.end.x - 90, ARENA.end.y - 90))
		for i in range(enemies.size() - 2, enemies.size()):
			enemies[i].stagger_t = 0.8

func thorn_scream(e: Dictionary) -> void:
	play_sound("bone_scream", "sting")
	scream_rings.append({"pos": e.pos + Vector2(0, -16), "r": 70.0, "t": 0.0, "hit": false})

func update_boss_hazards(delta: float) -> void:
	for sp in bone_spikes:
		sp.t -= delta
		if not sp.active and sp.t <= 0.0:
			sp.active = true
			sp.t = TUNE.thorn_spike_active
			play_sound("bone_erupt")
			spawn_particles(sp.pos, Color(0.9, 0.82, 0.66), 10, 240.0)
			shake = maxf(shake, 3.5)
		if sp.active and not sp.hit and player.pos.distance_to(sp.pos) < 48.0:
			sp.hit = true
			if player.parry_t > 0.0:
				on_parry_success()
			else:
				damage_player(TUNE.thorn_spike_damage, "Vesper Thorn")
	bone_spikes = bone_spikes.filter(func(sp): return sp.t > 0.0)
	for rg in scream_rings:
		rg.t += delta
		rg.r += 430.0 * delta
		if not rg.hit and absf(player.pos.distance_to(rg.pos) - rg.r) < 34.0:
			rg.hit = true
			if player.parry_t > 0.0:
				on_parry_success()
			else:
				damage_player(TUNE.thorn_scream_damage, "Vesper Thorn")
	scream_rings = scream_rings.filter(func(rg): return rg.r < 430.0)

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
		"magic": magic, "friendly": false, "damage": e.damage, "t": 3.0, "kind": e.kind, "shard": false})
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
					damage_player(p.damage, "Vesper Thorn" if p.kind == "thorn" else p.kind)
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
	for g in ghosts:
		g.t -= delta
	ghosts = ghosts.filter(func(g): return g.t > 0.0)
	for w in wind_streaks:
		w.angle += w.spin * delta
		w.radius -= w.shrink * delta
	wind_streaks = wind_streaks.filter(func(w): return w.radius > 26.0 and player.q_t > 0.0)
	for c in cracks:
		c.t -= delta
	cracks = cracks.filter(func(c): return c.t > 0.0)
	for h in heal_sparkles:
		h.t -= delta
		h.pos += h.vel * delta
	heal_sparkles = heal_sparkles.filter(func(h): return h.t > 0.0)

# ---------- scores ----------
func save_score() -> void:
	if test_mode:
		return # boss test never pollutes leaderboard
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
	# Signature sweeps: Q climbs, dash falls. Opposite shapes, unmistakable.
	sounds["vacuum"] = _sweep(170.0, 980.0, 0.46, 0.5, true)
	sounds["dash_low"] = _sweep(340.0, 85.0, 0.19, 0.42, true)
	sounds["thump"] = _sweep(95.0, 42.0, 0.22, 0.65, false)
	sounds["cleave"] = _sweep(540.0, 65.0, 0.30, 0.62, true)
	sounds["cleave_wind"] = _sweep(130.0, 430.0, 0.22, 0.30, true)
	sounds["bone_crack"] = _sweep(900.0, 180.0, 0.28, 0.5, true)
	sounds["bone_erupt"] = _sweep(140.0, 720.0, 0.24, 0.62, true)
	sounds["bone_rattle"] = _sweep(1500.0, 900.0, 0.2, 0.35, true)
	sounds["shard_throw"] = _sweep(1900.0, 700.0, 0.18, 0.4, true)
	sounds["lance_wind"] = _sweep(220.0, 660.0, 0.5, 0.32, true)
	sounds["lance_whoosh"] = _sweep(880.0, 120.0, 0.3, 0.55, true)
	sounds["bone_scream"] = _sweep(620.0, 1750.0, 0.62, 0.6, false)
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

func _sweep(f0: float, f1: float, dur: float, vol: float, noisy: bool) -> AudioStreamWAV:
	var rate := 22050
	var frames := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames)
	var r := RandomNumberGenerator.new()
	r.seed = int(f0 + f1)
	var phase := 0.0
	for i in range(frames):
		var u := float(i) / frames
		var freq := lerpf(f0, f1, u)
		phase += TAU * freq / rate
		var env := sin(PI * clampf(u, 0.0, 1.0))
		var smp := sin(phase)
		if noisy:
			smp = smp * 0.45 + r.randf_range(-0.65, 0.65)
		data[i] = int(clampf(128.0 + smp * env * vol * 115.0, 1.0, 254.0))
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
			p.pitch_scale = 1.0 if name in ["vacuum", "dash_low", "thump", "cleave", "cleave_wind", "bone_crack", "bone_erupt", "bone_scream", "lance_whoosh"] else rng.randf_range(0.92, 1.08)
			p.volume_db = linear_to_db(maxf(volume, 0.01))
			p.play()
			return

# ---------- drawing: isometric dungeon, lighting-friendly ----------
func _hash2(x: int, y: int) -> float:
	var n := sin(float(x * 127 + y * 311)) * 43758.5453
	return n - floorf(n)

func _diamond(center: Vector2, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(0, -h / 2), center + Vector2(w / 2, 0),
		center + Vector2(0, h / 2), center + Vector2(-w / 2, 0)])

func _iso_box(pos: Vector2, w: float, d: float, height: float, top: Color, left: Color, right: Color) -> void:
	var t := pos + Vector2(0, -height)
	var top_pts := _diamond(t, w, d)
	var l := top_pts[3]
	var b := top_pts[2]
	var r := top_pts[1]
	draw_colored_polygon(PackedVector2Array([l, b, b + Vector2(0, height), l + Vector2(0, height)]), left)
	draw_colored_polygon(PackedVector2Array([b, r, r + Vector2(0, height), b + Vector2(0, height)]), right)
	draw_colored_polygon(top_pts, top)
	draw_polyline(PackedVector2Array([top_pts[0], top_pts[1], top_pts[2], top_pts[3], top_pts[0]]), top.darkened(0.45), 2.0)

func _glow(pos: Vector2, radius: float, color: Color) -> void:
	for i in range(3):
		var r := radius * (1.0 - i * 0.28)
		draw_circle(pos, r, Color(color.r, color.g, color.b, color.a * (0.35 + i * 0.3)))

func _draw() -> void:
	var off := Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake)) if shake > 0.2 else Vector2.ZERO
	# backdrop: deep gradient + distant pillars + fog
	for i in range(12):
		var t := float(i) / 12.0
		draw_rect(Rect2(0, t * H, W, H / 12.0 + 1), Color(0.04 + 0.03 * t, 0.05 + 0.02 * t, 0.10 + 0.05 * (1.0 - t)))
	for i in range(7):
		var px := 40.0 + i * 195.0
		draw_rect(Rect2(px, 0, 54, 150 + _hash2(i, 7) * 90), Color(0.07, 0.08, 0.13, 0.85))
		draw_rect(Rect2(px - 8, 0, 70, 22), Color(0.09, 0.10, 0.16, 0.9))
	for i in range(5):
		var fx_ := fmod(time_global * 14.0 + i * 340.0, W + 320.0) - 160.0
		draw_circle(Vector2(fx_, 90 + i * 130), 130, Color(0.55, 0.65, 0.9, 0.045))
	var zoom := 1.0 + 0.038 * cam_kick
	draw_set_transform(off + Vector2(W, H) * 0.5 * (1.0 - zoom), 0, Vector2(zoom, zoom))
	_draw_floor()
	_draw_walls_back()
	# lava rim (shader surface drawn by fx layer beneath fighters)
	for r in lava_rects:
		var blob := PackedVector2Array()
		for i in range(18):
			var a := TAU * float(i) / 18.0
			var wob := 1.0 + 0.10 * sin(a * 3.0 + r.position.x * 0.05) + 0.06 * sin(a * 5.0)
			blob.append(r.get_center() + Vector2(cos(a) * r.size.x * 0.52, sin(a) * r.size.y * 0.58) * wob)
		draw_colored_polygon(blob, Color(0.14, 0.05, 0.03))
		var blob2 := PackedVector2Array()
		for pt in blob:
			blob2.append(r.get_center() + (pt - r.get_center()) * 0.93)
		draw_colored_polygon(blob2, Color(0.38, 0.11, 0.04))
	# river slow trails
	for t in slow_trails:
		_glow(t.pos, 48, Color(0.3, 0.7, 0.95, 0.20 * clampf(t.t, 0, 1)))
		draw_arc(t.pos, 34, 0, TAU, 28, Color(0.55, 0.85, 1, 0.35 * clampf(t.t, 0, 1)), 3)
	# door arch east
	var dc := Vector2(ARENA.end.x + 2, ARENA.get_center().y)
	if door_open:
		_glow(dc, 95, Color(0.35, 1, 0.55, 0.30))
	draw_rect(Rect2(dc.x - 14, dc.y - 78, 30, 156), Color(0.10, 0.22, 0.14) if door_open else Color(0.16, 0.12, 0.09))
	draw_rect(Rect2(dc.x - 20, dc.y - 92, 42, 20), Color(0.30, 0.34, 0.44))
	draw_rect(Rect2(dc.x - 20, dc.y + 72, 42, 20), Color(0.30, 0.34, 0.44))
	if door_open:
		draw_string(font, dc + Vector2(-86, -96), "EXIT >>", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.55, 1, 0.68))
	# props as shaded iso boxes / cylinders
	for c in crates:
		if c.fade <= 0.0:
			continue
		var a: float = c.fade
		draw_colored_polygon(_diamond(c.pos + Vector2(0, 16), 58, 26), Color(0, 0, 0, 0.35 * a))
		if c.barrel:
			draw_rect(Rect2(c.pos + Vector2(-19, -34), Vector2(38, 48)), Color(0.48, 0.30, 0.16, a))
			draw_rect(Rect2(c.pos + Vector2(-19, -34), Vector2(13, 48)), Color(0.62, 0.42, 0.24, a))
			draw_rect(Rect2(c.pos + Vector2(-19, -18), Vector2(38, 6)), Color(0.25, 0.25, 0.30, a))
			draw_rect(Rect2(c.pos + Vector2(-19, 2), Vector2(38, 6)), Color(0.25, 0.25, 0.30, a))
			draw_colored_polygon(_diamond(c.pos + Vector2(0, -34), 40, 18), Color(0.72, 0.52, 0.32, a))
		else:
			_iso_box(c.pos + Vector2(0, 14), 56, 32, 40,
				Color(0.62, 0.44, 0.25, a), Color(0.38, 0.25, 0.14, a), Color(0.49, 0.33, 0.18, a))
			draw_line(c.pos + Vector2(-20, -22), c.pos + Vector2(20, 8), Color(0.38, 0.25, 0.14, a), 4)
	if not chest.is_empty() and chest.fade > 0.0:
		var a: float = chest.fade
		if not chest.opened:
			_glow(chest.pos + Vector2(0, -16), 74 + sin(time_global * 4.0) * 8, Color(1, 0.82, 0.3, 0.30 * a))
		draw_colored_polygon(_diamond(chest.pos + Vector2(0, 24), 84, 34), Color(0, 0, 0, 0.4 * a))
		_iso_box(chest.pos + Vector2(0, 22), 76, 42, 40,
			Color(0.98, 0.78, 0.28, a), Color(0.45, 0.28, 0.12, a), Color(0.60, 0.38, 0.16, a))
		draw_circle(chest.pos + Vector2(0, -8), 9, Color(1.4, 1.1, 0.4, a))
		if not chest.opened and not has_key:
			draw_string(font, chest.pos + Vector2(-30, -52), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.87, 0.45, a))
	for p in pickups:
		var bob := sin(p.t * 6.0) * 4.0
		_glow(p.pos + Vector2(0, bob), 30, Color(1, 0.85, 0.35, 0.28))
		match p.kind:
			"key":
				draw_arc(p.pos + Vector2(-6, bob), 10, 0, TAU, 20, Color(1.3, 1.05, 0.35), 6)
				draw_line(p.pos + Vector2(2, bob), p.pos + Vector2(24, bob), Color(1.3, 1.05, 0.35), 6)
				draw_line(p.pos + Vector2(18, bob), p.pos + Vector2(18, bob + 9), Color(1.3, 1.05, 0.35), 5)
			"heart":
				draw_circle(p.pos + Vector2(-7, bob), 9, Color(1.1, 0.32, 0.42))
				draw_circle(p.pos + Vector2(7, bob), 9, Color(1.1, 0.32, 0.42))
				draw_colored_polygon(PackedVector2Array([p.pos + Vector2(-15, bob + 3), p.pos + Vector2(15, bob + 3), p.pos + Vector2(0, bob + 20)]), Color(0.95, 0.28, 0.38))
			"coin":
				draw_circle(p.pos + Vector2(0, bob), 11, Color(1.25, 0.95, 0.3))
				draw_arc(p.pos + Vector2(0, bob), 11, 0, TAU, 20, Color(0.8, 0.6, 0.1), 3)
	# Q VACUUM: inward spiral wind — unmistakably pulling toward hero
	if player.q_t > 0.0 and state == "play":
		var prog: float = 1.0 - player.q_t / TUNE.q_time
		var vc: Vector2 = player.pos + Vector2(0, -16)
		for arm in range(3):
			var pts := PackedVector2Array()
			for i in range(46):
				var u := float(i) / 45.0
				var ang := time_global * 8.0 + arm * TAU / 3.0 + u * 5.2
				var rr := lerpf(46.0, lerpf(315.0, 150.0, prog), u)
				pts.append(vc + Vector2(cos(ang) * rr, sin(ang) * rr * 0.72))
			draw_polyline(pts, Color(0.45, 1.05, 1.15, 0.62), 7)
			draw_polyline(pts, Color(0.9, 1.25, 1.3, 0.5), 3)
		for w in wind_streaks:
			var wp: Vector2 = vc + Vector2(cos(w.angle) * w.radius, sin(w.angle) * w.radius * 0.72)
			var tang := Vector2(-sin(w.angle), cos(w.angle) * 0.72).normalized()
			var inward := (vc - wp).normalized()
			draw_line(wp, wp + (tang * 0.8 + inward * 0.65).normalized() * 44.0, Color(0.75, 1.15, 1.2, 0.75), 4)
			draw_circle(wp, 3.5, Color(0.9, 1.25, 1.3, 0.9))
		var gather_pt: Vector2 = player.pos + player.aim * 82.0
		draw_arc(gather_pt, 54 + sin(time_global * 14.0) * 6, 0, TAU, 36, Color(0.5, 1.1, 1.15, 0.65), 5)
		_glow(vc, 92, Color(0.35, 0.95, 1.05, 0.30))
	# DASH GHOSTS: fading afterimages + speed lines — hero moves, world does not
	for g in ghosts:
		var ga: float = clampf(g.t / g.max_t, 0.0, 1.0) * 0.68
		draw_fighter(g.pos, TUNE.player_radius, Color(0.35, 0.95, 1.05), g.aim, g.walk, 0.0, ga, "hero", false, "", 0.8)
	if player.dash_t > 0.0 and state == "play":
		var dd: Vector2 = player.dash_dir
		for i in range(9):
			var side_off := (float(i) - 4.0) * 17.0
			var start: Vector2 = player.pos + Vector2(0, -20) + dd.orthogonal() * side_off - dd * rng.randf_range(34.0, 62.0)
			draw_line(start, start - dd * rng.randf_range(70.0, 130.0), Color(0.75, 1.1, 1.2, 0.65), 4)
	for c in cracks:
		var ca := clampf(c.t / 0.7, 0.0, 1.0)
		for i in range(7):
			var ang: float = c.dir.angle() + (float(i) - 3.0) * 0.38
			var cd := Vector2(cos(ang), sin(ang) * 0.72)
			draw_line(c.pos, c.pos + cd * (46.0 + _hash2(i, 3) * 52.0), Color(0.04, 0.03, 0.03, 0.85 * ca), 5)
			draw_line(c.pos + cd * 30.0, c.pos + cd * 58.0 + cd.orthogonal() * 14.0, Color(0.04, 0.03, 0.03, 0.7 * ca), 3.5)
	_draw_boss_hazards()
	# y-sorted fighters
	var draw_list: Array = []
	for e in enemies:
		draw_list.append({"y": e.pos.y, "e": e})
	if state != "title":
		draw_list.append({"y": player.pos.y, "e": {}})
	draw_list.sort_custom(func(a, b): return a.y < b.y)
	for item in draw_list:
		if item.e.is_empty():
			var pcol := Color(0.15, 0.78, 0.72)
			if player.hurt_flash > 0.0 and int(Time.get_ticks_msec() / 70) % 2 == 0:
				pcol = Color(1, 0.42, 0.36)
			var hero_alpha := 1.0
			if player.hurt_invuln_t > 0.0 and int(Time.get_ticks_msec() / 80) % 2 == 0:
				hero_alpha = 0.35 # visible post-hit invulnerability blink
			draw_fighter(player.pos, TUNE.player_radius, pcol, player.aim, player.walk, 0.0, hero_alpha, "hero",
				false, "q" if player.q_t > 0.0 else ("cleave" if player.cleave_t > 0.0 else ""), 1.0 if player.dash_t > 0.0 else 0.0)
			if player.parry_t > 0.0 or parry_flash_t > 0.0:
				# E SHIELD: directional arc facing aim only — never a full circle.
				var flash := clampf(parry_flash_t / 0.24, 0.0, 1.0)
				var sdir: Vector2 = parry_flash_dir if parry_flash_t > 0.0 else player.aim
				var sc: Vector2 = player.pos + Vector2(0, -18) + sdir * 16.0
				var srad := 62.0 + flash * 26.0
				var wedge := PackedVector2Array([sc])
				for i in range(17):
					var ang := sdir.angle() - 0.78 + 1.56 * float(i) / 16.0
					wedge.append(sc + Vector2(cos(ang), sin(ang)) * srad)
				draw_colored_polygon(wedge, Color(0.45, 0.95, 1.25, 0.20 + flash * 0.38))
				draw_arc(sc, srad, sdir.angle() - 0.78, sdir.angle() + 0.78, 30,
					Color(0.75, 1.25, 1.45, 0.95), 9.0 + flash * 9.0)
				draw_arc(sc, srad * 0.78, sdir.angle() - 0.66, sdir.angle() + 0.66, 26,
					Color(1.1, 1.35, 1.5, 0.55 + flash * 0.45), 4)
				if flash > 0.0:
					_glow(sc + sdir * srad * 0.8, 58.0 * flash + 18.0, Color(0.7, 1.15, 1.4, 0.55 * flash))
			for h in heal_sparkles:
				var ha := clampf(h.t / 0.6, 0.0, 1.0)
				draw_line(h.pos + Vector2(-7, 0), h.pos + Vector2(7, 0), Color(0.45, 1.25, 0.55, ha), 4)
				draw_line(h.pos + Vector2(0, -7), h.pos + Vector2(0, 7), Color(0.45, 1.25, 0.55, ha), 4)
			if ex_ready() and state == "play":
				var pulse := 0.5 + 0.5 * sin(time_global * 6.0)
				draw_arc(player.pos + Vector2(0, -16), 52 + pulse * 6, 0, TAU, 40, Color(1.5, 1.15, 0.35, 0.55 + pulse * 0.4), 4)
		else:
			var e: Dictionary = item.e
			var epose := ""
			if e.kind == "thorn":
				epose = ("thorn2:" if e.phase == 2 else "thorn:") + e.state + ":" + e.attack_kind
			draw_fighter(e.pos, e.radius, e.color, (player.pos - e.pos).normalized(),
				e.walk, e.flash, e.fade, e.kind, e.state in ["windup", "thorn_windup"], epose)
			if not e.dead and e.hp < e.max_hp and e.kind not in ["brute", "thorn"]:
				var w: float = e.radius * 2.0
				draw_rect(Rect2(e.pos + Vector2(-w / 2, -e.radius - 34), Vector2(w, 6)), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(e.pos + Vector2(-w / 2, -e.radius - 34), Vector2(w * clampf(e.hp / e.max_hp, 0, 1), 6)), Color(1.05, 0.38, 0.32))
	_draw_walls_front()
	# projectiles with glow + trails
	for p in projectiles:
		if p.get("shard", false):
			var d: Vector2 = p.vel.normalized()
			var perp := d.orthogonal()
			var scol := Color(0.55, 0.95, 1.25) if p.friendly else Color(1.02, 0.95, 0.82)
			_glow(p.pos, 30, Color(0.85, 0.75, 1.1, 0.35))
			draw_line(p.pos - d * 42.0, p.pos, Color(0.8, 0.7, 1.05, 0.55), 5)
			draw_colored_polygon(PackedVector2Array([p.pos + d * 24, p.pos - d * 14 + perp * 9, p.pos - d * 6, p.pos - d * 14 - perp * 9]), scol)
			draw_line(p.pos + d * 24, p.pos - d * 6, Color(1.2, 1.15, 1.0), 3)
		elif p.magic:
			var col := Color(0.45, 0.95, 1.3) if p.friendly else Color(1.05, 0.45, 1.3)
			_glow(p.pos, 34, Color(col.r, col.g, col.b, 0.4))
			if p.friendly:
				draw_line(p.pos - p.vel.normalized() * 74.0, p.pos, Color(0.45, 0.95, 1.35, 0.75), 8)
				draw_line(p.pos - p.vel.normalized() * 46.0, p.pos, Color(1.0, 1.3, 1.5, 0.9), 4)
			draw_circle(p.pos, 11, col)
			draw_circle(p.pos, 5, Color.WHITE)
		else:
			var d: Vector2 = p.vel.normalized()
			draw_line(p.pos - d * 20, p.pos + d * 12, Color(0.9, 0.74, 0.48), 4)
			draw_colored_polygon(PackedVector2Array([p.pos + d * 18, p.pos + d * 6 + d.orthogonal() * 5, p.pos + d * 6 - d.orthogonal() * 5]), Color(0.95, 0.95, 0.98))
			draw_line(p.pos - d * 20, p.pos - d * 12 + d.orthogonal() * 7, Color(0.85, 0.4, 0.3), 4)
	# slash arcs: filled gradient wedges
	for s in slashes:
		var a := clampf(s.t / 0.16, 0.0, 1.0)
		var center: Vector2 = s.pos + Vector2(0, -18)
		if s.get("spin", false):
			for ring in range(3):
				draw_arc(center, TUNE.r_range * (0.62 + ring * 0.16), time_global * 9.0, time_global * 9.0 + TAU * 0.85, 44,
					Color(1.45, 1.05, 0.35, a * (0.85 - ring * 0.22)), 13 - ring * 3)
		else:
			var base: float = s.dir.angle()
			var wide: bool = s.get("wide", false)
			var col := Color(1.5, 0.82, 0.30) if wide else (Color(1.45, 1.0, 0.35) if s.finisher else Color(0.8, 1.05, 1.25))
			var half_arc := 1.35 if wide else 1.05
			var base_rad: float = TUNE.cleave_range if wide else TUNE.combo_range
			for layer in range(3):
				var rad := base_rad * (1.02 - layer * 0.17)
				var pts := PackedVector2Array([center])
				for i in range(19):
					var ang := base - half_arc + half_arc * 2.0 * float(i) / 18.0
					pts.append(center + Vector2(cos(ang), sin(ang) * 0.82) * rad)
				draw_colored_polygon(pts, Color(col.r, col.g, col.b, a * (0.34 + layer * 0.26)))
			draw_arc(center, base_rad * 1.02, base - half_arc, base + half_arc, 36, Color(col.r, col.g, col.b, a), 8 if wide else 5)
	for p in particles:
		draw_circle(p.pos, p.size, Color(p.color.r * 1.4, p.color.g * 1.4, p.color.b * 1.4, clampf(p.t * 2.0, 0, 1)))
	# damage direction indicator
	if dmg_dir_t > 0.0 and dmg_dir != Vector2.ZERO and state == "play":
		var c: Vector2 = player.pos + Vector2(0, -18)
		var ang := dmg_dir.angle()
		draw_arc(c, 64, ang - 0.55, ang + 0.55, 20, Color(1.3, 0.25, 0.2, clampf(dmg_dir_t, 0, 1)), 8)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_hud()
	draw_perf_overlay()
	if boss_banner_t > 0.0 and state == "play":
		var ba := clampf(boss_banner_t / 0.5, 0.0, 1.0)
		draw_rect(Rect2(320, 196, W - 640, 60), Color(0.04, 0.02, 0.06, 0.88 * ba))
		draw_rect(Rect2(320, 196, W - 640, 60), Color(1.3, 0.55, 0.18, ba), false, 3)
		center_text(boss_name, 238, 42, Color(boss_color.r, boss_color.g, boss_color.b, ba))
	if fade_t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0, 0, 0, clampf(fade_t / 0.45, 0, 1) * 0.85))
	match state:
		"title": draw_title()
		"pause": draw_pause()
		"blessing": draw_blessing()
		"shop": draw_shop()


func _draw_boss_hazards() -> void:
	# Bone spikes: pale crack diamonds telegraph, then ivory cones erupt. No red boxes.
	for sp in bone_spikes:
		var pos: Vector2 = sp.pos
		if not sp.active:
			var u: float = 1.0 - clampf(sp.t / TUNE.thorn_spike_tele, 0.0, 1.0)
			var pulse := 0.65 + 0.35 * sin(time_global * 18.0 + float(sp.seed))
			draw_colored_polygon(_diamond(pos, 116, 58), Color(0.85, 0.20, 0.10, 0.30 + 0.22 * u))
			draw_colored_polygon(_diamond(pos, 84, 42), Color(1.0, 0.55, 0.15, 0.28 + 0.30 * u))
			draw_polyline(PackedVector2Array([pos + Vector2(0, -29), pos + Vector2(58, 0), pos + Vector2(0, 29), pos + Vector2(-58, 0), pos + Vector2(0, -29)]),
				Color(1.25, 1.05, 0.55, pulse), 6.0)
			draw_polyline(PackedVector2Array([pos + Vector2(0, -21), pos + Vector2(42, 0), pos + Vector2(0, 21), pos + Vector2(-42, 0), pos + Vector2(0, -21)]),
				Color(1.3, 0.45, 0.20, pulse), 4.0)
			for i in range(6):
				var a: float = float(sp.seed) + TAU * float(i) / 6.0
				var d := Vector2(cos(a), sin(a) * 0.5)
				draw_line(pos, pos + d * (24.0 + u * 30.0), Color(0.03, 0.02, 0.04, 0.9), 4)
			# warning nub rises as eruption nears
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-9, 4), pos + Vector2(9, 4), pos + Vector2(0, -6.0 - u * 20.0)]),
				Color(0.92, 0.86, 0.72, 0.95))
		else:
			var u2: float = clampf(sp.t / TUNE.thorn_spike_active, 0.0, 1.0)
			var hgt: float = 118.0 * clampf(sin(PI * clampf(1.0 - u2 + 0.18, 0.0, 1.0)), 0.55, 1.0)
			draw_colored_polygon(_diamond(pos + Vector2(0, 8), 96, 44), Color(0, 0, 0, 0.45))
			for k in range(3):
				var off := Vector2((float(k) - 1.0) * 22.0, absf(float(k) - 1.0) * 7.0)
				var hh := hgt * (1.0 - absf(float(k) - 1.0) * 0.28)
				var lean := sin(float(sp.seed) + float(k)) * 10.0
				draw_colored_polygon(PackedVector2Array([pos + off + Vector2(-15, 6), pos + off + Vector2(15, 6),
					pos + off + Vector2(lean, -hh)]), Color(0.72, 0.64, 0.52))
				draw_colored_polygon(PackedVector2Array([pos + off + Vector2(-15, 6), pos + off + Vector2(0, 6),
					pos + off + Vector2(lean, -hh)]), Color(1.02, 0.95, 0.82))
				draw_line(pos + off + Vector2(lean, -hh), pos + off + Vector2(-4, -hh * 0.45), Color(1.2, 1.12, 0.95), 3)
	# Scream shockwave: expanding ivory/violet double ring — dash or parry through it.
	for rg in scream_rings:
		var a: float = clampf(1.0 - rg.r / 430.0, 0.0, 1.0)
		for ring in range(3):
			var rr: float = rg.r - ring * 16.0
			if rr <= 4.0: continue
			var pts := PackedVector2Array()
			for i in range(49):
				var ang := TAU * float(i) / 48.0
				pts.append(rg.pos + Vector2(cos(ang) * rr, sin(ang) * rr * 0.78))
			draw_polyline(pts, Color(0.05, 0.02, 0.08, a * 0.85), 15.0 - ring * 3.0)
			draw_polyline(pts, Color(1.25, 1.05, 0.80, a * (1.0 - ring * 0.22)), 9.0 - ring * 2.0)
			draw_polyline(pts, Color(0.85, 0.50, 1.25, a * 0.8), 4.0)

func _draw_floor() -> void:
	# raised platform slab
	draw_colored_polygon(PackedVector2Array([
		ARENA.position + Vector2(-16, ARENA.size.y), ARENA.end + Vector2(16, 0),
		ARENA.end + Vector2(16, 30), ARENA.position + Vector2(-16, ARENA.size.y + 30)]), Color(0.10, 0.11, 0.16))
	var tw := 96.0
	var th := 48.0
	var row := 0
	var y := ARENA.position.y - th
	while y < ARENA.end.y + th:
		var xoff := (row % 2) * tw * 0.5
		var col_i := 0
		var x := ARENA.position.x - tw + xoff
		while x < ARENA.end.x + tw:
			var center := Vector2(x + tw / 2, y + th / 2)
			if ARENA.grow(30).has_point(center):
				var h := _hash2(col_i + row * 31, row * 7)
				var base := Color(0.20, 0.23, 0.33).lerp(Color(0.27, 0.30, 0.42), h)
				if (col_i + row) % 2 == 0:
					base = base.lightened(0.07)
				var pts := _diamond(center, tw - 3, th - 3)
				draw_colored_polygon(pts, base)
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.08, 0.09, 0.14, 0.8), 1.5)
				if h > 0.86: # crack
					draw_line(center + Vector2(-16, -4), center + Vector2(-2, 2), Color(0.08, 0.09, 0.13), 2)
					draw_line(center + Vector2(-2, 2), center + Vector2(14, -3), Color(0.08, 0.09, 0.13), 2)
				elif h < 0.028: # glowing rune
					var rc := Color(0.35, 0.9, 1.05, 0.30 + 0.18 * sin(time_global * 2.5 + h * 40.0))
					draw_arc(center, 9, 0, TAU, 18, rc, 2.5)
					draw_line(center + Vector2(0, -9), center + Vector2(0, 9), rc, 2.5)
			x += tw
			col_i += 1
		y += th * 0.5
		row += 1
	# center medallion
	var c := ARENA.get_center()
	draw_arc(c, 86, 0, TAU, 48, Color(0.45, 0.52, 0.72, 0.35), 3)
	draw_arc(c, 64, 0, TAU, 44, Color(0.9, 0.72, 0.32, 0.28), 2.5)

func _draw_walls_back() -> void:
	var top := ARENA.position.y
	var wall_h := 58.0
	# back wall face + top cap
	draw_rect(Rect2(ARENA.position.x - 16, top - wall_h, ARENA.size.x + 32, wall_h), Color(0.16, 0.18, 0.27))
	draw_rect(Rect2(ARENA.position.x - 22, top - wall_h - 14, ARENA.size.x + 44, 16), Color(0.34, 0.38, 0.52))
	for i in range(14):
		var bx := ARENA.position.x + i * 84.0
		draw_line(Vector2(bx, top - wall_h + 4), Vector2(bx, top - 4), Color(0.10, 0.11, 0.17, 0.7), 2)
	draw_line(Vector2(ARENA.position.x - 16, top - wall_h * 0.52), Vector2(ARENA.end.x + 16, top - wall_h * 0.52), Color(0.10, 0.11, 0.17, 0.7), 2)
	# side walls (slanted, depth)
	draw_colored_polygon(PackedVector2Array([
		Vector2(ARENA.position.x - 16, top - wall_h), Vector2(ARENA.position.x - 16, ARENA.end.y),
		Vector2(ARENA.position.x - 34, ARENA.end.y + 22), Vector2(ARENA.position.x - 34, top - wall_h + 22)]), Color(0.13, 0.15, 0.23))
	draw_colored_polygon(PackedVector2Array([
		Vector2(ARENA.end.x + 16, top - wall_h), Vector2(ARENA.end.x + 16, ARENA.end.y),
		Vector2(ARENA.end.x + 34, ARENA.end.y + 22), Vector2(ARENA.end.x + 34, top - wall_h + 22)]), Color(0.19, 0.21, 0.31))
	# pillars + 2 torches only (clean screen)
	for px in [ARENA.position.x + 190.0, ARENA.get_center().x, ARENA.end.x - 190.0]:
		draw_rect(Rect2(px - 17, top - wall_h - 26, 34, wall_h + 26), Color(0.24, 0.27, 0.39))
		draw_rect(Rect2(px - 23, top - wall_h - 38, 46, 14), Color(0.42, 0.46, 0.62))
		draw_rect(Rect2(px - 23, top - 8, 46, 10), Color(0.36, 0.40, 0.55))
		draw_line(Vector2(px - 6, top - wall_h - 20), Vector2(px - 6, top - 12), Color(0.14, 0.16, 0.24), 3)
	for tx in [ARENA.position.x + 450.0, ARENA.end.x - 450.0]:
		var tp := Vector2(tx, top - 18)
		draw_line(tp + Vector2(0, 16), tp, Color(0.35, 0.22, 0.12), 6)
		var flick := sin(time_global * 13.0 + tx) * 3.0
		_glow(tp + Vector2(flick * 0.4, -14), 36, Color(1.2, 0.6, 0.2, 0.32))
		draw_colored_polygon(PackedVector2Array([
			tp + Vector2(-9, -2), tp + Vector2(9, -2), tp + Vector2(flick, -38)]), Color(1.35, 0.62, 0.16))
		draw_colored_polygon(PackedVector2Array([
			tp + Vector2(-5, -4), tp + Vector2(5, -4), tp + Vector2(flick * 0.6, -20)]), Color(1.5, 1.05, 0.4))

func _draw_walls_front() -> void:
	var bot := ARENA.end.y
	draw_rect(Rect2(ARENA.position.x - 34, bot, ARENA.size.x + 68, 26), Color(0.22, 0.25, 0.37))
	draw_rect(Rect2(ARENA.position.x - 34, bot, ARENA.size.x + 68, 7), Color(0.44, 0.48, 0.64))
	for i in range(8):
		var px := ARENA.position.x + 60.0 + i * 150.0
		draw_rect(Rect2(px, bot - 8, 26, 34), Color(0.28, 0.31, 0.45))
		draw_rect(Rect2(px - 3, bot - 13, 32, 8), Color(0.46, 0.50, 0.66))

func draw_fighter(pos: Vector2, radius: float, color: Color, facing: Vector2, walk: float, flash: float, alpha: float, kind: String, windup: bool, pose: String = "", stretch: float = 0.0) -> void:
	if alpha <= 0.0:
		return
	if kind == "thorn":
		_draw_thorn(pos, radius, facing, walk, flash, alpha, windup, pose)
		return
	var r := radius * 1.18
	var col := Color(color, alpha)
	if flash > 0.0:
		col = Color(1.25, 1.25, 1.25, alpha)
	var moving := absf(sin(walk)) > 0.05
	var bob := absf(sin(walk)) * -4.0
	var squash := 1.0 + sin(walk * 2.0) * 0.05
	draw_colored_polygon(_diamond(pos + Vector2(0, r * 0.92), r * 2.1, r * 0.62), Color(0, 0, 0, 0.42 * alpha))
	var body := pos + Vector2(0, bob - r * 0.52) + facing * stretch * 12.0
	var side: Vector2 = facing.orthogonal()
	# cloak / cape behind, layered sway
	if kind == "hero" or kind == "brute":
		var sway := sin(time_global * 5.0 + walk) * 7.0
		var cloak_dir: Vector2 = facing if pose == "q" else -facing # Q: cloak sucked forward
		var cloak_col := Color(0.04, 0.42, 0.44, alpha) if kind == "hero" else Color(0.42, 0.10, 0.12, alpha)
		draw_colored_polygon(PackedVector2Array([
			body + cloak_dir * 4 + side * r * 0.85, body + cloak_dir * 4 - side * r * 0.85,
			body + cloak_dir * r * 1.9 + Vector2(sway, r * 1.05),
			body + cloak_dir * r * 1.2 + Vector2(sway * 0.5, r * 0.7)]), cloak_col)
		draw_colored_polygon(PackedVector2Array([
			body + cloak_dir * 2 + side * r * 0.55, body + cloak_dir * 2 - side * r * 0.55,
			body + cloak_dir * r * 1.45 + Vector2(sway * 0.7, r * 0.85)]), cloak_col.lightened(0.22))
	# legs with boots
	var leg_swing := 0.0 if pose == "q" else sin(walk) * r * 0.5 # Q: feet planted wide
	for sgn in [1.0, -1.0]:
		var hip: Vector2 = body + side * r * 0.34 * sgn + Vector2(0, r * 0.62)
		var foot: Vector2 = hip + facing * leg_swing * sgn + Vector2(0, r * 0.52)
		draw_line(hip, foot, col.darkened(0.45), 9)
		draw_circle(foot, 5.5, Color(0.16, 0.12, 0.10, alpha))
	# torso: armored trapezoid with shading + belt + emblem
	var tw := r * 0.92 * squash * (1.0 - stretch * 0.20) # dash: body stretches thin
	var torso := PackedVector2Array([
		body + Vector2(-tw, -r * 0.55), body + Vector2(tw, -r * 0.55),
		body + Vector2(tw * 0.72, r * 0.78), body + Vector2(-tw * 0.72, r * 0.78)])
	draw_colored_polygon(torso, col)
	draw_colored_polygon(PackedVector2Array([
		body + Vector2(0, -r * 0.55), body + Vector2(tw, -r * 0.55),
		body + Vector2(tw * 0.72, r * 0.78), body + Vector2(0, r * 0.78)]), col.darkened(0.18))
	draw_polyline(PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[0]]), col.darkened(0.5), 3)
	draw_rect(Rect2(body + Vector2(-tw * 0.78, r * 0.42), Vector2(tw * 1.56, r * 0.22)), Color(0.22, 0.16, 0.11, alpha))
	draw_circle(body + Vector2(0, -r * 0.05), r * 0.20, Color(1.25, 1.0, 0.4, alpha) if kind == "hero" else col.lightened(0.45))
	# shoulder pads
	draw_circle(body + Vector2(-tw, -r * 0.5), r * 0.34, col.darkened(0.12))
	draw_circle(body + Vector2(tw, -r * 0.5), r * 0.34, col.darkened(0.28))
	# head + identity gear
	var head := body + Vector2(facing.x * 3, -r * 1.08 + bob * 0.4)
	draw_circle(head, r * 0.46, Color(0.92, 0.72, 0.55, alpha))
	draw_arc(head, r * 0.46, 0, TAU, 24, Color(0.55, 0.38, 0.26, alpha), 2.5)
	match kind:
		"hero":
			draw_arc(head + Vector2(0, -3), r * 0.48, PI * 0.95, PI * 2.05, 20, Color(0.16, 0.14, 0.20, alpha), 11)
			draw_arc(head + Vector2(0, -1), r * 0.49, PI * 1.05, PI * 1.95, 20, Color(0.95, 0.45, 0.25, alpha), 5)
			draw_line(head + Vector2(-r * 0.5, -r * 0.25), head + Vector2(-r * 0.95, r * 0.35 + sin(time_global * 6.0) * 4), Color(0.95, 0.45, 0.25, alpha), 7)
		"mage":
			draw_colored_polygon(PackedVector2Array([head + Vector2(-r * 0.78, -r * 0.12), head + Vector2(r * 0.78, -r * 0.12), head + Vector2(r * 0.16, -r * 1.5)]), col.darkened(0.1))
			draw_circle(head + Vector2(r * 0.16, -r * 1.5), 5, Color(1.2, 0.85, 1.3, alpha))
			draw_rect(Rect2(head + Vector2(-r * 0.82, -r * 0.2), Vector2(r * 1.64, 7)), col.darkened(0.35))
		"brute":
			for sgn in [1.0, -1.0]:
				draw_colored_polygon(PackedVector2Array([
					head + Vector2(sgn * r * 0.42, -r * 0.34), head + Vector2(sgn * r * 0.62, -r * 0.1),
					head + Vector2(sgn * r * 0.98, -r * 0.82)]), Color(0.93, 0.87, 0.72, alpha))
			draw_rect(Rect2(head + Vector2(-r * 0.55, -r * 0.62), Vector2(r * 1.1, r * 0.3)), Color(0.35, 0.36, 0.42, alpha))
		"ranger":
			draw_arc(head, r * 0.62, PI * 0.85, PI * 2.15, 20, col.darkened(0.25), 13)
		_:
			draw_arc(head, r * 0.57, PI * 0.92, PI * 2.08, 20, Color(0.55, 0.58, 0.66, alpha), 11)
			draw_line(head + Vector2(0, -r * 0.58), head + Vector2(0, -r * 0.95), Color(0.9, 0.3, 0.28, alpha), 6)
	# eyes (angry for enemies)
	var eye_col := Color(0.08, 0.08, 0.10, alpha)
	if kind != "hero":
		eye_col = Color(1.25, 0.3, 0.22, alpha)
	draw_circle(head + facing * r * 0.30 + side * r * 0.22, 3.6, eye_col)
	draw_circle(head + facing * r * 0.30 - side * r * 0.22, 3.6, eye_col)
	# weapon arm: windup raised + ground crack telegraph (no red boxes)
	var hand: Vector2 = body + side * r * 0.95 + facing * r * 0.4 + Vector2(0, r * 0.30)
	if pose == "q":
		hand = body + facing * r * 0.55 + Vector2(0, -r * 1.55) # weapon raised, pulling the wind in
	elif pose == "cleave":
		hand = body - facing * r * 0.35 + Vector2(0, -r * 1.85) # weapon cocked back, heavy wind-up
	if windup:
		hand = body + Vector2(side.x * r * 0.5, -r * 1.75)
		_glow(body, r * 1.7, Color(1.2, 0.85, 0.3, 0.20 * alpha))
		for i in range(5):
			var a := TAU * float(i) / 5.0 + 0.4
			draw_line(pos + Vector2(cos(a), sin(a) * 0.5) * r * 0.7,
				pos + Vector2(cos(a), sin(a) * 0.5) * r * 1.45, Color(0.05, 0.04, 0.03, 0.75 * alpha), 3.5)
		draw_string(font, head + Vector2(-6, -r * 1.15), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1.3, 0.85, 0.3, alpha))
	draw_line(body + Vector2(tw * 0.9, -r * 0.45), hand, col.darkened(0.25), 9)
	var wdir := Vector2(0.3, -1).normalized() if pose == "q" else (Vector2(-0.55, -1).normalized() if pose == "cleave" else (facing.rotated(0.38) if not windup else Vector2(0.45, -1).normalized()))
	var tip := hand + wdir * r * 1.28
	match kind:
		"ranger":
			draw_arc(hand + facing * 8, r * 0.95, facing.angle() - 1.25, facing.angle() + 1.25, 22, Color(0.45, 0.30, 0.16, alpha), 6)
			var b1 := hand + facing * 8 + Vector2(cos(facing.angle() - 1.25), sin(facing.angle() - 1.25)) * r * 0.95
			var b2 := hand + facing * 8 + Vector2(cos(facing.angle() + 1.25), sin(facing.angle() + 1.25)) * r * 0.95
			draw_line(b1, b2, Color(0.9, 0.9, 0.92, alpha), 2)
		"mage":
			draw_line(hand + Vector2(0, r * 0.5), tip, Color(0.4, 0.26, 0.15, alpha), 6)
			_glow(tip, 30, Color(1.05, 0.5, 1.3, 0.4 * alpha))
			draw_circle(tip, 8, Color(1.2, 0.65, 1.4, alpha))
		_:
			# blade: filled tapered polygon + bright edge
			var perp := wdir.orthogonal()
			draw_colored_polygon(PackedVector2Array([
				hand + perp * 7, hand - perp * 7, tip - perp * 2, tip + wdir * 14]), Color(0.42, 0.54, 0.72, alpha))
			draw_line(hand, tip + wdir * 10, Color(1.25, 1.3, 1.4, alpha), 2.5)
			draw_line(hand + perp * 10, hand - perp * 10, Color(0.85, 0.65, 0.25, alpha), 5)
	draw_line(body + Vector2(-tw * 0.9, -r * 0.45), body + Vector2(-tw * 1.25, r * 0.25), col.darkened(0.3), 9)


# Vesper Thorn — ORIGINAL design: plum dancer coat, ivory bob + single bone horn,
# segmented bone lance. No face markings. Phase 2: back spikes + spiked hair + scream mouth.
func _draw_thorn(pos: Vector2, radius: float, facing: Vector2, walk: float, flash: float, alpha: float, windup: bool, pose: String) -> void:
	var phase2 := pose.begins_with("thorn2")
	var r := radius * 1.22
	var bob := absf(sin(walk)) * -5.0
	var side: Vector2 = facing.orthogonal()
	var body := pos + Vector2(0, bob - r * 0.62)
	var plum := Color(0.34, 0.18, 0.46, alpha)
	var plum_dark := Color(0.20, 0.10, 0.30, alpha)
	var ivory := Color(1.0, 0.94, 0.82, alpha)
	var bone_shadow := Color(0.72, 0.64, 0.52, alpha)
	var skin := Color(0.90, 0.74, 0.62, alpha)
	if flash > 0.0:
		plum = Color(1.25, 1.25, 1.25, alpha); plum_dark = plum; ivory = plum
	# shadow + pale aura ring (boss readability)
	draw_colored_polygon(_diamond(pos + Vector2(0, r * 0.95), r * 2.3, r * 0.66), Color(0, 0, 0, 0.45 * alpha))
	draw_arc(pos + Vector2(0, r * 0.55), r * 1.18, 0, TAU, 40, Color(0.85, 0.72, 1.1, 0.35 * alpha), 3)
	_glow(body, r * 2.0, Color(0.62, 0.45, 0.95, 0.20 * alpha))
	# phase 2 back bone spikes (behind body)
	if phase2:
		for i in range(5):
			var u := float(i) / 4.0
			var base: Vector2 = body - facing * r * 0.35 + side * lerpf(-r * 0.75, r * 0.75, u) + Vector2(0, -r * 0.25 + absf(u - 0.5) * r * 0.7)
			var tip2: Vector2 = base - facing * r * 0.55 + Vector2(0, -r * (1.15 - absf(u - 0.5) * 0.9))
			draw_colored_polygon(PackedVector2Array([base + side * 10, base - side * 10, tip2]), bone_shadow)
			draw_colored_polygon(PackedVector2Array([base + side * 10, base, tip2]), ivory)
	# flowing coat tails (dancer silhouette)
	var sway := sin(time_global * 5.5 + walk) * 9.0
	for sgn in [1.0, -1.0]:
		draw_colored_polygon(PackedVector2Array([
			body + side * r * 0.62 * sgn + Vector2(0, r * 0.2),
			body + side * r * 0.15 * sgn + Vector2(0, r * 0.55),
			body - facing * r * 1.15 + side * r * 0.95 * sgn + Vector2(sway * sgn, r * 1.25)]),
			plum_dark if sgn > 0.0 else plum)
	# dancer legs: one planted, one extended (en pointe read)
	var leg_swing := sin(walk) * r * 0.42
	var hip_l: Vector2 = body + side * r * 0.30 + Vector2(0, r * 0.72)
	var foot_l: Vector2 = hip_l + facing * leg_swing + Vector2(0, r * 0.62)
	var hip_r: Vector2 = body - side * r * 0.30 + Vector2(0, r * 0.72)
	var foot_r: Vector2 = hip_r - facing * r * 0.55 + Vector2(0, r * 0.30)
	draw_line(hip_l, foot_l, skin.darkened(0.15), 9)
	draw_line(hip_r, foot_r, skin.darkened(0.25), 9)
	draw_circle(foot_l, 6, plum_dark)
	draw_circle(foot_r, 6, plum_dark)
	# torso: fitted plum bodice, ivory sash diagonal
	var tw := r * 0.78
	var torso := PackedVector2Array([body + Vector2(-tw, -r * 0.58), body + Vector2(tw, -r * 0.58),
		body + Vector2(tw * 0.62, r * 0.82), body + Vector2(-tw * 0.62, r * 0.82)])
	draw_colored_polygon(torso, plum)
	draw_colored_polygon(PackedVector2Array([body + Vector2(0, -r * 0.58), body + Vector2(tw, -r * 0.58),
		body + Vector2(tw * 0.62, r * 0.82), body + Vector2(0, r * 0.82)]), plum_dark)
	draw_line(body + Vector2(-tw * 0.8, -r * 0.42), body + Vector2(tw * 0.62, r * 0.55), ivory, 9)
	draw_circle(body + facing * r * 0.18 + Vector2(0, -r * 0.18), r * 0.17, Color(0.85, 0.55, 1.2, alpha))
	draw_circle(body + Vector2(-tw, -r * 0.52), r * 0.30, plum_dark)
	draw_circle(body + Vector2(tw, -r * 0.52), r * 0.30, plum_dark)
	# head: pale, ivory bob (asymmetric), single bone horn — no markings
	var head := body + Vector2(facing.x * 3, -r * 1.14 + bob * 0.4)
	draw_circle(head, r * 0.47, skin)
	# hair mass behind + bob sides
	draw_arc(head + Vector2(0, -4), r * 0.56, PI * 0.75, PI * 2.25, 24, Color(0.78, 0.80, 0.92, alpha), 17)
	draw_line(head + Vector2(-r * 0.52, -r * 0.25), head + Vector2(-r * 0.58, r * 0.52), Color(0.92, 0.90, 0.96, alpha), 13)
	draw_line(head + Vector2(r * 0.52, -r * 0.25), head + Vector2(r * 0.46, r * 0.30), Color(0.85, 0.83, 0.92, alpha), 11)
	if phase2:
		# hair spikes up in enrage
		for i in range(6):
			var a := lerpf(PI * 1.05, PI * 1.95, float(i) / 5.0)
			var hb: Vector2 = head + Vector2(cos(a), sin(a)) * r * 0.48
			draw_colored_polygon(PackedVector2Array([hb + Vector2(-8, 0), hb + Vector2(8, 0),
				hb + Vector2(cos(a) * r * 0.75, sin(a) * r * 0.95 - r * 0.35)]), Color(0.94, 0.92, 0.98, alpha))
	# single curved bone horn (original asymmetry)
	var horn_base: Vector2 = head + Vector2(r * 0.34, -r * 0.42)
	draw_colored_polygon(PackedVector2Array([horn_base + Vector2(-9, 4), horn_base + Vector2(10, 2),
		horn_base + Vector2(r * 0.42, -r * 0.95)]), bone_shadow)
	draw_colored_polygon(PackedVector2Array([horn_base + Vector2(-9, 4), horn_base + Vector2(1, 2),
		horn_base + Vector2(r * 0.42, -r * 0.95)]), ivory)
	# eyes + mouth: calm -> enraged scream
	var eye_col := Color(0.55, 0.30, 0.85, alpha) if not phase2 else Color(1.25, 0.35, 0.75, alpha)
	draw_circle(head + facing * r * 0.30 + side * r * 0.21, 4.2, eye_col)
	draw_circle(head + facing * r * 0.30 - side * r * 0.21, 4.2, eye_col)
	var mouth: Vector2 = head + facing * r * 0.34 + Vector2(0, r * 0.24)
	if phase2 or "scream" in pose:
		draw_circle(mouth, r * 0.17, Color(0.35, 0.06, 0.12, alpha))
		draw_arc(mouth, r * 0.17, 0, TAU, 18, ivory, 3)
	else:
		draw_line(mouth + side * -7, mouth + side * 7, Color(0.45, 0.25, 0.30, alpha), 3)
	# arms + segmented bone lance (long, barbed, held diagonal; raised on windup)
	var hand: Vector2 = body + side * r * 0.92 + facing * r * 0.35 + Vector2(0, r * 0.28)
	var lance_dir := facing.rotated(0.30)
	if windup:
		hand = body + Vector2(side.x * r * 0.4, -r * 1.55)
		lance_dir = Vector2(facing.x * 0.35, -1).normalized()
		_glow(body, r * 1.9, Color(0.9, 0.75, 1.15, 0.22 * alpha))
		draw_string(font, head + Vector2(-6, -r * 1.55), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0.95, 0.85, 1.25, alpha))
	if "thorn_lance" in pose:
		lance_dir = facing
		hand = body + facing * r * 0.55 + Vector2(0, -r * 0.1)
	draw_line(body + Vector2(tw * 0.85, -r * 0.45), hand, skin.darkened(0.1), 9)
	draw_line(body + Vector2(-tw * 0.85, -r * 0.45), body - side * r * 1.25 + facing * r * 0.15, skin.darkened(0.2), 9)
	var lance_len := r * 3.1
	var tip: Vector2 = hand + lance_dir * lance_len
	var perp := lance_dir.orthogonal()
	# shaft segments + barbs
	for i in range(7):
		var u := float(i) / 6.0
		var seg: Vector2 = hand.lerp(tip, u)
		var wdt := lerpf(8.0, 3.0, u)
		draw_line(seg - perp * wdt, seg + perp * wdt, bone_shadow, 5)
		if i > 0 and i < 6:
			draw_colored_polygon(PackedVector2Array([seg, seg + perp * (17.0 - u * 7.0) - lance_dir * 12, seg - lance_dir * 4]), ivory)
			draw_colored_polygon(PackedVector2Array([seg, seg - perp * (17.0 - u * 7.0) - lance_dir * 12, seg - lance_dir * 4]), bone_shadow)
	draw_line(hand - lance_dir * r * 0.55, tip, ivory, 7)
	draw_line(hand - lance_dir * r * 0.55, tip, Color(1.15, 1.08, 0.95, alpha), 3)
	draw_colored_polygon(PackedVector2Array([tip - perp * 9, tip + perp * 9, tip + lance_dir * r * 0.85]), ivory)
	_glow(tip, 34, Color(0.85, 0.7, 1.15, 0.35 * alpha))


func text(t: String, pos: Vector2, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, t, align, -1, size, color)

func center_text(t: String, y: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, W, size, color)

func draw_perf_overlay() -> void:
	# Always-on in test builds: FPS + worst frame + quality A/B state.
	var r := Rect2(1006, 632, 256, 76)
	draw_rect(r, Color(0.02, 0.03, 0.05, 0.90))
	draw_rect(r, Color(0.45, 0.95, 0.75, 0.9), false, 2)
	var fps_col := Color(0.55, 1, 0.65) if perf_fps >= 50.0 else (Color(1, 0.85, 0.4) if perf_fps >= 30.0 else Color(1, 0.45, 0.4))
	text("%d FPS  worst %d ms" % [int(round(perf_fps)), int(round(perf_worst_ms))], r.position + Vector2(12, 28), 21, fps_col)
	text("F6:G %s  F7:L %s  F8:P %s" % ["ON" if glow_on else "OFF", "ON" if lights_on else "OFF", ["OFF", "LOW", "HIGH"][particle_level]], r.position + Vector2(12, 56), 16, Color(0.85, 0.92, 1))

func draw_hud() -> void:
	if state == "title":
		return
	draw_rect(Rect2(18, 14, 520, 64), Color(0.03, 0.04, 0.08, 0.90))
	draw_rect(Rect2(18, 14, 520, 64), Color(0.35, 0.42, 0.60, 0.8), false, 2)
	draw_rect(Rect2(940, 14, 322, 104), Color(0.03, 0.04, 0.08, 0.90))
	draw_rect(Rect2(940, 14, 322, 104), Color(0.45, 0.55, 0.75, 0.95), false, 2)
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
	text("%sFloor %d | Room %d/%d" % ["TEST | " if test_mode else "", floor_num, room_num, TUNE.rooms_per_floor], Vector2(962, 42), 24, Color(1, 0.85, 0.35) if test_mode else Color.WHITE)
	text("Coins %d%s" % [coins, "  KEY" if has_key else ""], Vector2(962, 72), 21, Color(1, 0.85, 0.35))
	# room pips minimap
	for i in range(TUNE.rooms_per_floor):
		var c := Color(0.4, 0.95, 0.6) if i + 1 < room_num else (Color(1, 0.85, 0.3) if i + 1 == room_num else Color(0.3, 0.33, 0.4))
		draw_rect(Rect2(962 + i * 44, 86, 36, 22), c)
	# cooldown pips
	var cds := [["E parry", player.parry_cd], ["SPACE dash", player.dash_cd], ["Q vacuum", player.q_cd], ["RMB cleave", player.cleave_cd]]
	for i in range(cds.size()):
		var ready: bool = cds[i][1] <= 0.0
		text(cds[i][0], Vector2(28 + i * 150, 694), 18, Color(0.6, 1, 0.7) if ready else Color(0.45, 0.48, 0.55))
	if not blessings_owned.is_empty():
		text("Blessings: " + ", ".join(blessings_owned), Vector2(640, 694), 18, Color(0.75, 0.85, 1))
	if message_t > 0.0:
		# Callout low on screen with a dark pill: never covers the boss.
		var mw := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 44.0
		draw_rect(Rect2(500 - mw / 2, 614, mw, 44), Color(0.03, 0.03, 0.06, 0.88))
		draw_rect(Rect2(500 - mw / 2, 614, mw, 44), Color(1, 0.85, 0.4, 0.9), false, 2)
		draw_string(font, Vector2(500 - mw / 2, 645), message, HORIZONTAL_ALIGNMENT_CENTER, mw, 28, Color(1, 0.94, 0.65))

func panel() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0.03, 0.04, 0.07, 0.82))

func draw_title() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0.02, 0.03, 0.06, 0.62))
	center_text("ARENA BRAWLER", 156, 84, Color(0.05, 0.25, 0.30, 0.9))
	center_text("ARENA BRAWLER", 150, 84, Color(0.45, 1.15, 1.05))
	# big version pill — Jose must see which build this is at a glance
	var pill := Rect2(W / 2 - 240, 178, 480, 52)
	draw_rect(pill, Color(0.35, 0.22, 0.03, 0.92))
	draw_rect(pill, Color(1, 0.82, 0.25), false, 4)
	draw_string(font, Vector2(pill.position.x, pill.position.y + 38), VERSION + " | Godot 4", HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 34, Color(1, 0.9, 0.45))
	draw_fighter(Vector2(W / 2, 330), 34, Color(0.15, 0.75, 0.7), Vector2.RIGHT, Time.get_ticks_msec() / 160.0, 0, 1, "hero", false)
	center_text("WASD move | Mouse aim | Click combo", 440, 26, Color.WHITE)
	center_text("E parry | SPACE dash | Q vacuum | RMB cleave | R Tempest", 472, 26, Color(0.8, 0.87, 1))
	center_text("SHIFT (hold or tap) + Click/E/Q/R = EX super (full Tempest only!)", 504, 24, Color(1, 0.85, 0.35))
	if title_note != "":
		center_text(title_note, 536, 22, Color(0.55, 1, 0.65))
	var labels := [["START RUN", "ENTER", Color(0.18, 0.55, 0.30)], ["BOSS TEST: VESPER", "B | floor 10 | no score", Color(0.45, 0.22, 0.62)], ["BOSS TEST: BRUTE", "G | floor 5 | no score", Color(0.62, 0.34, 0.10)]]
	var mouse := get_global_mouse_position()
	for i in range(3):
		var r := title_button_rect(i)
		var hot: bool = r.has_point(mouse)
		draw_rect(r, labels[i][2].lightened(0.35) if hot else labels[i][2])
		draw_rect(r, Color(1, 0.9, 0.45) if hot else Color(1, 1, 1, 0.55), false, 4 if hot else 2)
		draw_string(font, Vector2(r.position.x, r.position.y + 34), labels[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 25, Color.WHITE)
		draw_string(font, Vector2(r.position.x, r.position.y + 60), labels[i][1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(1, 0.92, 0.7))
	center_text("Boss test: full HP + full Tempest + FIRE blessing", 662, 20, Color(0.75, 0.82, 0.95))
	center_text("Click game to focus keys | Laggy? F6 glow F7 lights F8 particles", 692, 18, Color(0.55, 0.95, 0.8))

func draw_pause() -> void:
	panel()
	center_text("PAUSED", 170, 56, Color.WHITE)
	center_text("Done: combat, dungeon, blessings, shop, 2 bosses", 260, 24, Color(0.7, 1, 0.75))
	center_text("In progress: Godot art + sound polish", 300, 24, Color(1, 0.9, 0.6))
	center_text("Not done: hub, online leaderboard, controller", 340, 24, Color(1, 0.65, 0.6))
	center_text("Sound: %s | Volume %d%%  (M mute, +/- volume)" % ["OFF" if muted else "ON", int(volume * 100)], 420, 24, Color.WHITE)
	center_text("F = copy feedback | ESC/P = resume | Click game to focus keys", 460, 23, Color(0.8, 0.87, 1))
	center_text("Quality A/B: F6 glow %s | F7 lights %s | F8 particles %s" % ["ON" if glow_on else "OFF", "ON" if lights_on else "OFF", ["OFF", "LOW", "HIGH"][particle_level]], 500, 22, Color(0.55, 0.95, 0.8))

func draw_blessing() -> void:
	panel()
	center_text("CHOOSE A BLESSING", 170, 48, Color(1, 0.88, 0.45))
	for i in range(blessing_choices.size()):
		var b: Dictionary = blessing_choices[i]
		var r := blessing_card_rect(i)
		draw_rect(r, Color(0.1, 0.12, 0.18))
		draw_rect(r, b.color, false, 5)
		_glow(r.get_center() + Vector2(0, -42), 58, Color(b.color.r, b.color.g, b.color.b, 0.35))
		draw_circle(r.get_center() + Vector2(0, -42), 36, b.color)
		_draw_blessing_icon(b.id, r.get_center() + Vector2(0, -42))
		draw_string(font, Vector2(r.position.x, r.position.y + 140), "%d  %s" % [i + 1, b.name], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 32, Color.WHITE)
		draw_string(font, Vector2(r.position.x, r.position.y + 182), b.desc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 21, Color(0.85, 0.9, 1))

func draw_shop() -> void:
	panel()
	center_text("REST STOP - SHOP", 150, 50, Color(0.55, 1, 0.7))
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

func draw_overlay(ci: CanvasItem) -> void:
	# Top layer (z 50): death recap + boss HP bar always over lava/particles.
	if state == "dead":
		draw_dead_on(ci)
	elif state in ["play", "pause"]:
		draw_boss_bar(ci)

func _ci_center(ci: CanvasItem, t: String, y: float, size: int, color: Color) -> void:
	ci.draw_string(font, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, W, size, color)

func draw_boss_bar(ci: CanvasItem) -> void:
	for e in enemies:
		if e.kind in ["brute", "thorn"] and not e.dead:
			var bname := "VESPER THORN" + (" - ENRAGED" if e.kind == "thorn" and e.phase == 2 else "") if e.kind == "thorn" else "BRUTE KING"
			var bcol := Color(0.62, 0.36, 0.95) if e.kind == "thorn" else Color(1.15, 0.42, 0.16)
			var flash: float = clampf(e.get("hp_flash_t", 0.0) / 0.35, 0.0, 1.0)
			ci.draw_rect(Rect2(386, 82, 508, 34), Color(0.02, 0.02, 0.05, 0.88))
			ci.draw_rect(Rect2(390, 86, 500, 26), Color(0, 0, 0, 0.75))
			# ghost chunk: pale segment = HP just lost, drains after the hit
			var ghost_w := 494.0 * clampf(e.get("ghost_hp", e.hp) / e.max_hp, 0, 1)
			var hp_w := 494.0 * clampf(e.hp / e.max_hp, 0, 1)
			if ghost_w > hp_w:
				ci.draw_rect(Rect2(393 + hp_w, 89, ghost_w - hp_w, 20), Color(1.3, 1.05, 0.45, 0.95))
			ci.draw_rect(Rect2(393, 89, hp_w, 20), bcol.lightened(flash * 0.55))
			if e.kind == "thorn":
				var px := 393.0 + 494.0 * TUNE.thorn_phase2_at
				ci.draw_line(Vector2(px, 84), Vector2(px, 114), Color.WHITE, 3)
			ci.draw_rect(Rect2(390, 86, 500, 26), Color(1.3, 1.1, 0.5) if flash > 0.0 else boss_color, false, 3.5 if flash > 0.0 else 2.5)
			ci.draw_string(font, Vector2(390, 80), bname, HORIZONTAL_ALIGNMENT_CENTER, 500, 20, boss_color)
			ci.draw_string(font, Vector2(391, 107), "%d / %d" % [maxi(0, int(ceil(e.hp))), int(e.max_hp)], HORIZONTAL_ALIGNMENT_CENTER, 500, 17, Color(0, 0, 0, 0.9))
			ci.draw_string(font, Vector2(390, 106), "%d / %d" % [maxi(0, int(ceil(e.hp))), int(e.max_hp)], HORIZONTAL_ALIGNMENT_CENTER, 500, 17, Color.WHITE)

func draw_dead_on(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0.02, 0.02, 0.05, 0.80))
	# opaque card: lava/FX can glow at the edges, never over the words
	ci.draw_rect(Rect2(290, 120, 700, 590), Color(0.03, 0.03, 0.07, 0.96))
	ci.draw_rect(Rect2(290, 120, 700, 590), Color(0.98, 0.4, 0.35, 0.85), false, 3)
	_ci_center(ci, "YOU DIED", 200, 72, Color(0.98, 0.4, 0.35))
	_ci_center(ci, "Killed by: %s" % killer, 268, 28, Color.WHITE)
	_ci_center(ci, "Floor %d | Kills %d | Time %ds" % [floor_num, kills, int(run_time)], 312, 26, Color(0.85, 0.9, 1))
	var tip := "Tip: parry magic, dash through danger."
	if killer == "lava":
		tip = "Tip: dash across lava - no burn mid-dash."
	elif killer == "brute":
		tip = "Tip: bait the Brute swing, then punish."
	elif killer == "Vesper Thorn":
		tip = "Tip: move off the cracks. Parry her bone shards back!"
	_ci_center(ci, tip, 354, 24, Color(1, 0.9, 0.6))
	_ci_center(ci, "BEST RUNS", 430, 26, Color(1, 0.85, 0.35))
	for i in range(mini(scores.size(), 5)):
		_ci_center(ci, "%d. Floor %d | %d kills | %ds" % [i + 1, scores[i].floor, scores[i].kills, scores[i].time], 468 + i * 32, 22, Color.WHITE)
	if not death_input_ready():
		_ci_center(ci, "...", 668, 26, Color(0.6, 0.65, 0.75))
	else:
		_ci_center(ci, "BOSS TEST - no score saved | Click / ENTER back to title" if test_mode else "Click / ENTER retry | F copy feedback", 668, 26, Color(0.55, 1, 0.65))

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
	check.call("fx layer with real lights", fx != null and fx.hero_light != null and fx.torch_lights.size() == 2)
	check.call("boss test version", VERSION == "ALPHA v0.8.1-godot")
	# --- Q vacuum vs dash ghosts vs E shield vs RMB cleave: three+ silhouettes ---
	floor_num = 1
	room_num = 1
	gen_room()
	enemies.clear()
	player.pos = Vector2(560, 400)
	player.vel = Vector2.ZERO
	player.q_cd = 0.0
	player.dash_cd = 0.0
	player.cleave_cd = 0.0
	player.cleave_t = 0.0
	player.q_t = 0.0
	aim_override = Vector2.RIGHT
	spawn_enemy("warrior", player.pos + Vector2(240, -60))
	spawn_enemy("warrior", player.pos + Vector2(210, 110))
	spawn_enemy("mage", player.pos + Vector2(-230, 40))
	var q_pos0: Vector2 = player.pos
	var q_dist0: float = enemies[0].pos.distance_to(player.pos)
	try_q()
	for i in range(30):
		update_player(0.016)
		update_enemies(0.016)
		update_fx(0.016)
	check.call("Q gathers enemies closer + stagger", enemies[0].pos.distance_to(player.pos) < q_dist0 - 60.0 and enemies[0].stagger_t > 0.0)
	check.call("Q does not move player (rooted vacuum)", player.pos.distance_to(q_pos0) < 2.0)
	player.q_t = 0.0
	enemies[0].pos = player.pos + Vector2(320, 0)
	enemies[0].vel = Vector2.ZERO
	enemies[0].spiral_t = 0.0
	enemies[0].stagger_t = 0.0
	var dash_enemy_pos: Vector2 = enemies[0].pos
	ghosts.clear()
	try_dash()
	check.call("dash spawns afterimage ghosts + i-frames", ghosts.size() > 0 and player.dash_t > 0.0)
	check.call("dash does not pull enemies", enemies[0].pos == dash_enemy_pos)
	player.dash_t = 0.0
	# E shield arc reflects blue + flash
	player.parry_t = 0.28
	player.aim = Vector2.RIGHT
	projectiles = [{"pos": player.pos + Vector2(18, 0), "vel": Vector2(-340, 0), "magic": true, "friendly": false, "damage": 10.0, "t": 2.0, "kind": "mage"}]
	update_projectiles(0.016)
	check.call("E shield reflects blue + clang flash", projectiles.size() == 1 and projectiles[0].friendly and parry_flash_t > 0.0)
	# RMB cleave
	enemies[0].pos = player.pos + Vector2(84, 0)
	enemies[0].vel = Vector2.ZERO
	enemies[0].dead = false
	var cleave_hp: float = enemies[0].hp
	try_cleave()
	check.call("cleave wind-up pose before strike", player.cleave_t > 0.0 and enemies[0].hp == cleave_hp)
	for i in range(20):
		update_player(0.016)
	check.call("cleave damages + big knockback", enemies[0].hp < cleave_hp and enemies[0].vel.x > 400.0)
	var cleave_cd0: float = player.cleave_cd
	try_cleave()
	check.call("cleave cooldown blocks spam", player.cleave_t <= 0.0 and player.cleave_cd <= cleave_cd0)
	player.ex_cd = 0.0
	player.tempest = 99.0
	check.call("EX cleave blocked below full meter", not try_ex("click") and player.tempest == 99.0)
	# --- Vesper Thorn boss: rotation, spike telegraph, parryable shards, phase 2 ---
	check.call("boss rotation brute5 thorn10 brute15", boss_kind_for_floor(5) == "brute" and boss_kind_for_floor(10) == "thorn" and boss_kind_for_floor(15) == "brute" and boss_kind_for_floor(20) == "thorn")
	floor_num = 10
	room_num = 3
	gen_room()
	var thorn: Dictionary = {}
	for en in enemies:
		if en.kind == "thorn":
			thorn = en
	check.call("thorn boss on floor 10 + banner name", not thorn.is_empty() and boss_name == "VESPER THORN")
	enemies = [thorn]
	player.pos = Vector2(520, 400)
	player.hp = 100.0
	player.dash_t = 0.0
	player.parry_t = 0.0
	thorn.pos = Vector2(860, 400)
	bone_spikes.clear()
	start_bone_spikes(thorn, false)
	var php2: float = player.hp
	update_boss_hazards(0.1)
	check.call("spike telegraph precedes damage", bone_spikes.size() >= 6 and player.hp == php2 and not bone_spikes[0].active)
	# stand on a spike through eruption
	player.pos = bone_spikes[bone_spikes.size() - 1].pos
	for i in range(30):
		update_boss_hazards(0.05)
	check.call("spike eruption damages after telegraph", player.hp < php2)
	# bone shards are parryable (magic) and reflect
	player.pos = Vector2(520, 400)
	player.parry_t = 0.28
	player.aim = Vector2.RIGHT
	projectiles.clear()
	fire_bone_shard(thorn, Vector2.LEFT)
	projectiles[0].pos = player.pos + Vector2(16, 0)
	update_projectiles(0.016)
	check.call("bone shard parryable + reflects", projectiles.size() == 1 and projectiles[0].friendly and projectiles[0].shard)
	# phase 2 triggers once at low HP + scream ring
	scream_rings.clear()
	thorn.hp = thorn.max_hp * 0.5
	damage_enemy(thorn, thorn.max_hp * 0.1, Vector2.ZERO)
	check.call("phase 2 triggers + scream ring", thorn.phase == 2 and scream_rings.size() == 1)
	var rings0 := scream_rings.size()
	damage_enemy(thorn, 5.0, Vector2.ZERO)
	check.call("phase 2 does not retrigger", scream_rings.size() == rings0)
	# --- BOSS TEST title jump: floor 10 thorn, no score, normal start clean ---
	var scores0 := scores.size()
	start_boss_test("thorn")
	var test_thorn := false
	for en in enemies:
		if en.kind == "thorn":
			test_thorn = true
	check.call("boss test jumps to floor 10 Vesper Thorn", test_mode and floor_num == 10 and room_num == 3 and test_thorn and state == "play")
	check.call("boss test loadout full HP + full Tempest", player.hp == player.max_hp and player.tempest == TUNE.tempest_max and coins == 60)
	player.hp = 1.0
	player.dash_t = 0.0
	damage_player(50.0, "Vesper Thorn")
	check.call("boss test death saves no score", state == "dead" and scores.size() == scores0)
	back_to_title("test")
	check.call("boss test returns to title clean", state == "title" and not test_mode)
	start_boss_test("brute")
	var test_brute := false
	for en in enemies:
		if en.kind == "brute":
			test_brute = true
	check.call("boss test brute jumps to floor 5", test_mode and floor_num == 5 and test_brute)
	start_run()
	check.call("normal start still floor 1, no test mode", floor_num == 1 and room_num == 1 and not test_mode and state == "play")
	# --- v0.8 flow/fairness: buffer, dash-cancel, invuln, adds, death delay, pause, particles ---
	start_run()
	enemies.clear()
	player.pos = Vector2(560, 400)
	player.vel = Vector2.ZERO
	player.hp = 100.0
	player.hurt_invuln_t = 0.0
	player.dash_t = 0.0
	aim_override = Vector2.RIGHT
	spawn_enemy("warrior", player.pos + Vector2(70, 0))
	# click during attack cooldown is buffered, fires when cooldown ends
	player.attack_cd = 0.10
	player.q_t = 0.0
	player.cleave_t = 0.0
	var buf_hp: float = enemies[0].hp
	check.call("click during cooldown buffered not eaten", not try_attack() and buffer_action == "attack" and enemies[0].hp == buf_hp)
	for i in range(12):
		update_player(0.016)
	check.call("buffered attack fires after cooldown", enemies[0].hp < buf_hp and buffer_action == "")
	# buffer expires after ~120ms
	player.attack_cd = 5.0
	try_attack()
	for i in range(12):
		update_player(0.016)
	check.call("buffer expires ~120ms", buffer_action == "")
	player.attack_cd = 0.0
	# click during dash buffered, fires after dash
	player.dash_cd = 0.0
	player.q_t = 0.0
	try_dash()
	var dash_hp: float = enemies[0].hp
	enemies[0].pos = player.pos + Vector2(70, 0)
	try_attack()
	for i in range(16):
		enemies[0].pos = player.pos + Vector2(70, 0)
		update_player(0.016)
	check.call("buffered attack fires out of dash", enemies[0].hp < dash_hp)
	# dash-cancel recovery + cleave wind-up
	player.dash_t = 0.0
	player.dash_cd = 0.0
	player.attack_cd = 0.30
	player.cleave_t = 0.20
	player.cleave_cd = 1.6
	check.call("dash cancels recovery + cleave wind-up", try_dash() and player.attack_cd == 0.0 and player.cleave_t == 0.0 and player.dash_t > 0.0)
	player.dash_t = 0.0
	# post-hit invulnerability blocks chain damage
	player.hp = 100.0
	player.hurt_invuln_t = 0.0
	damage_player(20.0, "warrior")
	var inv_hp: float = player.hp
	damage_player(20.0, "warrior")
	damage_player(20.0, "mage")
	check.call("post-hit i-frames block chain damage", inv_hp == 80.0 and player.hp == 80.0 and player.hurt_invuln_t > 0.0)
	for i in range(60):
		update_player(0.016)
	damage_player(10.0, "warrior")
	check.call("damage lands again after invuln ends", player.hp == 70.0)
	# boss test phase 1: Vesper alone, no adds
	start_boss_test("thorn")
	check.call("boss test phase 1 no adds", enemies.size() == 1 and enemies[0].kind == "thorn")
	# phase 2 adds spawn once, delayed
	var thorn2: Dictionary = enemies[0]
	thorn2.hp = thorn2.max_hp * 0.5
	player.hurt_invuln_t = 0.0
	damage_enemy(thorn2, thorn2.max_hp * 0.1, Vector2.ZERO)
	check.call("phase 2 adds spawn once", thorn2.phase == 2 and enemies.size() == 3)
	# death click delay
	player.hp = 1.0
	player.dash_t = 0.0
	player.hurt_invuln_t = 0.0
	damage_player(50.0, "Vesper Thorn")
	check.call("death starts click delay", state == "dead" and dead_t < TUNE.death_click_delay)
	# Esc/P pause toggle function
	start_run()
	toggle_pause()
	var paused_ok: bool = state == "pause"
	toggle_pause()
	check.call("Esc pause toggles", paused_ok and state == "play")
	# particle cap respected + no GPU node per hit
	particles.clear()
	particle_level = 2
	var fx_children0: int = fx.get_child_count()
	for i in range(40):
		spawn_particles(player.pos, Color.WHITE, 7, 220.0)
	check.call("particle cap respected", particles.size() <= TUNE.particle_cap)
	check.call("small hits spawn no GPU burst nodes", fx.get_child_count() <= fx_children0 + 1)
	# floor 1 fairness: 3 enemies room 1, reduced damage
	floor_num = 1
	room_num = 1
	gen_room()
	check.call("floor 1 room 1 learnable count + damage", enemies.size() == 3 and enemies[0].damage < 12.0)
# --- v0.8.1: boss HP chunk, death input guard, Shift tap EX, overlay z ---
	start_boss_test("thorn")
	var boss_e: Dictionary = enemies[0]
	boss_e.pos = player.pos + Vector2(70, 0)
	boss_e.vel = Vector2.ZERO
	aim_override = Vector2.RIGHT
	player.aim = Vector2.RIGHT
	player.combo = 0
	var boss_hp0: float = boss_e.hp
	for i in range(4):
		player.attack_cd = 0.0
		player.dash_t = 0.0
		player.q_t = 0.0
		player.cleave_t = 0.0
		boss_e.pos = player.pos + Vector2(70, 0)
		boss_e.vel = Vector2.ZERO
		try_attack()
	check.call("boss HP drops visibly after combo", boss_e.hp <= boss_hp0 - 50.0 and boss_e.ghost_hp > boss_e.hp and boss_e.hp_flash_t > 0.0)
	check.call("overlay layer above world FX", overlay != null and overlay.z_index > 30)
	# Shift tap window counts as EX modifier, full-Tempest rule unchanged
	player.tempest = 99.0
	player.ex_cd = 0.0
	shift_tap_t = TUNE.shift_tap_window
	check.call("shift tap window active", shift_held())
	check.call("shift tap EX still blocked at 99%", not try_ex("click") and player.tempest == 99.0 and shift_tap_t == 0.0)
	player.tempest = 100.0
	shift_tap_t = TUNE.shift_tap_window
	boss_e.pos = player.pos + Vector2(70, 0)
	check.call("shift tap EX fires at full Tempest", shift_held() and try_ex("click") and player.tempest == 0.0)
	# death input: early Enter/click ignored, deliberate input after delay only
	var scores1 := scores.size()
	player.hp = 1.0
	player.dash_t = 0.0
	player.hurt_invuln_t = 0.0
	damage_player(50.0, "Vesper Thorn")
	var enter_ev := InputEventKey.new()
	enter_ev.keycode = KEY_ENTER
	enter_ev.pressed = true
	_unhandled_input(enter_ev)
	death_confirm()
	check.call("test death early Enter ignored, no score", state == "dead" and scores.size() == scores1)
	dead_t = TUNE.death_click_delay + 0.1
	_unhandled_input(enter_ev)
	check.call("test death deliberate Enter to title, no score", state == "title" and scores.size() == scores1)
	start_run()
	player.hp = 1.0
	player.dash_t = 0.0
	player.hurt_invuln_t = 0.0
	damage_player(50.0, "warrior")
	var scores2 := scores.size()
	_unhandled_input(enter_ev)
	check.call("normal death early Enter no chain restart", state == "dead")
	dead_t = TUNE.death_click_delay + 0.1
	_unhandled_input(enter_ev)
	check.call("normal death deliberate Enter retries, no extra score", state == "play" and floor_num == 1 and scores.size() == scores2)
	print("SMOKE RESULT: %d/%d passed" % [counts[0], counts[1]])


func _draw_blessing_icon(id: String, c: Vector2) -> void:
	match id:
		"mountain":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-24, 16), c + Vector2(0, -22), c + Vector2(24, 16)]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -8), c + Vector2(0, -22), c + Vector2(8, -8)]), Color(0.75, 0.88, 1))
		"river":
			for i in range(3):
				draw_arc(c + Vector2(0, -12 + i * 13), 20, 0.15 * PI, 0.85 * PI, 18, Color.WHITE, 5)
		"fire":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-15, 18), c + Vector2(-4, -6), c + Vector2(3, -26), c + Vector2(10, -4), c + Vector2(16, 18)]), Color(1.3, 0.75, 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 18), c + Vector2(0, -8), c + Vector2(8, 18)]), Color(1.4, 1.1, 0.45))
		"tech":
			draw_colored_polygon(PackedVector2Array([c + Vector2(4, -26), c + Vector2(-13, 4), c + Vector2(-1, 4), c + Vector2(-5, 26), c + Vector2(14, -5), c + Vector2(1, -5)]), Color.WHITE)

# ---------- screenshot proof: godot -- --shots=/abs/dir ----------
func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := shot_dir.path_join(name)
	img.save_png(path)
	print("SHOT saved ", path, " ", img.get_size())

func _stage_enemy(kind: String, pos: Vector2, windup: bool = false) -> void:
	spawn_enemy(kind, pos)
	var e: Dictionary = enemies[enemies.size() - 1]
	e.walk = 1.2
	if windup:
		e.state = "windup"
		e.timer = 9.0

func _run_screenshots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	aim_override = Vector2(1, -0.25).normalized()
	state = "title"
	floor_num = 2
	room_num = 2
	gen_room()
	fade_t = 0.0
	enemies.clear()
	crates.clear()
	lava_rects.clear()
	chest = {}
	await get_tree().create_timer(0.7).timeout
	await _snap("title.png")
	# mid-fight: combo slash, mixed enemies, lava, particles
	start_run()
	floor_num = 2
	room_num = 2
	gen_room()
	fade_t = 0.0
	enemies.clear()
	player.pos = Vector2(560, 400)
	player.walk = 2.2
	player.tempest = 82.0
	player.hp = 78.0
	_stage_enemy("warrior", Vector2(680, 360), true)
	_stage_enemy("warrior", Vector2(760, 470))
	_stage_enemy("ranger", Vector2(940, 300))
	_stage_enemy("mage", Vector2(880, 520))
	lava_rects = [Rect2(300, 500, 190, 84), Rect2(950, 180, 160, 76)]
	slashes.append({"pos": player.pos, "dir": aim_override, "t": 0.16, "finisher": true})
	projectiles.append({"pos": Vector2(820, 470), "vel": Vector2(-300, -40), "magic": true, "friendly": false, "damage": 10.0, "t": 2.0, "kind": "mage"})
	spawn_particles(Vector2(680, 340), Color(1, 0.6, 0.2), 26, 320.0)
	message = ""
	message_t = 0.0
	await get_tree().create_timer(0.22).timeout
	await _snap("fight.png")
	# EX firing at full meter
	player.tempest = 100.0
	player.ex_cd = 0.0
	enemies[1].pos = player.pos + aim_override * 95.0
	try_ex("click")
	message = ""
	message_t = 0.0
	await get_tree().create_timer(0.14).timeout
	await _snap("ex.png")
	# boss room + banner + HP bar
	floor_num = 5
	room_num = 3
	gen_room()
	fade_t = 0.0
	player.pos = Vector2(430, 410)
	player.tempest = 64.0
	player.hp = 88.0
	for e in enemies:
		if e.kind == "brute":
			e.pos = Vector2(830, 380)
			e.hp = e.max_hp * 0.72
			e.state = "windup"
			e.timer = 9.0
	lava_rects = [Rect2(180, 520, 170, 76)]
	crates = crates.slice(0, 2)
	boss_banner_t = 2.0
	message = ""
	message_t = 0.0
	await get_tree().create_timer(0.3).timeout
	await _snap("boss-or-shop.png")
	# shop cards extra
	state = "shop"
	coins = 86
	await get_tree().create_timer(0.3).timeout
	await _snap("shop.png")
	# Q vacuum mid-spiral
	boss_banner_t = 0.0
	player.ex_cd = 0.0
	particles.clear()
	slow_trails.clear()
	for lp in fx.lava_polys:
		lp.queue_free()
	fx.lava_polys.clear()
	state = "play"
	floor_num = 2
	room_num = 2
	gen_room()
	fade_t = 0.0
	enemies.clear()
	crates.clear()
	player.pos = Vector2(560, 400)
	player.hp = 92.0
	player.tempest = 46.0
	player.q_cd = 0.0
	player.dash_t = 0.0
	player.cleave_t = 0.0
	_stage_enemy("warrior", Vector2(820, 300))
	_stage_enemy("warrior", Vector2(790, 510))
	_stage_enemy("ranger", Vector2(330, 280))
	_stage_enemy("mage", Vector2(350, 530))
	lava_rects = [Rect2(950, 500, 170, 80)]
	message = ""
	message_t = 0.0
	try_q()
	await get_tree().create_timer(0.13).timeout
	await _snap("q-vortex.png")
	# dash ghost trail
	player.q_t = 0.0
	wind_streaks.clear()
	enemies.clear()
	player.pos = Vector2(430, 400)
	player.dash_cd = 0.0
	_stage_enemy("warrior", Vector2(900, 330))
	_stage_enemy("mage", Vector2(960, 500))
	message = ""
	message_t = 0.0
	particles.clear()
	slow_trails.clear()
	try_dash()
	await get_tree().create_timer(0.10).timeout
	await _snap("dash-ghost.png")
	# E shield arc + reflected blue projectile
	player.dash_t = 0.0
	ghosts.clear()
	enemies.clear()
	player.pos = Vector2(520, 400)
	player.hp = 84.0
	_stage_enemy("mage", Vector2(940, 380))
	player.aim = Vector2.RIGHT
	player.parry_t = 0.28
	parry_flash_t = 0.22
	parry_flash_dir = Vector2.RIGHT
	projectiles = [{"pos": player.pos + Vector2(150, -18), "vel": Vector2(620, 0), "magic": true, "friendly": true, "damage": 13.0, "t": 2.0, "kind": "mage"}]
	for i in range(6):
		heal_sparkles.append({"pos": player.pos + Vector2(-20 + i * 9, 6 - (i % 3) * 14), "t": 0.7, "vel": Vector2(0, -60)})
	message = ""
	message_t = 0.0
	await get_tree().create_timer(0.06).timeout
	await _snap("e-parry.png")
	# RMB cleave mid wide arc
	projectiles.clear()
	parry_flash_t = 0.0
	player.parry_t = 0.0
	enemies.clear()
	player.pos = Vector2(520, 400)
	player.cleave_cd = 0.0
	player.cleave_t = 0.0
	_stage_enemy("warrior", Vector2(640, 330))
	_stage_enemy("warrior", Vector2(660, 470))
	_stage_enemy("ranger", Vector2(900, 300))
	message = ""
	message_t = 0.0
	try_cleave()
	await get_tree().create_timer(0.27).timeout
	await _snap("rmb-cleave.png")
	# Vesper Thorn intro / spikes / phase 2
	boss_banner_t = 0.0
	projectiles.clear()
	particles.clear()
	state = "play"
	floor_num = 10
	room_num = 3
	gen_room()
	fade_t = 0.0
	crates = crates.slice(0, 2)
	lava_rects = [Rect2(190, 520, 170, 76)]
	player.pos = Vector2(430, 420)
	player.hp = 92.0
	player.tempest = 58.0
	player.dash_t = 0.0
	player.q_t = 0.0
	player.cleave_t = 0.0
	var thorn_e: Dictionary = {}
	for en in enemies:
		if en.kind == "thorn":
			thorn_e = en
			en.pos = Vector2(850, 370)
			en.state = "chase"
			en.move_cd = 99.0
		elif en.kind == "warrior":
			en.pos = Vector2(700, 520)
		else:
			en.pos = Vector2(980, 500)
	boss_banner_t = 2.0
	message = ""
	message_t = 0.0
	await get_tree().create_timer(0.3).timeout
	await _snap("thorn-intro.png")
	boss_banner_t = 0.0
	thorn_e.state = "thorn_windup"
	thorn_e.attack_kind = "spikes"
	thorn_e.timer = 9.0
	start_bone_spikes(thorn_e, true)
	await get_tree().create_timer(0.42).timeout
	await _snap("thorn-spikes.png")
	# eruption moment (staged active so proof is deterministic)
	for i in range(bone_spikes.size()):
		bone_spikes[i].active = true
		bone_spikes[i].t = 0.30
		bone_spikes[i].hit = true
	await get_tree().create_timer(0.05).timeout
	await _snap("thorn-erupt.png")
	bone_spikes.clear()
	thorn_e.hp = thorn_e.max_hp * 0.38
	thorn_phase2(thorn_e)
	thorn_e.state = "thorn_windup"
	thorn_e.attack_kind = "scream"
	thorn_e.timer = 9.0
	player.pos = Vector2(560, 430)
	player.hp = 88.0
	await get_tree().create_timer(0.20).timeout
	await _snap("thorn-phase2.png")
	# BOSS TEST via the title-button path (same call the button makes)
	boss_banner_t = 0.0
	projectiles.clear()
	particles.clear()
	bone_spikes.clear()
	scream_rings.clear()
	start_boss_test("thorn")
	fade_t = 0.0
	crates = crates.slice(0, 2)
	lava_rects = [Rect2(190, 520, 170, 76)]
	player.pos = Vector2(430, 420)
	for en in enemies:
		if en.kind == "thorn":
			en.pos = Vector2(850, 370)
			en.state = "thorn_windup"
			en.attack_kind = "spikes"
			en.timer = 9.0
			start_bone_spikes(en, true)
		elif en.kind == "warrior":
			en.pos = Vector2(700, 520)
		else:
			en.pos = Vector2(980, 500)
	await get_tree().create_timer(0.42).timeout
	await _snap("boss-test.png")
# boss HP bar chunked after combo hits
	boss_banner_t = 0.0
	projectiles.clear()
	particles.clear()
	bone_spikes.clear()
	scream_rings.clear()
	start_boss_test("thorn")
	fade_t = 0.0
	crates = crates.slice(0, 2)
	lava_rects = [Rect2(190, 520, 170, 76)]
	player.pos = Vector2(700, 400)
	player.aim = Vector2.RIGHT
	for en in enemies:
		if en.kind == "thorn":
			en.pos = Vector2(790, 400)
			en.state = "chase"
			en.move_cd = 99.0
			en.hp = en.max_hp * 0.68
			en.ghost_hp = en.max_hp * 0.84
			en.hp_flash_t = 0.35
	message = ""
	message_t = 0.0
	await get_tree().create_timer(0.08).timeout
	await _snap("boss-hp-chunk.png")
	# death overlay over lava: words readable, lava only at edges
	test_mode = false
	floor_num = 10
	kills = 23
	run_time = 412.0
	killer = "Vesper Thorn"
	lava_rects = [Rect2(240, 300, 800, 260)]
	scores = [{"floor": 10, "kills": 23, "time": 412}, {"floor": 7, "kills": 15, "time": 300}]
	state = "dead"
	dead_t = TUNE.death_click_delay + 0.5
	message = ""
	message_t = 0.0
	await get_tree().create_timer(0.25).timeout
	await _snap("death-lava.png")
	print("SHOTS DONE")
	get_tree().quit()
