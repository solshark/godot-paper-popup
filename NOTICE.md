# Notices and credits

## The papercraft skill (values and method, no code)

The hinge spring's regimes and numbers (`popup/hinge_spring.gd`), the paper
light's wrapped-Lambert term and warm shadow leak (`popup/shaders/paper_light.gdshaderinc`),
and the key, fill and sky light ratios of the paper preset follow the papercraft
agent skill by Shikhar:
https://github.com/xikhar/papercraft (MIT), read at commit `30e9aaf`.

No file from that repository is included. The GDScript and shaders here were
written for Godot from its published values and method; the spring's linear air
drag, its dry friction and its structure are this kit's own. The upstream licence
notice is reproduced below as a courtesy:

```text
MIT License

Copyright (c) 2026 Shikhar

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## The tilt-shift lens

`popup/shaders/tilt_shift.gdshader` was written by Black Meridian for its game
Little Village Seasons and is released here under this kit's MIT licence. Its
per-pixel rotation of the blur's taps uses interleaved gradient noise, after
Jorge Jimenez, "Next Generation Post Processing in Call of Duty: Advanced
Warfare" (SIGGRAPH 2014).

## Integer hash

The grain in `popup/shaders/grade.gdshader` and the flicker of the practical
lights in `demo/noir_spread.gd` use the "lowbias32" integer hash by Chris
Wellons (https://github.com/skeeto/hash-prospector,
https://nullprogram.com/blog/2018/07/31/), released into the public domain.

## Paper texture

`popup/textures/Paper005_1K-JPG_Color.jpg`: Created using Paper 005 from
ambientCG.com, licensed under the Creative Commons CC0 1.0 Universal License.
https://ambientcg.com/a/Paper005

## The demo's prints

The prints in `demo/prints/` are AI-generated with OpenAI image generation and
edited by Black Meridian. Their licence and how they were made: `LICENSE-prints.md`.

## Godot Engine

This project needs Godot Engine 4.7.2, which is not included. Godot Engine is
released under the MIT licence: https://godotengine.org/license
