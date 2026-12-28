extends Node

enum Cue { SEEKER, RAIL, SLASH, HIT, BREAK, HURT, XP, LEVEL, DASH, ALERT }
# Start Hz, end Hz, length, noise mix, gain.
const PATCHES := [
	[940,340,0.085,0.04,0.10], [680,57,0.21,0.21,0.23],
	[350,80,0.19,0.94,0.32], [270,90,0.07,0.45,0.21],
	[470,62,0.15,0.62,0.28], [160,37,0.32,0.31,0.35],
	[780,1250,0.09,0.02,0.09], [380,1170,0.42,0.01,0.17],
	[550,85,0.16,0.82,0.24], [410,880,0.25,0.05,0.12],
]
const RATE := 22050
var voices: Array[AudioStreamPlayer] = []
static var muted := false

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 86
	for i in PATCHES.size():
		var patch: Array = PATCHES[i]
		var voice := AudioStreamPlayer.new()
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = RATE
		var frames := int(RATE*patch[2])
		var data := PackedByteArray()
		data.resize(frames*2)
		var phase := 0.0
		var noise := 0.0
		for j in frames:
			var t := float(j)/frames
			phase += TAU*lerpf(patch[0],patch[1],1-pow(1-t,3))/RATE
			noise = lerpf(noise,rng.randf_range(-1,1),0.22 if i==Cue.SLASH else 0.68)
			var env := minf(1,t*45)*pow(1-t,2)
			if i == Cue.SLASH:
				env = sin(PI*t)
			var sample := lerpf(sin(phase),noise,patch[3])*env
			data.encode_s16(j*2,int(32767*patch[4]*sample))
		clip.data = data
		voice.stream = clip
		add_child(voice)
		voices.append(voice)

func play(id: int) -> void:
	if DisplayServer.get_name() != "headless" and not muted and not voices[id].playing:
		voices[id].play()

func toggle() -> void:
	muted = not muted
	for voice in voices:
		voice.stop()
