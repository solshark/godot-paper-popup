extends Node3D
## The noir pop-up spread: a city street corner at midnight, folded up from a
## printed page in the pop-up look (res://popup).
##
## The demo of "same rig, different light". The spread stands under the
## paper light (presets/paper.json); N blends every rig setting into the noir
## light (presets/noir.json) over 3 s, and back. Both presets hold only keys
## that PopupRig.configure() accepts. The blind stripes come from the cookie:
## a card with slots, standing off frame on the noir key's path. It is
## scenery, not a setting, and it stands under both lights.
##
## The practical lights (presets/practicals.json) come on with P after the
## switch: the window, the hallway behind the detective, the lamp (its panes
## and its pool on the pavement) and the neon (its tube and its red spill,
## flickering), one after another on one clock. Their glowing parts are the
## card shader's emission masks (demo/masks/).
##
## L steps through the layer steps (layers.json): how the finished frame is
## built up, from plain cards under flat light to the full look, then the
## finished frame with the prints off, then back to the finished frame.
##
## Uses only PopupRig, PopupCardMesh and HingeSpring from res://popup.
##
## Keys: N switches the light, P the practical lights, Space folds everything
## down or up, R folds it up again from flat, L steps through the layer steps,
## H hides the key hint, Esc quits.

const PAPER_PRESET := "res://demo/presets/paper.json"
const NOIR_PRESET := "res://demo/presets/noir.json"
const PRACTICALS_PRESET := "res://demo/presets/practicals.json"
const LAYERS := "res://demo/layers.json"
const MASK_WINDOW := preload("res://demo/masks/noir_facade_emit_window_face.png")
const MASK_HALL := preload("res://demo/masks/noir_facade_emit_hallway_face.png")
const MASK_PANES := preload("res://demo/masks/noir_lamp_emit_panes.png")
const MASK_TUBE := preload("res://demo/masks/noir_sign_emit_tube.png")

const FACADE := preload("res://demo/prints/noir_facade_face.png")
const SIDE := preload("res://demo/prints/noir_side_face.png")
const STREET_FULL := preload("res://demo/prints/noir_street_lift_full.png")
const STREET_HALF := preload("res://demo/prints/noir_street_lift_half.png")
const LAMP := preload("res://demo/prints/noir_lamp.png")
const SIGN := preload("res://demo/prints/noir_sign.png")
const SEDAN := preload("res://demo/prints/noir_sedan.png")
const DETECTIVE := preload("res://demo/prints/noir_detective.png")

const THICK := 0.045
const FIGURE_THICK := 0.02

## The block: a box fold of the facade and its right side wall, with a plain
## roof slab. Its facade's front face is the world's z = 0,
## centred on x = 0; the street lies in front of it (+z).
const BLOCK_H := 7.5
const FACADE_W := 7.5 * 910.0 / 1449.0
const BLOCK_D := 7.5 * 911.0 / 1449.0
## The bands of the two faces (plinth top, string courses, cornice), as
## fractions of their height from the bottom (measured on the prints):
## the side wall's are mapped onto the facade's so they meet at the corner.
const FACE_KNOTS := [0.0, 0.058, 0.357, 0.635, 0.924, 1.0]
const SIDE_KNOTS := [0.0, 0.059, 0.344, 0.620, 0.924, 1.0]
const ROOF_COLOR := Color(0.26, 0.26, 0.27)

## The doorway on the facade print (the hallway mask's box): across the face
## 0.615 to 0.705, up the face 0.026 to 0.253.
const DOOR_X := Vector2(-FACADE_W * 0.5 + 0.615 * FACADE_W, -FACADE_W * 0.5 + 0.705 * FACADE_W)
const DOOR_TOP := 0.253 * 7.5

## The street print, laid at STREET_PPM pixels a metre. Two lifts of the
## same print: street_pick 1 lays the half lift (its darks lifted half as
## far, v' = 0.75 v + 0.25), 0 the full lift. Its top edge lies
## just behind the facade, so the pavement (its top 350 rows) runs along the
## block; beyond its edges the page mirrors it.
const STREET_PPM := 140.0
const STREET_PX := Vector2(1536.0, 1024.0)

## The pieces (world metres; their sizes are the prints').
const SIGN_H := 1.8
const SIGN_HINGE := Vector3(1.55, 2.85, 0.0)
const SIGN_GAP := 0.03
const LAMP_H := 3.6
const SEDAN_H := 1.29
const DETECTIVE_H := 1.4

