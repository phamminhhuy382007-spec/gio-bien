class_name DayNight
extends Node3D
## Sun angle, sky, fog and ambient colours by game minute; windows and street lamps glow from
## 18:00 (emission only, no extra lights, GDD 4.2). Medium/High add distance fog, glow (bloom) and
## a warm low sun in the late afternoon; Low keeps only sky colour and sun.

const LAMPS_ON_HOUR := 18
## Compatibility renderer (4.8): with sun shadows on, lit surfaces come out about 10x brighter
## (they blow out to white), so the sun energy is scaled down while shadows are on.
const SHADOW_SUN_K := 0.11

var sun := DirectionalLight3D.new()
var env := WorldEnvironment.new()
var sky_mat := ProceduralSkyMaterial.new()
var glow_material: StandardMaterial3D = null
var water_material: ShaderMaterial = null
var clouds: Node3D = null
var lamps_on := false
var sun_k := 1.0
var effects := true

# [hour, sky_top, horizon, sun colour, sun energy, ambient energy, fog colour]
const KEYS: Array = [
	[6.0, Color("#f3a582"), Color("#ffd9b0"), Color("#ffb877"), 0.5, 0.32, Color("#f6cfae")],
	[8.0, Color("#86c6f0"), Color("#dcefff"), Color("#fff0d8"), 0.8, 0.38, Color("#d9ecf7")],
	[15.0, Color("#5eaee8"), Color("#cfe8ff"), Color("#fff3dd"), 0.85, 0.38, Color("#d2e8f7")],
	[17.5, Color("#e98a5c"), Color("#ffcf8a"), Color("#ff9e52"), 0.75, 0.32, Color("#f7c28e")],
	[19.0, Color("#3d3f80"), Color("#b0708a"), Color("#a7a8ff"), 0.18, 0.24, Color("#6d5f8a")],
	[22.0, Color("#0e1433"), Color("#253060"), Color("#7f90d8"), 0.08, 0.17, Color("#1b2448")],
]


func _ready() -> void:
	sun.name = "Sun"
	sun.shadow_enabled = false
	sun.directional_shadow_max_distance = 80.0
	sun.shadow_blur = 1.5
	add_child(sun)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.fog_light_energy = 1.0
	e.fog_density = 0.0022
	e.fog_sky_affect = 0.1
	e.glow_intensity = 0.35
	e.glow_strength = 1.0
	e.glow_bloom = 0.05
	e.glow_hdr_threshold = 1.3
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.environment = e
	add_child(env)
	sky_mat.ground_bottom_color = Color("#2f6f8f")
	sky_mat.sun_angle_max = 8.0
	sky_mat.sun_curve = 0.1
	update_minute(0)


func set_effects(on: bool) -> void:
	effects = on
	env.environment.fog_enabled = on
	env.environment.glow_enabled = on


func set_shadows(on: bool) -> void:
	sun.shadow_enabled = on
	sun_k = SHADOW_SUN_K if on else 1.0


## minute = minutes since 06:00 (0..960).
func update_minute(minute: int) -> void:
	var h := 6.0 + minute / 60.0
	var a: Array = KEYS[0]
	var b: Array = KEYS[KEYS.size() - 1]
	for i in KEYS.size() - 1:
		if h >= float(KEYS[i][0]) and h <= float(KEYS[i + 1][0]):
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var f := 0.0 if float(b[0]) == float(a[0]) else clampf((h - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	f = f * f * (3.0 - 2.0 * f)
	sky_mat.sky_top_color = (a[1] as Color).lerp(b[1], f)
	sky_mat.sky_horizon_color = (a[2] as Color).lerp(b[2], f)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.darkened(0.1)
	sun.light_color = (a[3] as Color).lerp(b[3], f)
	sun.light_energy = lerpf(float(a[4]), float(b[4]), f) * sun_k
	var e := env.environment
	e.ambient_light_color = sky_mat.sky_horizon_color.lerp(Color.WHITE, 0.35)
	e.ambient_light_energy = lerpf(float(a[5]), float(b[5]), f)
	e.fog_light_color = (a[6] as Color).lerp(b[6], f)
	# Sun travels east (06:00) to west (19:00), low and long-shadowed in the late afternoon;
	# after that it becomes a dim bluish "moon" light.
	var day_f := clampf((h - 6.0) / 13.0, 0.0, 1.0)
	var elev := deg_to_rad(8.0 + 52.0 * sin(day_f * PI))
	if h > 19.0:
		elev = deg_to_rad(40.0)
	var azim := deg_to_rad(-75.0 + 150.0 * day_f)
	sun.rotation = Vector3(-elev, azim + PI, 0.0)
	if water_material != null:
		water_material.set_shader_parameter("sky", sky_mat.sky_horizon_color.lerp(sky_mat.sky_top_color, 0.4))
	set_lamps(h >= LAMPS_ON_HOUR)


func set_lamps(on: bool) -> void:
	lamps_on = on
	if glow_material != null:
		glow_material.emission_energy_multiplier = 2.2 if on else 0.0


func _process(delta: float) -> void:
	if clouds != null:
		clouds.position.x = fmod(clouds.position.x + delta * 0.8, 240.0)
