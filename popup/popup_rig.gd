class_name PopupRig
extends Node3D
## The pop-up look's rig: camera, light, lens and grade for a paper diorama.
##
## - Camera: pitched down 40 to 45 degrees, vertical field of view 28 to 30.
##   The exported defaults below are a starting point; the demo's presets
##   (demo/presets/) hold the values it uses.
## - Key: one warm, low light, off the camera axis, with soft shadows that fall
##   to a warm leak (paper_light.gdshaderinc), never to black.
## - Fill: a frontal light at about 0.27 of the key; sky (ambient) about 0.14.
## - Lens: tilt_shift.gdshader on a quad on the camera.
## - Grade: Filmic, exposure 0.9, contrast 1.0, saturation 0.95; grain and a
##   warm vignette on a canvas layer (grade.gdshader). ACES turned the prints'
##   orange towards red and clipped their saturation, so the look uses Filmic.
##
## Materials made by card_material() and page_material() are tracked, so
## set_mode() can switch the leak off for the key-only frame.

const CARD_SHADER := preload("shaders/card.gdshader")
const PAGE_SHADER := preload("shaders/page.gdshader")
const TILT_SHIFT := preload("shaders/tilt_shift.gdshader")
const GRADE := preload("shaders/grade.gdshader")
const FIBRE := preload("textures/Paper005_1K-JPG_Color.jpg")

@export var pitch_deg := 50.0
@export var distance := 9.5
@export var fov := 28.0
@export var yaw_deg := 0.0
@export var target := Vector3.ZERO

## The key: degrees off the camera axis (towards the left of the frame) and
## degrees above the page.
@export var key_azimuth_deg := 55.0
@export var key_elevation_deg := 42.0
@export var key_energy := 0.75
@export var key_color := Color(1.0, 0.96, 0.90)
## The key's angular size in degrees: larger gives softer shadow edges, drawn
## with the soft-ultra filter (set in _ready).
@export var key_softness := 1.5
## The key fixed in the world (the direction towards it), for a camera that
## turns: zero (the default) keeps the key at key_azimuth_deg off the
## camera's own axis, so it turns with the camera's yaw.
@export var key_world := Vector3.ZERO
@export var fill_ratio := 0.27
@export var fill_color := Color(1.0, 1.0, 1.0)
@export var sky_ratio := 0.14
@export var sky_color := Color(1.0, 1.0, 1.0)
@export var leak := 0.62

## The tonemapper: "aces", "agx", "filmic" or "reinhard".
@export var tonemapper := "filmic"
@export var exposure := 0.9
@export var contrast := 1.0
@export var saturation := 0.95
@export var grain := 0.01
@export var vignette := 0.03
## How the vignette tints as it darkens (per channel; less on red is warmer).
@export var vignette_tint := Vector3(0.7, 1.0, 1.3)

## The lens (see tilt_shift.gdshader): metres either side of the focal plane
## kept sharp, blur growth, the largest radius in pixels at 1080, and how far
## the focal plane is laid towards the page.
@export var focus_band := 0.25
@export var aperture := 0.06
@export var max_radius := 16.0
@export var tilt := 0.0
## The lens on or off (off for diagnostics).
@export var lens_enabled := true

var camera: Camera3D
var key: DirectionalLight3D
var fill: DirectionalLight3D
var environment: Environment
var mode := "full"

var _lens: MeshInstance3D
var _lens_material: ShaderMaterial
var _grade_layer: CanvasLayer
var _grade_material: ShaderMaterial
var _materials: Array[ShaderMaterial] = []
var _focus := Vector3.ZERO


func _ready() -> void:
	# Soft shadows without the dotted noise of the lower filter qualities.
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	camera = Camera3D.new()
	camera.fov = fov
	camera.near = 0.05
	camera.far = 80.0
	add_child(camera)

	key = DirectionalLight3D.new()
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 45.0
	key.light_angular_distance = key_softness
	key.shadow_blur = 1.0
	key.shadow_bias = 0.03
	key.shadow_normal_bias = 0.6
	key.light_specular = 0.0
	add_child(key)

	fill = DirectionalLight3D.new()
	fill.shadow_enabled = false
	fill.light_specular = 0.0
	add_child(fill)

	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.3, 0.22, 0.15)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)

	_lens_material = ShaderMaterial.new()
	_lens_material.shader = TILT_SHIFT
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_lens = MeshInstance3D.new()
	_lens.mesh = quad
	_lens.material_override = _lens_material
	_lens.extra_cull_margin = 16384.0
	_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(_lens)

	_grade_layer = CanvasLayer.new()
	_grade_layer.layer = 5
	add_child(_grade_layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade_material = ShaderMaterial.new()
	_grade_material.shader = GRADE
	rect.material = _grade_material
	_grade_layer.add_child(rect)

	_focus = target
	apply()


## Places the camera and the lights, and sets the lens and grade, from the
## exported values. Call again after changing them.
func apply() -> void:
	camera.fov = fov
	var pitch := deg_to_rad(pitch_deg)
	var yaw := deg_to_rad(yaw_deg)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.global_transform = Transform3D(Basis.looking_at(-back), target + back * distance)

	key.light_color = key_color
	key.light_angular_distance = key_softness
	key.global_basis = Basis.looking_at(-key_direction())
	fill.light_color = fill_color
	fill.global_basis = Basis.looking_at(-back)

	environment.adjustment_enabled = true
	_set_mode_values()

	_lens_material.set_shader_parameter("focus_point", _focus)
	_lens_material.set_shader_parameter("focus_band", focus_band)
	_lens_material.set_shader_parameter("aperture", aperture)
	_lens_material.set_shader_parameter("max_radius", max_radius)
	_lens_material.set_shader_parameter("tilt", tilt)
	_grade_material.set_shader_parameter("grain", grain)
	_grade_material.set_shader_parameter("vignette", vignette)
	_grade_material.set_shader_parameter("vignette_tint", vignette_tint)
	for m in _materials:
		m.set_shader_parameter("key_dir", key_direction())


## The world direction towards the key light.
## key_azimuth_deg is measured from the camera's own axis, to the left of the
## frame, whatever the camera's yaw (the same convention as the camera's
## back vector; at yaw 0 the key lies at -55 degrees about y).
func key_direction() -> Vector3:
	if key_world != Vector3.ZERO:
		return key_world.normalized()
	var az := deg_to_rad(yaw_deg - key_azimuth_deg)
	var el := deg_to_rad(key_elevation_deg)
	return Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)).normalized()