const PIECE_LAG := 0.28
const PART_LAG := 0.07
const FREQ_JITTER := [0.0, 0.025, -0.03, 0.02]
## The light switch's length, seconds.
const SWITCH_S := 3.0
## The practical lights' fade when switched off, seconds.
const PRAC_FADE_S := 0.4
## The visual layer of the lamp's card alone: its own pool's shadow leaves it
## out (the pool's light sits inside the lantern).
const LAMP_LAYER := 2
## The rig values every layer step may change, as they are in the finished
## frame (the presets set the rest).
const LAYER_RESTORE := {"mode": "full", "lens_enabled": true}
## The material parameters the layer steps change, saved per material.
const LAYER_PARAMS := ["use_print", "use_street", "plain_color", "contact_strength"]
const HINT := "Noir pop-up    N light    P practicals    Space fold down / up    R again from flat    L layers    H hide    Esc quit"

## Layout, which a scene built on this one may change before _ready().
var street_origin := Vector2(-5.1, -0.10)
var street_pick := 1.0
var lamp_pos := Vector3(0.35, 0.0, 2.15)
var sedan_pos := Vector3(3.05, 0.0, 2.95)
var detective_pos := Vector3(0.80, 0.0, 0.30)
## The cookie: "stand" (a wall standing on the page, on the noir key's path,
## its window's slots lighting the doorway: through the switch its shadow
## comes in from the frame's edge as a building's does), "float" (the same
## wall without its lower part: the street stays moonlit, but through the
## switch its shadow crosses the street as a band) or "off". cookie_h is how far it stands
## from the facade, measured on the page along the noir key: at 24 m it is
## behind and above the camera, and under the paper key its shadow falls
## outside the frame (at 8 m, 92 % of it fell inside). Its wall shades the
## facade up to the upper string course (4.8 m), so the top storey keeps the
## moonlight, as under a lower building's roofline.
var cookie_mode := "stand"
var cookie_h := 24.0
## The window in the cookie, as the patch it lights on the facade (x across
## the facade, y up it), and the solid wall around it, the same way.
var cookie_window := Rect2(0.15, 0.0, 1.45, 2.7)
var cookie_wall := Rect2(-FACADE_W * 0.5 - 0.6, 0.0, FACADE_W + 1.2, 4.8)
## The blinds: slat pitch and slat (the rest of the pitch is the gap), metres.
var cookie_pitch := 0.25
var cookie_slat := 0.13
const COOKIE_THICK := 0.01

var rig: PopupRig
var paper: Dictionary
var noir: Dictionary
## The practical lights' values (presets/practicals.json).
var prac: Dictionary
## The practical lights: their own clock (seconds since P, stepped at HingeSpring.STEP so
## stills and captures match) and its fade (1 on, falling to 0 when off).
var prac_on := false
var prac_t := 0.0
var prac_fade := 0.0
var pool: SpotLight3D
var spill: OmniLight3D
var _face_mat: ShaderMaterial
var _lamp_mat: ShaderMaterial
var _sign_mat: ShaderMaterial
var _lamp_card: MeshInstance3D
var _detective_mat: ShaderMaterial
## The detective's pale rim under noir, as a share of the preset's
## highlight_amount on every card (0.7): 0.5 on his card alone. At 4K the
## full rim read as a sticker outline down his key-side edges. The paper
## light's rim is left as it is.
var detective_rim := 0.5 / 0.7
## The light: 0 the paper preset, 1 the noir preset, between them a blend.
var light := 0.0
var page_material: ShaderMaterial
var cookie: Node3D
## Each fold: {spring, node, kind ("rock" | "rel"), base, front, back, sign,
## axis, angle, from, name}.
var folds: Array[Dictionary] = []
## Each piece: {name, parts: [[fold indices]], centre, contacts:
## [[local a, local b, owner node, [fold indices], radius]], root}.
var pieces: Array[Dictionary] = []
var up := false

var _cards: Array[MeshInstance3D] = []
var _hint_layer: CanvasLayer
var _hint: Label
## The layer steps (layers.json), in order, and their names; layer is the
## step shown (-1 the finished frame).
var layers: Array[Dictionary] = []
var layer_names: Array[String] = []
var layer := -1
## Each card and page material with its LAYER_PARAMS as built.
var _layer_saved: Array = []
var _acc := 0.0
var _switch_from := 0.0
var _switch_to := 0.0
var _switch_t := 1.0


