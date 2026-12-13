extends Node
## 音频管理：统一加载并播放音效，避免各场景重复 preload

const SFX := {
	"click": "res://assets/audio/click.ogg",
	"hit": "res://assets/audio/hit.ogg",
	"sweep": "res://assets/audio/sweep.ogg",
	"hurt": "res://assets/audio/player_hurt.ogg",
	"zombie_hurt": "res://assets/audio/zombie_hurt.ogg",
	"zombie_death": "res://assets/audio/zombie_death.ogg",
	"chest": "res://assets/audio/chest_open.ogg",
	"potion": "res://assets/audio/potion.ogg",
	"levelup": "res://assets/audio/levelup.ogg",
	"freeze": "res://assets/audio/freeze.ogg",
	"explode": "res://assets/audio/explode.ogg",
	"creeper_fuse": "res://assets/audio/creeper_fuse.ogg",
	"enderman_teleport": "res://assets/audio/enderman_teleport.ogg",
	"enderman_hurt": "res://assets/audio/enderman_hurt.ogg",
	"witch_death": "res://assets/audio/witch_death.ogg",
	"skeleton_hurt": "res://assets/audio/skeleton_hurt.ogg",
	"wither_spawn": "res://assets/audio/wither_spawn.ogg",
	"throw": "res://assets/audio/throw.ogg",
	"use_totem": "res://assets/audio/use_totem.ogg",
	"wood_break": "res://assets/audio/wood_break.ogg",
	"orb": "res://assets/audio/orb.ogg",
}

const CHANNELS := 8

var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _cursor := 0


func _ready() -> void:
	for i in CHANNELS:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)


func play(id: String, volume_db := -6.0, pitch := 1.0) -> void:
	if not _cache.has(id):
		var path := str(SFX.get(id, ""))
		if path == "" or not ResourceLoader.exists(path):
			return
		_cache[id] = load(path) as AudioStream
	var stream: AudioStream = _cache[id]
	if stream == null:
		return
	var player := _players[_cursor]
	_cursor = (_cursor + 1) % CHANNELS
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
