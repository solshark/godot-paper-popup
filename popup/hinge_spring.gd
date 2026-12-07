class_name HingeSpring
extends RefCounted
## One fold's progress p (0 lies flat on the page, 1 stands upright), moved by
## a spring with four regimes: rise, latched at upright (a stiff, lossy
## quiver), fall (one small bounce on the page, then it sticks) and rest.
##
## Fixed step of 1/240 s, semi-implicit Euler, from an accumulator, so a run
## at any frame rate (and a movie-writer capture) gives the same p(t).
## The regimes and their numbers follow the papercraft skill's published motion
## values (github.com/xikhar/papercraft, MIT); no code was copied. See NOTICE.md.
## The linear air drag and the sign-function dry friction in the latched regime
## are this port's own.

const STEP := 1.0 / 240.0

enum State { REST, RISE, LATCHED, FALL }

## Time scale of the whole motion (1 is the default tempo).
var fs := 1.0
## Wobble: above 1 the quiver is looser and lasts longer.
var wob := 1.0
## Quiver frequency in Hz (4.5, varied by about 3 % per card).
var freq := 4.5

var p := 0.0
var v := 0.0
var state := State.REST

var _acc := 0.0
var _bounced := false
## A queued command: 1 rise, -1 fall, 0 none; and the time left before it.
var _queued := 0
var _wait := 0.0


## Starts rising after a delay in seconds (a stagger).
func rise(after := 0.0) -> void:
	_queued = 1
	_wait = after
	if after <= 0.0:
		_start()


## Starts falling after a delay in seconds.
func fall(after := 0.0) -> void:
	_queued = -1
	_wait = after
	if after <= 0.0:
		_start()


## Puts the fold flat (or upright) at rest, with nothing queued.
func reset(upright := false) -> void:
	p = 1.0 if upright else 0.0
	v = 0.0
	state = State.REST
	_queued = 0
	_acc = 0.0


func is_resting() -> bool:
	return state == State.REST and _queued == 0


## Advances by dt seconds in fixed steps.
func advance(dt: float) -> void:
	_acc += dt
	while _acc >= STEP:
		_acc -= STEP
		step()


## One fixed step.
func step() -> void:
	if _queued != 0:
		_wait -= STEP
		if _wait <= 0.0:
			_start()
	match state:
		State.RISE:
			var a := 62.0 * fs * fs * (1.0 - p) - 5.0 * fs * v
			v += a * STEP
			p += v * STEP
			if p >= 1.0:
				state = State.LATCHED
		State.LATCHED:
			var w := TAU * freq * fs
			var z := 0.04 / sqrt(wob)
			var drag := 3.5 * fs / sqrt(wob)
			var dry := 2.2 * fs
			var a := -w * w * (p - 1.0) - 2.0 * z * w * v - drag * v - dry * signf(v)
			v += a * STEP
			p += v * STEP
			if absf(p - 1.0) < 0.002 and absf(v) < 0.024:
				p = 1.0
				v = 0.0
				state = State.REST
		State.FALL:
			var a := -10.0 * fs * fs * p - 4.5 * fs * v - 5.0 * fs * fs
			v += a * STEP
			p += v * STEP
			if p <= 0.0:
				if _bounced:
					p = 0.0
					v = 0.0
					state = State.REST
				else:
					p = 0.0
					v = -v * 0.25
					_bounced = true


func _start() -> void:
	if _queued > 0:
		state = State.RISE
	elif _queued < 0:
		state = State.FALL
		_bounced = false
	_queued = 0