func _ready() -> void:
	paper = _load_preset(PAPER_PRESET)
	noir = _load_preset(NOIR_PRESET)
	prac = _load_preset(PRACTICALS_PRESET)
	var steps := _load_preset(LAYERS)
	for k in steps:
		layer_names.append(String(k))
		layers.append(steps[k])
	_options()
	rig = PopupRig.new()
	var t: Array = paper["target"]
	rig.target = Vector3(t[0], t[1], t[2])
	add_child(rig)
	rig.camera.make_current()
	# The camera first: the pieces face it.
	rig.configure(blend_values(0.0))
	_build_page()
	_build_block()
	_build_lamp()
	_build_sedan()
	_build_detective()
	_build_cookie()
	_build_practicals()
	_build_hint()
	# Material keys reach only the materials that exist: set the light after
	# every card is built.
	hold_light(light)
	_save_layer_params()
	var cam := rig.camera.global_position
	pieces.sort_custom(func(a, b): return Vector2(a["centre"].x - cam.x, a["centre"].z - cam.z).length() < Vector2(b["centre"].x - cam.x, b["centre"].z - cam.z).length())
	for i in folds.size():
		folds[i]["spring"].freq = 4.5 * (1.0 + FREQ_JITTER[i % FREQ_JITTER.size()])
	_apply_folds()
	_start()


## A scene built on this one sets its options here (layout, cookie, or
## changes to the presets), after the presets are loaded.
func _options() -> void:
	pass


## The demo starts flat and folds up.
func _start() -> void:
	fold_up(1.0)


func _process(delta: float) -> void:
	if _switch_t < 1.0:
		_switch_t = minf(_switch_t + delta / SWITCH_S, 1.0)
		set_light(lerpf(_switch_from, _switch_to, smoothstep(0.0, 1.0, _switch_t)))
	rig.set_grain_seed(float(Engine.get_process_frames() % 97))
	_acc += delta
	while _acc >= HingeSpring.STEP:
		_acc -= HingeSpring.STEP
		_step()
	_apply_folds()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_N:
			switch_light(0.0 if _switch_to > 0.5 else 1.0)
		KEY_P:
			practicals(not prac_on)
		KEY_SPACE:
			if up:
				fold_down()
			else:
				fold_up()
		KEY_R:
			reset()
			fold_up(0.3)
		KEY_L:
			step_layer()
		KEY_H:
			_hint_layer.visible = not _hint_layer.visible
		KEY_ESCAPE:
			get_tree().quit()


# --- The light -------------------------------------------------------------

static func _load_preset(path: String) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for k in d.keys():
		if String(k).begins_with("_"):
			d.erase(k)
	return d


## Blends the light towards `to` (0 paper, 1 noir) over SWITCH_S seconds,
## from wherever it is now.
func switch_light(to: float) -> void:
	_switch_from = light
	_switch_to = to
	_switch_t = 0.0


## Stops any switch and holds the light at f (0 the paper preset, 1 noir).
func hold_light(f: float) -> void:
	_switch_t = 1.0
	_switch_from = f
	_switch_to = f
	set_light(f)


## Sets the rig to the light at f: 0 the paper preset, 1 the noir preset.
func set_light(f: float) -> void:
	light = clampf(f, 0.0, 1.0)
	var v := blend_values(light)
	rig.configure(v)
	if layer >= 0:
		rig.configure(layers[layer])
	rig.focus_on(rig.target)
	if _detective_mat and v.has("mat_highlight_amount"):
		_detective_mat.set_shader_parameter("highlight_amount", float(v["mat_highlight_amount"]) * lerpf(1.0, detective_rim, light))


# --- The layer steps -------------------------------------------------------

## Shows the next layer step; after the last, the finished frame again.
func step_layer() -> void:
	layer += 1
	if layer >= layers.size():
		layer = -1
	show_layer(layer)


## Shows layer step i (-1 the finished frame). Each step starts from the
## finished frame, so the steps do not build on one another.
func show_layer(i: int) -> void:
	layer = clampi(i, -1, layers.size() - 1)
	for entry in _layer_saved:
		var m: ShaderMaterial = entry[0]
		var saved: Dictionary = entry[1]
		for p in saved:
			m.set_shader_parameter(p, saved[p])
	rig.configure(LAYER_RESTORE)
	set_light(light)
	if _hint:
		_hint.text = HINT if layer < 0 else HINT + "    Layer: " + layer_names[layer]


## Saves LAYER_PARAMS of every card and page material, as built.
func _save_layer_params() -> void:
	_layer_saved.clear()
	var seen := {}
	for node in find_children("*", "MeshInstance3D", true, false):
		var m := (node as MeshInstance3D).material_override as ShaderMaterial
		if m == null or seen.has(m):
			continue
		if m.shader != PopupRig.CARD_SHADER and m.shader != PopupRig.PAGE_SHADER:
			continue
		seen[m] = true
		var saved := {}
		for p in LAYER_PARAMS:
			saved[p] = m.get_shader_parameter(p)
		_layer_saved.append([m, saved])


