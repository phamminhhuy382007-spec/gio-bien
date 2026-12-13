class_name DayNight
extends Node3D
## Sun angle, sky and ambient colours by game minute; street lamps (emission only) from 18:00 (GDD 4.2).

const LAMPS_ON_HOUR := 18

var sun := DirectionalLight3D.new()
var env := WorldEnvironment.new()
var sky_mat := ProceduralSkyMaterial.new()
var bulb_material: StandardMaterial3D = null
var lamps_on := false
var sun_k := 1.0

# key colours over the day: [hour, sky_top, horizon, sun colour, sun energy, ambient energy]
const KEYS: Array = [
	[6.0, Color("#f6b38e"), Color("#ffe0c2"), Color("#ffc58f"), 0.45, 0.3],
	[9.0, Color("#7cc4ef"), Color("#d7efff"), Color("#fff6e6"), 0.8, 0.38],
	[15.0, Color("#6bb8ec"), Color("#d2ecff"), Color("#fff3dd"), 0.8, 0.38],
	[18.0, Color("#f08a5d"), Color("#ffd29d"), Color("#ffae72"), 0.5, 0.3],
	[19.5, Color("#3a3f78"), Color("#8f6f9f"), Color("#9fa8ff"), 0.15, 0.22],
	[22.0, Color("#141a3a"), Color("#2c3462"), Color("#8090d0"), 0.06, 0.16],
]


func _ready() -> void:
	sun.name = "Sun"
	sun.shadow_enabled = false
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	sky_mat.ground_bottom_color = Color("#5fa8c8")
	sky_mat.ground_horizon_color = Color("#a9d6e5")
	sky_mat.sun_angle_max = 10.0
	update_minute(0)


## Compatibility renderer (4.8): with sun shadows on, lit surfaces come out about 10x brighter
## (they blow out to white), so the sun energy is scaled down while shadows are on.
const SHADOW_SUN_K := 0.11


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
	sky_mat.sky_top_color = (a[1] as Color).lerp(b[1], f)
	sky_mat.sky_horizon_color = (a[2] as Color).lerp(b[2], f)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.darkened(0.15)
	sun.light_color = (a[3] as Color).lerp(b[3], f)
	sun.light_energy = lerpf(float(a[4]), float(b[4]), f) * sun_k
	var e := env.environment
	e.ambient_light_color = sky_mat.sky_horizon_color.lerp(Color.WHITE, 0.4)
	e.ambient_light_energy = lerpf(float(a[5]), float(b[5]), f)
	# Sun travels east (06:00) to west (19:00); after that it becomes a low "moon" light.
	var day_f := clampf((h - 6.0) / 13.0, 0.0, 1.0)
	var elev := deg_to_rad(10.0 + 55.0 * sin(day_f * PI))
	if h > 19.0:
		elev = deg_to_rad(35.0)
	var azim := deg_to_rad(-70.0 + 140.0 * day_f)
	sun.rotation = Vector3(-elev, azim + PI, 0.0)
	set_lamps(h >= LAMPS_ON_HOUR)


func set_lamps(on: bool) -> void:
	lamps_on = on
	if bulb_material != null:
		bulb_material.emission_energy_multiplier = 2.5 if on else 0.0
