extends Node
## Every sound is made in code, so there are no audio files to license.

const RATE := 22050
const MUSIC_RATE := 11025 # low on purpose: warm, old-tape music
const VOICES := 14
# name: [seconds, start Hz, end Hz, noise amount, volume]
const RECIPES := {
	"ollie": [0.12, 320.0, 90.0, 0.6, 0.6],
	"land": [0.14, 120.0, 60.0, 0.75, 0.6],
	"flip": [0.16, 500.0, 900.0, 0.5, 0.25],
	"trick": [0.12, 520.0, 560.0, 0.0, 0.35],
	"bank": [0.5, 440.0, 880.0, 0.0, 0.45],
	"shoot": [0.06, 700.0, 300.0, 0.2, 0.12],
	"hit": [0.06, 220.0, 120.0, 0.7, 0.2],
	"kill": [0.16, 260.0, 70.0, 0.5, 0.35],
	"boom": [0.4, 110.0, 35.0, 0.6, 0.45],
	"hurt": [0.22, 200.0, 80.0, 0.4, 0.6],
	"bail": [0.5, 180.0, 40.0, 0.8, 0.7],
	"item": [0.5, 660.0, 1320.0, 0.0, 0.4],
	"level": [0.6, 392.0, 784.0, 0.0, 0.4],
	"boss": [1.2, 70.0, 45.0, 0.25, 0.7],
	"menu": [0.05, 600.0, 640.0, 0.0, 0.25],
	"skill": [0.3, 200.0, 800.0, 0.3, 0.45],
}

var clips := {}
var voices: Array = []
var next_voice := 0
var last_played := {}
var grind_loop: AudioStreamPlayer
var roll_loop: AudioStreamPlayer
var music: AudioStreamPlayer
var silent := DisplayServer.get_name() == "headless"
var task := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "Sfx"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	if silent:
		return
	for k in RECIPES:
		clips[k] = make(k)
	for i in VOICES:
		voices.append(player("Sfx"))
	grind_loop = player("Sfx")
	grind_loop.stream = noise_loop(0.55)
	roll_loop = player("Sfx")
	roll_loop.stream = noise_loop(0.06)
	for p in [grind_loop, roll_loop]:
		p.volume_db = -60
		p.play()
	music = player("Music")
	task = WorkerThreadPool.add_task(compose)

func _exit_tree() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)

func player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func play(clip: String, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if silent or now - last_played.get(clip, -1000) < 40:
		return
	last_played[clip] = now
	var v: AudioStreamPlayer = voices[next_voice]
	next_voice = (next_voice + 1) % VOICES
	v.stream = clips[clip]
	v.pitch_scale = pitch * randf_range(0.96, 1.04)
	v.play()

## Volumes follow the skater every frame. 0 is off, 1 is full.
func wheels(roll: float, grind: float) -> void:
	if silent:
		return
	roll_loop.volume_db = linear_to_db(maxf(0.001, roll * 0.5))
	roll_loop.pitch_scale = 0.7 + roll * 0.6
	grind_loop.volume_db = linear_to_db(maxf(0.001, grind * 0.3))

static func wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1, 1) * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

static func make(clip: String) -> AudioStreamWAV:
	var r: Array = RECIPES[clip]
	var n := int(r[0] * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += lerpf(r[1], r[2], t) / RATE
		var tone := sin(phase * TAU) * 0.7 + (absf(fmod(phase, 1.0) * 4 - 2) - 1) * 0.3
		out[i] = lerpf(tone, randf_range(-1, 1), r[3]) * r[4] * pow(1.0 - t, 2.0) * minf(1, i / 60.0)
	return wav(out, RATE, false)

static func noise_loop(bright: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(RATE)
	var low := 0.0
	for i in RATE:
		low = lerpf(low, randf_range(-1, 1), bright)
		out[i] = low * (1.0 if bright > 0.3 else 2.5)
	return wav(out, RATE, true)

## Eight slow bars: soft chords, round bass, brushed drums. Runs off the main thread.
func compose() -> void:
	var loop := wav(tune(), MUSIC_RATE, true)
	start_music.call_deferred(loop)

func start_music(loop: AudioStreamWAV) -> void:
	music.stream = loop
	music.volume_db = -8
	music.play()

static func tune() -> PackedFloat32Array:
	var beat := int(MUSIC_RATE * 60.0 / 88.0)
	var out := PackedFloat32Array()
	out.resize(beat * 32)
	# Semitones from A3: Am7, Fmaj7, Cmaj7, G6 and round again.
	var chords := [[0, 3, 7, 10], [-4, 0, 3, 7], [3, 7, 10, 14], [-2, 2, 5, 7]]
	var melody := [12, -99, 10, 7, -99, 10, 12, 15, -99, 14, 10, -99, 7, 5, 7, -99]
	for bar in 8:
		for note in chords[bar % 4]:
			add_note(out, bar * beat * 4, beat * 4, 220.0 * pow(2, note / 12.0), 0.055)
		for hit in [0, 6, 10]: # eighth notes
			add_note(out, bar * beat * 4 + hit * beat / 2, beat, 55.0 * pow(2, chords[bar % 4][0] / 12.0), 0.2)
		for b in 4:
			var at := (bar * 4 + b) * beat
			if b % 2 == 0:
				add_note(out, at, beat / 3, 52.0, 0.3)
			else:
				add_noise(out, at, beat / 3, 0.1)
			add_noise(out, at + beat / 2, beat / 8, 0.05)
	for i in 32:
		var m: int = melody[i % 16]
		if m > -99 and (i < 16 or i % 3 != 0):
			add_note(out, i * beat, beat, 220.0 * pow(2, m / 12.0), 0.07)
	return out

static func add_note(out: PackedFloat32Array, at: int, length: int, hz: float, vol: float) -> void:
	for i in mini(length, out.size() - at):
		var t := float(i) / length
		out[at + i] += sin(i * hz * TAU / MUSIC_RATE) * vol * minf(1, i / 80.0) * (1.0 - t)

static func add_noise(out: PackedFloat32Array, at: int, length: int, vol: float) -> void:
	for i in mini(length, out.size() - at):
		out[at + i] += randf_range(-1, 1) * vol * pow(1.0 - float(i) / length, 3)