## The rig values between the two presets: numbers and colours are lerped,
## the key's azimuth and elevation as angles the short way round, words
## (the tonemapper) switch half way.
func blend_values(f: float) -> Dictionary:
	var out := {}
	for k in paper:
		if k == "target" or not noir.has(k):
			continue
		var a = paper[k]
		var b = noir[k]
		if String(k).ends_with("_deg"):
			out[k] = rad_to_deg(lerp_angle(deg_to_rad(float(a)), deg_to_rad(float(b)), f))
		elif a is Array:
			var c := []
			for i in a.size():
				c.append(lerpf(float(a[i]), float(b[i]), f))
			out[k] = c
		elif a is String:
			out[k] = a if f < 0.5 else b
		else:
			out[k] = lerpf(float(a), float(b), f)
	return out


## The world direction towards the key at light f, from the presets (the
## rig's own key_direction() gives the current one).
func key_direction_at(f: float) -> Vector3:
	var v := blend_values(f)
	var az := deg_to_rad(float(v["yaw_deg"]) - float(v["key_azimuth_deg"]))
	var el := deg_to_rad(float(v["key_elevation_deg"]))
	return Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)).normalized()


# --- The folds -------------------------------------------------------------

func fold_up(after := 0.0) -> void:
	up = true
	var t := maxf(after, 0.0)
	for piece in pieces:
		# A hidden piece takes no turn in the order.
		if not (piece["root"] as Node3D).visible:
			continue
		var parts: Array = piece["parts"]
		for k in parts.size():
			for i in parts[k]:
				folds[i]["spring"].rise(t + PART_LAG * k)
		t += PIECE_LAG


func fold_down(after := 0.0) -> void:
	up = false
	practicals(false)
	var t := maxf(after, 0.0)
	for k in range(pieces.size() - 1, -1, -1):
		var parts: Array = pieces[k]["parts"]
		for j in range(parts.size() - 1, -1, -1):
			for i in parts[j]:
				folds[i]["spring"].fall(t + PART_LAG * (parts.size() - 1 - j))
		t += PIECE_LAG


func reset() -> void:
	for f in folds:
		f["spring"].reset(false)
	_acc = 0.0
	up = false
	prac_on = false
	prac_t = 0.0
	prac_fade = 0.0
	_apply_practicals()
	_apply_folds()


func _step() -> void:
	for f in folds:
		f["spring"].step()
	if prac_on:
		prac_t += HingeSpring.STEP
		prac_fade = 1.0
	elif prac_fade > 0.0:
		prac_fade = maxf(prac_fade - HingeSpring.STEP / PRAC_FADE_S, 0.0)


## Rock folds turn about their bottom edge: the back edge while lying back
## (sign -1) and the front edge past upright, so nothing passes below the
## page. Rel folds turn about an axis of their parent, from `from` (p = 0) to
## `angle` (p = 1). Then the page gets every base as a contact shadow.
func _apply_folds() -> void:
	for f in folds:
		var p: float = f["spring"].p
		var node: Node3D = f["node"]
		var base: Transform3D = f["base"]
		if f["kind"] == "rock":
			var theta := float(f["sign"]) * (1.0 - p) * PI * 0.5
			var edge := Vector3(0.0, 0.0, float(f["front"]) if theta > 0.0 else float(f["back"]))
			node.transform = base * Transform3D(Basis(), edge) * Transform3D(Basis(Vector3.RIGHT, theta), Vector3.ZERO) * Transform3D(Basis(), -edge)
		else:
			node.transform = base * Transform3D(Basis(f["axis"], lerpf(float(f["from"]), float(f["angle"]), p)), Vector3.ZERO)
	var segs := PackedVector4Array()
	var info := PackedVector2Array()
	for piece in pieces:
		# A hidden piece leaves no contact shadow.
		if not (piece["root"] as Node3D).visible:
			continue
		for c in piece["contacts"]:
			var card_node: Node3D = c[2]
			var a: Vector3 = card_node.to_global(c[0])
			var b: Vector3 = card_node.to_global(c[1])
			var lift := 1.0
			for i in c[3]:
				lift = minf(lift, folds[i]["spring"].p)
			segs.append(Vector4(a.x, a.z, b.x, b.z))
			info.append(Vector2(c[4], clampf(lift, 0.0, 1.0)))
	page_material.set_shader_parameter("contact_count", segs.size())
	page_material.set_shader_parameter("contact_segs", segs)
	page_material.set_shader_parameter("contact_info", info)
	_apply_practicals()


func _rock(parent: Node3D, base: Transform3D, fold_sign: float, front: float, label: String, back := 0.0) -> Node3D:
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	folds.append({"spring": HingeSpring.new(), "node": node, "kind": "rock", "base": base, "front": front, "back": back, "sign": fold_sign, "name": label})
	return node


