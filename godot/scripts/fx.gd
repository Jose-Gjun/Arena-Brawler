extends Node2D
## Visual FX layer: real Godot lighting, glow, GPU particles, lava shader, vignette.
## Kept separate from gameplay (main.gd) so mechanics stay untouched.

var radial_tex: Texture2D
var spark_tex: Texture2D
var hero_light: PointLight2D
var torch_lights: Array = []
var lava_light: PointLight2D
var chest_light: PointLight2D
var lava_polys: Array = []
var lava_mat: ShaderMaterial
var vignette_mat: ShaderMaterial
var modulate_node: CanvasModulate
var time := 0.0
var env_ref: Environment
var glow_on := true
var lights_on := true
var particle_level := 2
var burst_pool: Array = [] # pooled GPUParticles2D, reused - no alloc per hit
var burst_idx := 0
var ember_nodes: Array = []

const LAVA_SHADER := """
shader_type canvas_item;
uniform float t = 0.0;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
float noise(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x), f.y);
}
varying vec2 wp;
void vertex(){ wp = VERTEX; }
void fragment(){
	vec2 uv = wp / 85.0;
	float n = noise(uv + vec2(t*0.35, t*0.12)) * 0.6
		+ noise(uv*2.7 - vec2(t*0.55, 0.0)) * 0.4;
	vec3 dark = vec3(0.45, 0.08, 0.02);
	vec3 mid = vec3(0.95, 0.32, 0.04);
	vec3 hot = vec3(1.0, 0.78, 0.22);
	vec3 col = mix(dark, mid, smoothstep(0.18, 0.55, n));
	col = mix(col, hot, smoothstep(0.58, 0.85, n));
	float crust = smoothstep(0.62, 0.70, noise(uv * 1.4 + vec2(7.0, 3.0)));
	col = mix(col, vec3(0.10, 0.05, 0.05), crust * 0.85);
	col += vec3(0.9, 0.35, 0.05) * smoothstep(0.86, 0.98, n);
	COLOR = vec4(col * 1.55, 1.0);
}
"""

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float hurt = 0.0;
uniform float t = 0.0;
void fragment(){
	vec2 c = UV - vec2(0.5);
	float d = length(c * vec2(1.25, 1.0));
	float v = smoothstep(0.42, 0.95, d);
	float pulse = hurt * (0.55 + 0.25 * sin(t * 6.0));
	vec3 col = mix(vec3(0.0), vec3(0.55, 0.02, 0.02), pulse);
	COLOR = vec4(col, v * (0.42 + pulse * 0.45));
}
"""

func _make_radial(size: int, hard: float) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size / 2.0
	for y in range(size):
		for x in range(size):
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, hard)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

func setup() -> void:
	z_index = 1 # lava shader sits over floor, under HUD; feet-in-lava look is intended
	radial_tex = _make_radial(256, 1.8)
	spark_tex = _make_radial(64, 0.7)
	# Mood tint: dungeon is dim, lights carve out the fight.
	modulate_node = CanvasModulate.new()
	modulate_node.color = Color(0.62, 0.68, 0.88)
	add_child(modulate_node)
	# Bloom for lava / EX / magic (HDR 2D enabled in project settings).
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.15
	env.glow_bloom = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	env_ref = env
	# Pre-build the burst pool once: shared texture, one material each, reused.
	for i in range(10):
		var bp := GPUParticles2D.new()
		bp.amount = 40
		bp.lifetime = 0.55
		bp.one_shot = true
		bp.explosiveness = 0.92
		bp.z_index = 30
		bp.emitting = false
		var bm := ParticleProcessMaterial.new()
		bm.direction = Vector3(0, -1, 0)
		bm.spread = 180.0
		bm.gravity = Vector3(0, 420, 0)
		bm.damping_min = 120.0
		bm.damping_max = 260.0
		bm.scale_min = 0.10
		bm.scale_max = 0.30
		bp.process_material = bm
		bp.texture = spark_tex
		add_child(bp)
		burst_pool.append(bp)
	hero_light = _light(Color(0.75, 1.0, 0.95), 1.35, 2.6)
	for i in range(2):
		torch_lights.append(_light(Color(1.0, 0.62, 0.28), 1.5, 2.2))
	lava_light = _light(Color(1.0, 0.45, 0.12), 1.7, 3.0)
	chest_light = _light(Color(1.0, 0.82, 0.3), 1.2, 1.8)
	var sh := Shader.new()
	sh.code = LAVA_SHADER
	lava_mat = ShaderMaterial.new()
	lava_mat.shader = sh
	# Vignette + low-HP pulse overlay.
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vsh := Shader.new()
	vsh.code = VIGNETTE_SHADER
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = vsh
	rect.material = vignette_mat
	layer.add_child(rect)

func _light(color: Color, energy: float, scale_: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = radial_tex
	l.color = color
	l.energy = energy
	l.texture_scale = scale_
	l.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(l)
	return l

func apply_quality(glow: bool, lights: bool, particles: int) -> void:
	glow_on = glow
	lights_on = lights
	particle_level = particles
	if env_ref:
		env_ref.glow_enabled = glow
	for l in [hero_light, lava_light, chest_light] + torch_lights:
		if l:
			l.visible = lights
	for e in ember_nodes:
		e.emitting = particles > 0

func sync(delta: float, hero_pos: Vector2, torch_positions: Array, lava_rects: Array,
		chest_pos: Vector2, chest_active: bool, hurt: float, mood: Color) -> void:
	time += delta
	hero_light.visible = lights_on
	# Brighter base tint when lights/glow are off so the game never looks dim.
	modulate_node.color = mood if (lights_on or glow_on) else Color(0.92, 0.95, 1.05)
	hero_light.position = hero_pos + Vector2(0, -26)
	hero_light.energy = 0.95 + sin(time * 3.1) * 0.06
	for i in range(torch_lights.size()):
		if i < torch_positions.size():
			torch_lights[i].visible = lights_on
			torch_lights[i].position = torch_positions[i]
			torch_lights[i].energy = 1.45 + sin(time * 11.0 + i * 2.4) * 0.22 + sin(time * 23.0 + i) * 0.1
		else:
			torch_lights[i].visible = false
	# Lava shader polygons, rebuilt when the rect set changes.
	if lava_polys.size() != lava_rects.size():
		for p in lava_polys:
			p.queue_free()
		lava_polys.clear()
		for r in lava_rects:
			var poly := Polygon2D.new()
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in range(18):
				var a := TAU * float(i) / 18.0
				var wob := 1.0 + 0.10 * sin(a * 3.0 + r.position.x * 0.05) + 0.06 * sin(a * 5.0)
				var pt: Vector2 = r.get_center() + Vector2(cos(a) * r.size.x * 0.52, sin(a) * r.size.y * 0.58) * wob * 0.94
				pts.append(pt)
				uvs.append(Vector2((pt.x - r.position.x) / r.size.x, (pt.y - r.position.y) / r.size.y))
			poly.polygon = pts
			poly.uv = uvs
			poly.material = lava_mat
			poly.z_index = 1
			add_child(poly)
			lava_polys.append(poly)
			embers(r.get_center(), r.size.x)
	lava_mat.set_shader_parameter("t", time)
	if lava_rects.size() > 0:
		lava_light.visible = lights_on
		lava_light.position = lava_rects[0].get_center()
		lava_light.energy = 1.6 + sin(time * 5.0) * 0.25
	else:
		lava_light.visible = false
	chest_light.visible = chest_active and lights_on
	if chest_active:
		chest_light.position = chest_pos
		chest_light.energy = 1.1 + sin(time * 4.0) * 0.3
	vignette_mat.set_shader_parameter("t", time)
	vignette_mat.set_shader_parameter("hurt", hurt)

func burst(pos: Vector2, color: Color, count: int, speed: float, gravity_y: float = 420.0) -> void:
	if particle_level == 0 or burst_pool.is_empty():
		return
	# Reuse next pooled emitter (round-robin). No new node/material/tween per hit.
	var p: GPUParticles2D = burst_pool[burst_idx % burst_pool.size()]
	burst_idx += 1
	p.amount = clampi(count, 4, 48)
	p.position = pos
	var m: ParticleProcessMaterial = p.process_material
	m.initial_velocity_min = speed * 0.35
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, gravity_y, 0)
	m.color = Color(color.r * 1.7, color.g * 1.7, color.b * 1.7, 1.0)
	p.restart()

func embers(pos: Vector2, width: float) -> void:
	if ember_nodes.size() >= 4:
		return # cap: lava embers never pile up
	var p := GPUParticles2D.new()
	p.amount = 14 if particle_level <= 1 else 26
	p.lifetime = 1.6
	p.z_index = 6
	p.position = pos
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(width * 0.45, 8, 1)
	m.direction = Vector3(0, -1, 0)
	m.spread = 24.0
	m.initial_velocity_min = 26.0
	m.initial_velocity_max = 72.0
	m.gravity = Vector3(0, -34, 0)
	m.scale_min = 0.05
	m.scale_max = 0.16
	m.color = Color(2.2, 1.0, 0.28, 0.9)
	p.process_material = m
	p.texture = spark_tex
	add_child(p)
	ember_nodes.append(p)
	p.emitting = particle_level > 0
