# Paper Pop-up for Godot

A pop-up book look for Godot 4.7: printed cards cut from images, folding up from a printed page on springs, under a matte paper light and a tilt-shift lens.

The demo is a city street corner at midnight. It switches between a warm paper light and noir: same rig, different light.

## The four things that make the look

1. **The prints.** Flat-lit drawings, one hand, no painted light or shadow. The light comes from the scene, not the drawing.
2. **The card.** Each print is cut along its outline into a card of real thickness: a dark cut line, a pale lit edge on the side facing the light, a side band in a darker tone of the print, a plain card back, and paper fibre over everything.
3. **The paper light.** One low key light with soft shadows. A shadow never falls to black; it falls to a warm leak, as light bounced inside a paper diorama does. Contact shadows sit where each card meets the page.
4. **The camera.** Pitched down about 42 degrees with a narrow lens, a tilt-shift blur that makes the scene read as a small physical model, and a grade with grain and a vignette.

## Run the demo

Open this folder in **Godot 4.7.2** and press F5. The first import takes a few seconds.

| Key | What it does |
|---|---|
| N | Switches between the paper light and noir (a 3 s blend) |
| P | Switches the practical lights on and off: the window, the hallway, the street lamp and its pool, the neon and its red spill |
| Space | Folds everything down, or up again |
| R | Starts again from flat and folds up |
| L | Steps through the layer steps (see below), then back to the finished frame |
| H | Hides the key hint |
| Esc | Quits |

- **Forward+ only.** The look needs soft directional shadows, the depth texture and MSAA. There is no web build, because Godot's web export uses the Compatibility renderer. The Mobile renderer and phones are untested.
- **Played in the editor.** The project ships no export presets, and exported builds are untested.

## What is in the box

- `popup/`: the look's core. Copy this folder into any project.
  - `card_mesh.gd` (`PopupCardMesh`): cuts a card mesh from a print's alpha, or builds a flat slab for the face of a box.
  - `hinge_spring.gd` (`HingeSpring`): one fold's motion. It rises, overshoots and quivers when it latches upright, and falls with one small bounce. Fixed steps of 1/240 s, so it moves the same at any frame rate.
  - `popup_rig.gd` (`PopupRig`): the camera, key and fill lights, environment, lens and grade, with `card_material()` and `page_material()`.
  - `shaders/`: the card, the page, the shared paper light, the tilt-shift lens and the grade.
  - `textures/`: the paper fibre (ambientCG Paper005, CC0).
- `demo/`: the noir spread.
  - `noir_spread.gd` and `noir_demo.tscn`: the scene, built in code.
  - `presets/`: `paper.json`, `noir.json` and `practicals.json`, the values the demo uses.
  - `layers.json`: the layer steps.
  - `prints/`, `masks/`, `prompts/`: the eight prints, the four glow masks and the prompts the prints were generated from.

## Use the core in your own project

1. Copy `popup/` into your project.
2. Set the renderer to **Forward+**, **3D MSAA** to 4x (`rendering/anti_aliasing/quality/msaa_3d`), and the **directional shadow size** to 8192 (`rendering/lights_and_shadows/directional_shadow/size`). The rig sets the soft shadow filter itself.
3. Make a rig, cut a card and fold it:

```gdscript
extends Node3D

const PRINT := preload("res://my_prints/tree.png")

var spring := HingeSpring.new()
var hinge := Node3D.new()


func _ready() -> void:
	var rig := PopupRig.new()
	rig.target = Vector3(0.0, 1.0, 0.0)
	add_child(rig)
	rig.camera.make_current()

	var page := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	page.mesh = plane
	page.material_override = rig.page_material()
	add_child(page)

	var image := PRINT.get_image()
	if image.is_compressed():
		image.decompress()
	var outline := PopupCardMesh.outline(image)
	var card := MeshInstance3D.new()
	card.mesh = PopupCardMesh.build(outline, 2.0, 0.045, 0.0)  # 2 m tall, 4.5 cm thick
	card.material_override = rig.card_material(PRINT)
	card.set_instance_shader_parameter("uv_clip", PopupCardMesh.uv_clip(outline))
	hinge.position.y = 0.002  # just above the page
	hinge.add_child(card)
	add_child(hinge)
	spring.rise(0.5)


func _process(delta: float) -> void:
	spring.advance(delta)
	# p = 0 lies flat on the page (face up, away from the camera); p = 1 stands upright.
	hinge.rotation.x = -(1.0 - spring.p) * PI * 0.5
```

The demo's `noir_spread.gd` shows the rest: folds that turn about the card's front or back edge so nothing passes through the page, box folds built from slabs, contact shadows passed to the page, and the light presets blended with `PopupRig.configure()`.

## Use your own drawing