func _rel(parent: Node3D, base: Transform3D, axis: Vector3, angle: float, label: String, from := 0.0) -> Node3D:
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	folds.append({"spring": HingeSpring.new(), "node": node, "kind": "rel", "base": base, "axis": axis, "angle": angle, "from": from, "name": label})
	return node


func _mesh(mesh: ArrayMesh, material: Material, clip := Vector4(0, 0, 1, 1), cut := Vector4.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.set_instance_shader_parameter("uv_clip", clip)
	mi.set_instance_shader_parameter("cut_edges", cut)
	_cards.append(mi)
	return mi


## The yaw that turns a card at pos to face the camera, plus turn_deg.
func _facing(pos: Vector3, turn_deg := 0.0) -> float:
	var cam := rig.camera.global_position
	var to_cam := Vector2(cam.x - pos.x, cam.z - pos.z).normalized()
	return atan2(to_cam.x, to_cam.y) + deg_to_rad(turn_deg)


static func _image(tex: Texture2D) -> Image:
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		img = Image.load_from_file(ProjectSettings.globalize_path(tex.resource_path))
	if img.is_compressed():
		img.decompress()
	return img


# --- The spread ------------------------------------------------------------

func _build_page() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	var page := MeshInstance3D.new()
	page.name = "page"
	page.mesh = plane
	page_material = rig.page_material()
	page_material.set_shader_parameter("use_street", true)
	page_material.set_shader_parameter("street_a", STREET_FULL)
	page_material.set_shader_parameter("street_b", STREET_HALF)
	page_material.set_shader_parameter("street_pick", street_pick)
	page_material.set_shader_parameter("street_origin", street_origin)
	page_material.set_shader_parameter("street_size", STREET_PX / STREET_PPM)
	page_material.set_shader_parameter("fibre_amount", 0.12)
	page_material.set_shader_parameter("contact_strength", 1.0)
	page.material_override = page_material
	add_child(page)


## The block, folded as a box: the side wall stands first (it lies outward
## while flat), the roof slab swings up from its inner face over the block,
## then the facade stands under the roof (it lies back over the footprint).
## The blade sign lies folded against the facade's front and swings out at
## right angles once the facade stands. No left or back wall: the camera
## never sees them.
func _build_block() -> void:
	var root := Node3D.new()
	root.name = "block"
	root.position = Vector3(0.0, 0.002, -BLOCK_D * 0.5)
	add_child(root)
	var half := FACADE_W * 0.5
	var face_mat := rig.card_material(FACADE)
	_face_mat = face_mat
	var side_mat := rig.card_material(SIDE)
	var roof_mat := rig.card_material(null)
	roof_mat.set_shader_parameter("plain_color", ROOF_COLOR)
	var full := Vector4(0, 0, 1, 1)

	var side := _rock(root, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(half - THICK, 0, -THICK * 0.5)), 1.0, THICK, "block_side")
	# The side wall's local -x is its front end, at the corner (a fold: no
	# cut line); its top and back edges are cut.
	side.add_child(_mesh(PopupCardMesh.slab(BLOCK_D - THICK, BLOCK_H, THICK, 0.0, full,
			PackedFloat32Array(FACE_KNOTS), PackedFloat32Array(SIDE_KNOTS)), side_mat, full, Vector4(0, 1, 1, 0)))
	var i_side := folds.size() - 1
	var roof := _rel(side, Transform3D(Basis(), Vector3(0, BLOCK_H, 0)), Vector3.RIGHT, -PI * 0.5, "block_roof", -PI)
	roof.add_child(_mesh(PopupCardMesh.slab(BLOCK_D - THICK, FACADE_W - THICK, THICK, 0.0, full), roof_mat, full, Vector4(1, 1, 1, 1)))
	var i_roof := folds.size() - 1

	var facade := _rock(root, Transform3D(Basis(), Vector3(0, 0, BLOCK_D * 0.5 - THICK)), -1.0, THICK, "block_facade")
	# The facade's right edge is the corner's fold; its left and top are cut.
	facade.add_child(_mesh(PopupCardMesh.slab(FACADE_W, BLOCK_H, THICK, 0.0, full), face_mat, full, Vector4(1, 1, 0, 0)))
	var i_facade := folds.size() - 1

	# The blade sign: its print mirrored, so its bracket (the print's left
	# edge) is at the hinge and its glass faces the camera's side, like the
	# side wall.
	var sign_o := PopupCardMesh.outline(_image(SIGN))
	var s_scale := SIGN_H / (float(sign_o["hinge_y"]) - Rect2(sign_o["crop"]).position.y)
	var bracket := (float(sign_o["stem_x"]) - Rect2(sign_o["crop"]).position.x) * s_scale
	var blade := _rel(facade, Transform3D(Basis(), Vector3(SIGN_HINGE.x, SIGN_HINGE.y, THICK + SIGN_GAP)), Vector3.UP, PI * 0.5, "block_sign", 0.0)
	var holder := Node3D.new()
	holder.position = Vector3(-bracket, 0, 0)
	blade.add_child(holder)
	_sign_mat = rig.card_material(SIGN)
	holder.add_child(_mesh(PopupCardMesh.build(sign_o, SIGN_H, THICK, 0.0, Rect2(), true), _sign_mat, full))
	var i_sign := folds.size() - 1

	var zf := BLOCK_D * 0.5
	pieces.append({
		"name": "block", "root": root, "parts": [[i_side], [i_roof], [i_facade], [i_sign]], "centre": Vector3(0, 0, -BLOCK_D * 0.5),
		"contacts": [
			[Vector3(-half, 0, zf), Vector3(half, 0, zf), root, [i_facade], 0.5],
			[Vector3(half, 0, zf), Vector3(half, 0, -zf), root, [i_side], 0.5],
		],
	})


