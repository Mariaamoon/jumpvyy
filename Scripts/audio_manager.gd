extends Node

# Adjust these values in decibels to balance the game's sounds.
const MASTER_VOLUME_DB: float = 0.0
const SOUND_VOLUMES_DB: Dictionary = {
	"snare": -15.0,
	"hi_hat": -5.0,
	"kick": -5.0,
	"hit": -5.0,
}


func play_sound(stream: AudioStream, sound_name: String, quality: String = "perfect") -> void:
	if stream == null:
		return

	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = MASTER_VOLUME_DB + float(
		SOUND_VOLUMES_DB.get(sound_name, 0.0)
	)
	match quality:
		"good":
			player.pitch_scale = 0.96
		"bad":
			player.pitch_scale = 0.82
			player.volume_db -= 4.0
		"miss":
			player.pitch_scale = 0.68
			player.volume_db -= 9.0
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
