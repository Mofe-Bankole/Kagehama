class_name CombatFx
extends RefCounted
## Placeholder feedback with no asset files: sounds are synthesised once at
## first use, sparks are primitive meshes. Replace with real assets after M5.

const RATE := 22050

static var _streams: Dictionary = {}


static func play(parent: Node, sound: StringName, volume_db: float = 0.0,
		bus: StringName = &"SFX") -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = _stream(sound)
	player.volume_db = volume_db
	player.bus = bus
	player.pitch_scale = randf_range(0.95, 1.05)
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


## Spawns one invisible spark and synthesises all sounds so the first real
## impact doesn't hitch on shader compilation or audio generation.
static func prewarm(parent: Node) -> void:
	for sound: StringName in [&"deflect", &"block", &"hit", &"swing", &"warn", &"ring", &"release", &"choke",
			&"draw", &"sheathe", &"dagger", &"bow_draw", &"arrow", &"thrust_warn", &"toll", &"counter", &"heal", &"refill"]:
		_stream(sound)
	spark(parent, Vector3(0, -50, 0), Color(1, 1, 1, 0.01), 1.0)


## A crescent slash flash: a flat arc of ribbon in front of the fighter.
static func arc(parent: Node, xform: Transform3D, color: Color, radius: float, sweep_deg: float = 150.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 18
	for i in steps:
		var a0 := deg_to_rad(-sweep_deg * 0.5 + sweep_deg * i / steps)
		var a1 := deg_to_rad(-sweep_deg * 0.5 + sweep_deg * (i + 1) / steps)
		var w0 := 0.12 * sin(PI * float(i) / steps) + 0.01
		var w1 := 0.12 * sin(PI * float(i + 1) / steps) + 0.01
		var o0 := Vector3(sin(a0), 0, -cos(a0)) * radius
		var o1 := Vector3(sin(a1), 0, -cos(a1)) * radius
		var i0 := Vector3(sin(a0), 0, -cos(a0)) * (radius - w0)
		var i1 := Vector3(sin(a1), 0, -cos(a1)) * (radius - w1)
		for v in [o0, i0, o1, o1, i0, i1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_transform = xform
	var tween := mi.create_tween().set_parallel()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tween.tween_property(mi, "scale", Vector3.ONE * 1.12, 0.22)
	tween.chain().tween_callback(mi.queue_free)


static func spark(parent: Node, position: Vector3, color: Color, size: float) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.07 * size
	mesh.height = 0.14 * size
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = position
	var tween := mi.create_tween().set_parallel()
	tween.tween_property(mi, "scale", Vector3.ONE * 3.0, 0.18)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tween.chain().tween_callback(mi.queue_free)


static func _stream(sound: StringName) -> AudioStreamWAV:
	if not _streams.has(sound):
		_streams[sound] = _to_wav(_synth(sound))
	return _streams[sound]


static func _synth(sound: StringName) -> PackedFloat32Array:
	match sound:
		&"deflect":
			return _bell()
		&"block":
			return _thud()
		&"hit":
			return _flesh()
		&"swing":
			return _whoosh()
		&"warn":
			return _warn()
		&"ring":
			return _after_tone()
		&"release":
			return _release()
		&"choke":
			return _choke()
		&"draw":
			return _scrape(0.32, 900.0, 2600.0)
		&"sheathe":
			return _click()
		&"dagger":
			return _scrape(0.14, 1800.0, 3400.0)
		&"bow_draw":
			return _creak()
		&"arrow":
			return _thwip()
		&"thrust_warn":
			return _whistle()
		&"toll":
			return _great_bell()
		&"counter":
			return _counter()
		&"heal":
			return _heal_sound()
		&"refill":
			return _refill_sound()
	push_error("CombatFx: unknown sound %s" % sound)
	return PackedFloat32Array()


## Bright bell-like ping: inharmonic partials with fast-decaying highs.
static func _bell() -> PackedFloat32Array:
	var n := int(RATE * 0.9)
	var out := PackedFloat32Array()
	out.resize(n)
	var ratios := [1.0, 2.0, 2.76, 5.4, 8.93]
	var amps := [1.0, 0.6, 0.45, 0.25, 0.12]
	var decays := [3.0, 4.0, 6.0, 10.0, 16.0]
	var base := 1046.5
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in ratios.size():
			s += amps[k] * sin(TAU * base * ratios[k] * t) * exp(-decays[k] * t)
		if t < 0.004:
			s += randf_range(-1.0, 1.0) * 0.6
		out[i] = s * 0.3
	return out


## Dull thud: falling low sine plus muffled noise.
static func _thud() -> PackedFloat32Array:
	var n := int(RATE * 0.2)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * lerpf(150.0, 70.0, t / 0.2) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.08
		out[i] = (sin(phase) * exp(-22.0 * t) + lp * 2.5 * exp(-35.0 * t)) * 0.7
	return out


## Wet, short flesh hit: low-passed noise burst over a low knock.
static func _flesh() -> PackedFloat32Array:
	var n := int(RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.3
		out[i] = (lp * 1.6 * exp(-20.0 * t) + sin(TAU * 95.0 * t) * 0.5 * exp(-28.0 * t)) * 0.6
	return out


## Air swish for swings and dodges.
static func _whoosh() -> PackedFloat32Array:
	var dur := 0.2
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := randf_range(-1.0, 1.0)
		lp1 += (x - lp1) * 0.35
		lp2 += (x - lp2) * 0.05
		var env := pow(sin(PI * t / dur), 2.0)
		out[i] = (lp1 - lp2) * env * 0.5
	return out


## Low, dissonant warning for undeflectable attacks.
static func _warn() -> PackedFloat32Array:
	var dur := 0.4
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for f in [196.0, 207.6]:
			for h in 4:
				s += sin(TAU * f * (h + 1) * t) / (h + 1)
		var env := minf(t / 0.03, 1.0) * exp(-4.0 * t)
		out[i] = s * env * 0.18
	return out


## Yoin's after-tone: a soft, low bell with slow beating, decaying over 1.2 s.
static func _after_tone() -> PackedFloat32Array:
	var dur := 1.3
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := sin(TAU * 659.3 * t) + 0.6 * sin(TAU * 661.8 * t) \
				+ 0.35 * sin(TAU * 1318.5 * t) * exp(-3.0 * t) + 0.2 * sin(TAU * 1977.0 * t) * exp(-5.0 * t)
		var env := minf(t / 0.02, 1.0) * exp(-2.6 * t)
		out[i] = s * env * 0.22
	return out


## Resonance released into a strike: bright, rising chime.
static func _release() -> PackedFloat32Array:
	var n := int(RATE * 0.7)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := sin(TAU * 1318.5 * t) * exp(-5.0 * t) + 0.7 * sin(TAU * 1975.5 * t) * exp(-7.0 * t) \
				+ 0.5 * sin(TAU * 659.3 * t) * exp(-3.0 * t)
		if t < 0.006:
			s += randf_range(-1.0, 1.0) * 0.5
		out[i] = s * 0.3
	return out


## Ring cut off: a short, dead, muted click.
static func _choke() -> PackedFloat32Array:
	var n := int(RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.12
		out[i] = (lp * 2.0 * exp(-60.0 * t) + sin(TAU * 330.0 * t) * 0.4 * exp(-45.0 * t)) * 0.6
	return out


## Steel sliding on the koiguchi: band noise sweeping up.
static func _scrape(dur: float, f0: float, f1: float) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		phase += TAU * lerpf(f0, f1, u) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.5
		var env := sin(PI * u) * (0.6 + 0.4 * u)
		out[i] = (sin(phase) * 0.25 + lp * 0.35 * sin(phase * 0.5)) * env * 0.5
	return out


## Tsuba meeting the koiguchi.
static func _click() -> PackedFloat32Array:
	var n := int(RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = (sin(TAU * 2400.0 * t) * exp(-80.0 * t) + sin(TAU * 600.0 * t) * exp(-40.0 * t) * 0.5) * 0.45
	return out


## Bow limbs and string under load: slow low groan.
static func _creak() -> PackedFloat32Array:
	var dur := 0.7
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (90.0 + 25.0 * sin(t * 23.0)) / RATE
		var grain := 1.0 if fposmod(t * 37.0, 1.0) < 0.3 else 0.4
		out[i] = sin(phase) * grain * minf(t / 0.1, 1.0) * (1.0 - t / dur) * 0.35
	return out


## Release and flight.
static func _thwip() -> PackedFloat32Array:
	var n := int(RATE * 0.25)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.6
		out[i] = (sin(TAU * 140.0 * t) * exp(-30.0 * t) * 0.6 + lp * exp(-14.0 * t) * 0.5) * 0.6
	return out


## Thrust tell: a thin rising whistle, unlike the grab's low warning.
static func _whistle() -> PackedFloat32Array:
	var dur := 0.35
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * lerpf(1200.0, 2600.0, t / dur) / RATE
		out[i] = sin(phase) * sin(PI * t / dur) * 0.22
	return out


## The great bell: deep inharmonic partials, long decay.
static func _great_bell() -> PackedFloat32Array:
	var dur := 4.5
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var base := 98.0
	var ratios := [0.5, 1.0, 1.19, 1.5, 2.0, 2.52, 3.0, 4.07]
	var amps := [0.7, 1.0, 0.5, 0.45, 0.4, 0.25, 0.18, 0.1]
	var decays := [0.35, 0.55, 0.9, 0.8, 1.1, 1.6, 2.0, 3.0]
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in ratios.size():
			s += amps[k] * sin(TAU * base * ratios[k] * t + k) * exp(-decays[k] * t)
		s *= 1.0 + 0.15 * sin(TAU * 1.3 * t)  # slow beating
		if t < 0.01:
			s += randf_range(-1.0, 1.0) * 0.8
		out[i] = s * 0.22
	return out


## Step-In counter: a hard, bright double ring.
static func _counter() -> PackedFloat32Array:
	var a := _bell()
	var n := a.size()
	for i in n:
		var t := float(i) / RATE
		a[i] = a[i] * 1.1 + sin(TAU * 1568.0 * t) * exp(-6.0 * t) * 0.18
	return a


## Drinking: two soft gurgles, then a warm low chime.
static func _heal_sound() -> PackedFloat32Array:
	var dur := 1.1
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.06
		var gurgle := 0.0
		for g: float in [0.0, 0.16]:
			var u := t - g
			if u > 0.0 and u < 0.14:
				gurgle += lp * 3.0 * sin(PI * u / 0.14) * (1.0 + sin(TAU * 18.0 * u))
		var chime := 0.0
		if t > 0.3:
			var u := t - 0.3
			chime = (sin(TAU * 523.3 * u) + 0.5 * sin(TAU * 784.0 * u) + 0.25 * sin(TAU * 1046.5 * u)) * exp(-2.6 * u)
		out[i] = (gurgle * 0.35 + chime * 0.22)
	return out


## The gourd filled at a shrine: a low, quiet two-note chime.
static func _refill_sound() -> PackedFloat32Array:
	var n := int(RATE * 1.2)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := sin(TAU * 392.0 * t) * exp(-2.5 * t)
		if t > 0.18:
			s += sin(TAU * 587.3 * (t - 0.18)) * exp(-2.5 * (t - 0.18))
		out[i] = s * 0.2
	return out


## Warm motes rising around a body (healing).
static func motes(parent: Node, at: Vector3) -> void:
	for i in 10:
		var mesh := SphereMesh.new()
		mesh.radius = 0.025
		mesh.height = 0.05
		mesh.radial_segments = 6
		mesh.rings = 3
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.82, 0.55, 0.9)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		var a := TAU * i / 10.0
		mi.global_position = at + Vector3(cos(a) * 0.35, randf_range(0.3, 1.2), sin(a) * 0.35)
		var tween := mi.create_tween().set_parallel()
		tween.tween_property(mi, "global_position:y", mi.global_position.y + randf_range(0.5, 0.9), 1.1)
		tween.tween_property(mat, "albedo_color:a", 0.0, 1.1).set_delay(0.2)
		tween.chain().tween_callback(mi.queue_free)


## Seamless wind loop for the menu: two layers of filtered noise with a
## slow swell (loop points are matched by cross-fading the ends).
static func wind_loop() -> AudioStreamWAV:
	var dur := 6.0
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := randf_range(-1.0, 1.0)
		lp1 += (x - lp1) * 0.02
		lp2 += (x - lp2) * 0.004
		var swell := 0.55 + 0.45 * sin(TAU * t / dur)
		out[i] = (lp1 * 1.6 + lp2 * 4.0) * swell * 0.5
	var fade := int(RATE * 0.5)
	for i in fade:
		var a := float(i) / fade
		out[i] = out[i] * a + out[n - fade + i] * (1.0 - a)
	var wav := _to_wav(out.slice(0, n - fade))
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n - fade
	return wav


## Seamless music loop: low drone, optionally with a taiko pulse.
static func drone_loop(taiko: bool) -> AudioStreamWAV:
	var dur := 4.0
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		# Integer cycles over 4 s keep the loop seamless (55, 82.5, 110 Hz).
		var s := sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 82.5 * t) * 0.25 + sin(TAU * 110.0 * t) * 0.12
		s *= 0.75 + 0.25 * sin(TAU * 0.25 * t)
		if taiko:
			var beat := fposmod(t, 1.0)
			var beat2 := fposmod(t - 0.375, 1.0)
			s += sin(TAU * 62.0 * beat) * exp(-9.0 * beat) * 1.4
			s += sin(TAU * 74.0 * beat2) * exp(-12.0 * beat2) * 0.8
		out[i] = s * 0.22
	var wav := _to_wav(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