## A single cut card on a rock fold, faced to the camera (plus turn_deg),
## lying back (away from the camera) or forward while flat.
func _build_card(label: String, tex: Texture2D, height: float, pos: Vector3, thick: float, turn_deg: float, fold_sign: float, radius: float, face_camera := true, mat: ShaderMaterial = null) -> MeshInstance3D:
	var o := PopupCardMesh.outline(_image(tex))
	var root := Node3D.new()
	root.name = label
	root.position = pos + Vector3(0, 0.002, 0)
	root.rotation.y = _facing(pos, turn_deg) if face_camera else deg_to_rad(turn_deg)
	add_child(root)
	var hinge := _rock(root, Transform3D(), fold_sign, thick, label)
	var mi := _mesh(PopupCardMesh.build(o, height, thick, 0.0), mat if mat else rig.card_material(tex), PopupCardMesh.uv_clip(o))
	hinge.add_child(mi)
	var i := folds.size() - 1
	var px_scale := height / (float(o["hinge_y"]) - Rect2(o["crop"]).position.y)
	var half := float(o["stem_width"]) * px_scale * 0.5
	pieces.append({
		"name": label, "root": root, "parts": [[i]], "centre": pos,
		"contacts": [[Vector3(-half, 0, thick * 0.5), Vector3(half, 0, thick * 0.5), root, [i], radius]],
	})
	return mi


## The lamp at the kerb, lying forward while flat (lying back, it would
## reach the facade's net).
func _build_lamp() -> void:
	_lamp_mat = rig.card_material(LAMP)
	_lamp_card = _build_card("lamp", LAMP, LAMP_H, lamp_pos, THICK, 0.0, 1.0, 0.35, true, _lamp_mat)
	_lamp_card.layers = 1 << (LAMP_LAYER - 1)


## The sedan at the kerb, parallel to it (its card faces the street's +z),
## lying back onto the carriageway.
func _build_sedan() -> void:
	_build_card("sedan", SEDAN, SEDAN_H, sedan_pos, THICK, 0.0, -1.0, 0.45, false)


## The detective in the doorway, a static figure card, lying forward onto
## the pavement while flat.
func _build_detective() -> void:
	var mi := _build_card("detective", DETECTIVE, DETECTIVE_H, detective_pos, FIGURE_THICK, 0.0, 1.0, 0.24)
	_detective_mat = mi.material_override as ShaderMaterial


## The cookie: a plain card wall off frame on the noir key's path, parallel
## to the facade, with a window of horizontal slats (separate slabs, so no
## enclosed holes). Every point of it is the facade point it shades, moved
## towards the noir key, so its window lights cookie_window on the facade and
## its wall shades cookie_wall. It does not fold.
func _build_cookie() -> void:
	cookie = Node3D.new()
	cookie.name = "cookie"
	add_child(cookie)
	if cookie_mode == "off":
		cookie.visible = false
		return
	var to_key := key_direction_at(1.0)
	var flat := Vector2(to_key.x, to_key.z).length()
	var shift := to_key * (cookie_h / flat)
	var mat := rig.card_material(null)
	mat.set_shader_parameter("plain_color", Color(0.3, 0.3, 0.3))
	var w := cookie_wall
	var win := cookie_window
	var rects: Array[Rect2] = [
		Rect2(w.position.x, w.position.y, win.position.x - w.position.x, w.size.y),
		Rect2(win.end.x, w.position.y, w.end.x - win.end.x, w.size.y),
		Rect2(win.position.x, win.end.y, win.size.x, w.end.y - win.end.y),
	]
	if win.position.y > w.position.y:
		rects.append(Rect2(win.position.x, w.position.y, win.size.x, win.position.y - w.position.y))
	var y := win.position.y + (cookie_pitch - cookie_slat)
	while y < win.end.y - 0.001:
		rects.append(Rect2(win.position.x, y, win.size.x, minf(cookie_slat, win.end.y - y)))
		y += cookie_pitch
	for r in rects:
		_cookie_slab(r, shift, mat)
	if cookie_mode == "stand":
		# The same wall carried down to the page.
		var low := shift.y + w.position.y
		_cookie_slab(Rect2(w.position.x, w.position.y - low, w.size.x, low), shift, mat)