1. Draw on white paper under flat, even light: no painted shadows, highlights or glow. Avoid lettering; the look reads best without it. Fill the shape in, or draw its outline and close it: where two lines should meet, let them meet. Lines inside the outline can be as thin as you like; they print on the card.
2. Scan it, or photograph it flat and square.
3. Make **only the white outside the drawing** transparent. The white inside the outline stays: it is the card your lines print on. In GIMP, for example: Layer > Transparency > Add Alpha Channel; select the white round the drawing with the Fuzzy Select tool (hold Shift to add any other outside areas); Edit > Clear; then export as PNG. If the selection runs into the drawing, the outline has a gap: close it with a stroke and select again. Check that the edge is clean and that no pale halo is left round the shape (raise the tool's threshold if one is). Avoid Colors > Color to Alpha here: it also clears the white inside the drawing, which the card needs.
4. Keep it **one connected shape**, without holes, and with no very thin parts: the cutter keeps only the largest outline it finds, and cuts no holes. A line drawn one stroke wide on its own, such as a lamp's pull cord, becomes a thin strip of card.
5. Put it in your project and cut it as above (or add a `_build_card(...)` line in the demo).

The format:

- PNG, 8 bits a channel. Cut-outs are RGBA with a clean alpha. Box faces and the page are RGB.
- The demo's prints are 1024 x 1536 or 1536 x 1024, and the street is laid at 140 px a metre.
- **Glow masks:** an 8-bit greyscale PNG at the print's size, white where it glows. The card shader reads the red channel. Each card takes up to two masks, as `emit_mask_a` and `emit_mask_b`, each with `emit_color_*` and `emit_energy_*`. With energy 0 (the default) a card renders without glow.
- **Box faces** (a building) are `PopupCardMesh.slab(...)` with their bands mapped so neighbouring faces meet at the corners; see `_build_block()` in the demo.

## The lights

- **Two presets.** `presets/paper.json` is the warm paper light and `presets/noir.json` the noir light. N blends every value between them over 3 s. Numbers and colours are interpolated, the key's angles go the short way round, and the tonemapper switches half way.
- **The cookie.** The blind stripes on the facade come from a card wall with slotted windows, standing off frame on the noir key's path. It is scenery, not a setting, and it stands under both lights.
- **The practical lights.** P starts their sequence on one clock: the window and hallway, then the lamp with a stutter, then the neon buzzing on. The neon then flickers with rare short dips and a stutter every 6.5 s. Their values are in `presets/practicals.json`. Glow comes on with them, above a threshold that only their emissive parts pass.
- **Design notes:**
  - The noir key is hard (0.02 degrees), so the stripes stay sharp at the cookie's distance; softer settings smeared the slats.
  - The noir contrast is held at 1.2. Godot's contrast pivots on mid grey, and more of it clipped the darks to black and saturated their cool tint.
  - The lamp post is left out of its own pool's light and shadow, so it stands dark against the pool, as under a real lantern.
  - The detective's pale rim is lower than the other cards' under noir, so his outline does not read as a sticker.

## The layer steps

L steps through how the frame is built up, as listed in `layers.json`:

| Step | What it shows |
|---|---|
| L1 | Plain cards under flat light, no lens, no grade |
| L2 | The prints |
| L3 | The key light alone |
| L4 | The full light |
| L5 | With the lens |
| L6 | With the grade (the finished look under the light in use) |
| prints_off | The finished frame with the prints off |

Each step starts from the finished frame. With the practical lights on, their glowing parts (the window, the hallway, the lamp's panes, the neon tube) are part of the prints, so they go dark in L1 and prints_off; the pool and the red spill are lights and stay.

## Limits

- Forward+ only, played in the editor; untested on mobile and in exported builds.
- The heaviest settings are the 8192 directional shadow map, the practical lights' shadowed spot light, and glow. To lighten the load, lower the shadow map size or switch the practicals off.
- The demo's prints are 1024 to 1536 px; much larger prints make the cutting slower at start-up.

## Support and versions

Provided as is. Bug reports are welcome as issues, with no promise of an answer. Pull requests are reviewed at the studio's pace. Versions are listed in `CHANGELOG.md`.

## Links

- **The dev-log:** the studio's YouTube channel, https://www.youtube.com/@blackmeridian.online
- **Where this look began:** dev-log episode 2, https://youtu.be/hYRpuDNWr6Y
- **This kit:** dev-log episode 3, https://youtu.be/u2N3QJQ6_eg
- **Little Village Seasons,** the game the tilt-shift lens was written for (free; iPhone, iPad and Mac): https://apps.apple.com/app/apple-store/id6823715662?pt=129619362&ct=gh-popup-kit&mt=8
- **Stillflame: Tower Defense** (free to start, with in-app purchases; iPhone, iPad and Mac): https://apps.apple.com/app/apple-store/id6839633523?pt=129619362&ct=gh-popup-kit&mt=8
- **Black Meridian:** https://blackmeridian.online

## Credits and licences

- Code: MIT (`LICENSE`).
- Demo prints, masks and prompts: CC0 1.0 (`LICENSE-prints.md`). The prints are
  AI-generated with OpenAI image generation and edited by Black Meridian.
- Hinge spring values, paper light method and light ratios after the papercraft
  skill by Shikhar (MIT); no code copied. Paper texture: ambientCG, CC0.
  Details: `NOTICE.md`.
- Needs Godot Engine 4.7.2 (MIT), not included.