## The point the lens is focused on.
func focus_on(point: Vector3) -> void:
	_focus = point
	_lens_material.set_shader_parameter("focus_point", point)


## "full": the look. "key_only": the key alone (no fill, sky or leak).
## "flat": the full set of lights with no shadows and no leak (the layer
## steps; contact shadows are the page's, set with mat_contact_strength).
## "calib": the key alone at energy 1, a linear tonemap, no lens and no grade,
## so a grey card's value can be checked against the light.
func set_mode(m: String) -> void:
	mode = m
	_set_mode_values()


func set_grain_seed(value: float) -> void:
	_grade_material.set_shader_parameter("seed", value)


## A material for cards cut from a print (or plain, without one).
func card_material(print_tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CARD_SHADER
	if print_tex:
		m.set_shader_parameter("print_tex", print_tex)
	else:
		m.set_shader_parameter("use_print", false)
	m.set_shader_parameter("fibre_tex", FIBRE)
	m.set_shader_parameter("key_dir", key_direction())
	_track(m)
	return m


func page_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAGE_SHADER
	m.set_shader_parameter("fibre_tex", FIBRE)
	_track(m)
	return m


## The lens's blur radius (pixels at 1080) where a screen point's ray meets
## the page (y = 0), by the formula in tilt_shift.gdshader.
func blur_at_screen(screen: Vector2) -> float:
	var o := camera.project_ray_origin(screen)
	var d := camera.project_ray_normal(screen)
	if d.y >= -1.0e-5:
		return max_radius
	var world := o + d * (-o.y / d.y)
	return blur_at(world)


func blur_at(world: Vector3) -> float:
	var forward := -camera.global_basis.z
	var n := forward.lerp(Vector3.UP, tilt).normalized()
	var defocus := maxf(absf((world - _focus).dot(n)) - focus_band, 0.0)
	var view_z := (world - camera.global_position).dot(forward)
	return minf(aperture * defocus / maxf(view_z, 0.0001) * 1080.0, max_radius)


func _tonemap_mode() -> Environment.ToneMapper:
	match tonemapper:
		"agx":
			return Environment.TONE_MAPPER_AGX
		"filmic":
			return Environment.TONE_MAPPER_FILMIC
		"reinhard":
			return Environment.TONE_MAPPER_REINHARDT
		"linear":
			return Environment.TONE_MAPPER_LINEAR
	return Environment.TONE_MAPPER_ACES


## Sets rig values from a dictionary (colours as [r, g, b]) and applies them.
## A key "mat_<name>" sets that shader parameter on every material the rig
## made (for diagnostics).
func configure(values: Dictionary) -> void:
	for k in values:
		var v = values[k]
		if v is Array:
			v = Vector3(v[0], v[1], v[2]) if k == "vignette_tint" else Color(v[0], v[1], v[2])
		if String(k).begins_with("mat_"):
			for m in _materials:
				m.set_shader_parameter(String(k).substr(4), v)
		elif k == "mode":
			mode = String(v)
		else:
			set(k, v)
	apply()


func _track(m: ShaderMaterial) -> void:
	_materials.append(m)
	m.set_shader_parameter("leak", 0.0 if mode != "full" else leak)


func _set_mode_values() -> void:
	var flat := mode == "flat"
	var full := mode == "full" or flat
	var calib := mode == "calib"
	key.light_energy = 1.0 if calib else key_energy
	key.shadow_enabled = not flat
	fill.visible = full
	fill.light_energy = key_energy * fill_ratio
	environment.ambient_light_color = sky_color
	environment.ambient_light_energy = key_energy * sky_ratio if full else 0.0
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR if calib else _tonemap_mode()
	environment.tonemap_exposure = 1.0 if calib else exposure
	environment.adjustment_contrast = 1.0 if calib else contrast
	environment.adjustment_saturation = 1.0 if calib else saturation
	_lens.visible = not calib and lens_enabled
	_grade_layer.visible = not calib
	for m in _materials:
		m.set_shader_parameter("leak", leak if full and not flat else 0.0)