func _cookie_slab(r: Rect2, shift: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = PopupCardMesh.slab(r.size.x, r.size.y, COOKIE_THICK, 0.0, Vector4(0, 0, 1, 1))
	mi.material_override = mat
	mi.position = Vector3(r.get_center().x, r.position.y, 0.0) + shift
	cookie.add_child(mi)


func _build_hint() -> void:
	_hint_layer = CanvasLayer.new()
	_hint_layer.layer = 10
	add_child(_hint_layer)
	var pill := PanelContainer.new()
	pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pill.offset_bottom = -10
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.08, 0.1, 0.62)
	box.set_corner_radius_all(14)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 5
	box.content_margin_bottom = 6
	pill.add_theme_stylebox_override("panel", box)
	_hint_layer.add_child(pill)
	_hint = Label.new()
	_hint.text = HINT
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	pill.add_child(_hint)


# --- The practical lights --------------------------------------------------


static func _col(v: Array) -> Color:
	return Color(float(v[0]), float(v[1]), float(v[2]))


## The pool under the lantern and the neon's red spill. The pool
## sits at the panes' centre, inside the lantern, and points at the pavement
## a little way from the lamp's base towards the doorway; its shadows leave
## the lamp's own card out. The spill stands off the blade's glass. Both are
## children of their cards' folds, so they move with them.
func _build_practicals() -> void:
	_face_mat.set_shader_parameter("emit_mask_a", MASK_WINDOW)
	_face_mat.set_shader_parameter("emit_mask_b", MASK_HALL)
	_lamp_mat.set_shader_parameter("emit_mask_a", MASK_PANES)
	_sign_mat.set_shader_parameter("emit_mask_a", MASK_TUBE)
	# The panes' centre on the lamp's card, in the card's metres.
	var o := PopupCardMesh.outline(_image(LAMP))
	var px_scale := LAMP_H / (float(o["hinge_y"]) - Rect2(o["crop"]).position.y)
	var m := _image(MASK_PANES)
	var sum := Vector2.ZERO
	var n := 0.0
	for y in range(0, m.get_height(), 2):
		for x in range(0, m.get_width(), 2):
			var w := m.get_pixel(x, y).r
			if w > 0.5:
				sum += Vector2(x, y) * w
				n += w
	var c := sum / maxf(n, 1.0)
	var at := Vector3((c.x - float(o["stem_x"])) * px_scale, (float(o["hinge_y"]) - c.y) * px_scale, THICK * 0.5)
	var hinge := _lamp_card.get_parent() as Node3D
	var root := hinge.get_parent() as Node3D
	var aim := root.to_local(lamp_pos.lerp(detective_pos, float(prac["pool_aim"])))
	pool = SpotLight3D.new()
	pool.name = "pool"
	pool.transform = Transform3D(Basis.looking_at(aim - at, Vector3(0, 0, 1)), at)
	pool.shadow_enabled = true
	pool.light_size = 0.0
	pool.light_specular = 0.0
	pool.shadow_caster_mask = 0xFFFFF & ~(1 << (LAMP_LAYER - 1))
	# Nor does it light the lamp's own card: the post stands dark against its
	# pool, as under a real lantern.
	pool.light_cull_mask = 0xFFFFF & ~(1 << (LAMP_LAYER - 1))
	pool.visible = false
	hinge.add_child(pool)
	# The spill: in front of the blade's glass (the blade's local -x runs out
	# from the wall, its +z faces the glass's side).
	var blade := _sign_mat_owner().get_parent().get_parent() as Node3D
	spill = OmniLight3D.new()
	spill.name = "spill"
	spill.shadow_enabled = false
	spill.light_specular = 0.0
	spill.visible = false
	blade.add_child(spill)
	_apply_practicals()


