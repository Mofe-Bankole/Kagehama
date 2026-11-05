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
	for sound: StringName in [&"deflect", &"block", &"hit", &"swing", &"warn", &"ring", &"release", &"choke"]:
		_stream(sound)
	spark(parent, Vector3(0, -50, 0), Color(1, 1, 1, 0.01), 1.0)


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