## A 32-bit integer hash: the "lowbias32" mixing function by Chris Wellons,
## released into the public domain (the same as the grain's in
## grade.gdshader). The products are split so no step overflows 64 bits.
static func _hash32(x: int) -> int:
	x &= 0xFFFFFFFF
	x ^= x >> 16
	x = _mul32(x, 0x7feb352d)
	x ^= x >> 15
	x = _mul32(x, 0x846ca68b)
	x ^= x >> 16
	return x


## a * c modulo 2^32, for a and c below 2^32.
static func _mul32(a: int, c: int) -> int:
	var lo := a * (c & 0xFFFF)
	var hi := ((a * (c >> 16)) & 0xFFFF) << 16
	return (lo + hi) & 0xFFFFFFFF


func _sign_mat_owner() -> MeshInstance3D:
	for c in _cards:
		if c.material_override == _sign_mat:
			return c
	return null


## Switches the practical lights on (their sequence starts again) or off
## (they fade out).
func practicals(on: bool) -> void:
	if on and not prac_on:
		prac_t = 0.0
	prac_on = on


## The practicals at their clock: the window, then the hallway, then the
## lamp with a stutter, then the neon buzzing on and flickering.
func practical_levels(t: float) -> Dictionary:
	var lamp := 0.0
	if t >= 1.4:
		var on := [[1.4, 1.5], [1.65, 1.75]]
		for r in on:
			if t >= r[0] and t < r[1]:
				lamp = 0.7
		if t >= 1.85:
			lamp = smoothstep(1.85, 2.4, t)
	var neon := 0.0
	if t >= 3.0:
		for r in [[3.0, 3.06], [3.2, 3.25]]:
			if t >= r[0] and t < r[1]:
				neon = 0.8
		if t >= 3.4:
			neon = smoothstep(3.4, 3.5, t) * _flicker(t)
	return {
		"window": smoothstep(0.0, 0.5, t),
		"hall": smoothstep(0.0, 0.5, t),
		"lamp": lamp,
		"neon": neon,
	}


## The neon's flicker: steady, with rare dips (one sixteenth of a second, on
## a fixed hash of the clock) and a stutter every 6.5 s.
func _flicker(t: float) -> float:
	var slot := int(floorf(t * 16.0))
	var h := float(_hash32(slot + 1)) / 4294967296.0
	var level := 0.3 if h < 0.025 else 1.0
	var b := fposmod(t - 5.0, 6.5)
	if b < 0.35 and t >= 5.0:
		level = 0.15 if int(floorf(b * 16.0)) % 2 == 0 else 1.0
	return level


func _apply_practicals() -> void:
	if pool == null:
		return
	var lv := practical_levels(prac_t)
	for k in lv:
		lv[k] = float(lv[k]) * prac_fade
	_face_mat.set_shader_parameter("emit_color_a", _col(prac["window_color"]))
	_face_mat.set_shader_parameter("emit_energy_a", float(prac["window_energy"]) * lv["window"])
	_face_mat.set_shader_parameter("emit_color_b", _col(prac["hall_color"]))
	_face_mat.set_shader_parameter("emit_energy_b", float(prac["hall_energy"]) * lv["hall"])
	_lamp_mat.set_shader_parameter("emit_color_a", _col(prac["panes_color"]))
	_lamp_mat.set_shader_parameter("emit_energy_a", float(prac["panes_energy"]) * lv["lamp"])
	_sign_mat.set_shader_parameter("emit_color_a", _col(prac["tube_color"]))
	_sign_mat.set_shader_parameter("emit_energy_a", float(prac["tube_energy"]) * lv["neon"])
	pool.light_color = _col(prac["pool_color"])
	pool.light_energy = float(prac["pool_energy"]) * lv["lamp"]
	pool.spot_range = float(prac["pool_range"])
	pool.spot_angle = float(prac["pool_angle"])
	pool.spot_attenuation = float(prac["pool_attenuation"])
	pool.visible = lv["lamp"] > 0.0
	spill.light_color = _col(prac["spill_color"])
	spill.light_energy = float(prac["spill_energy"]) * lv["neon"]
	spill.omni_range = float(prac["spill_range"])
	spill.omni_attenuation = float(prac["spill_attenuation"])
	spill.position = Vector3(-0.42, SIGN_H * float(prac["spill_height"]), float(prac["spill_out"]))
	spill.visible = lv["neon"] > 0.0
	# Glow above a high threshold, so only the emissive parts bloom; on with
	# the practicals.
	var e := rig.environment
	e.glow_enabled = prac_fade > 0.0
	e.glow_hdr_threshold = 1.0
	e.glow_hdr_scale = 2.0
	e.glow_intensity = float(prac["glow_intensity"]) * prac_fade
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
