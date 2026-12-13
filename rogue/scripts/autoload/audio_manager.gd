extends Node
## 全局并发音效与连续背景音乐管理器（Autoload 单例）
## 维护 Master / BGM / SFX 三条音频总线；进入肉鸽模式后首播 aria_math，之后无连重随机轮播其他 BGM

signal bgm_changed(track_key: String)

const POOL_SIZE: int = 14
const AUDIO_BASE_PATH: String = "res://assets/audio/"
const BGM_BASE_PATH: String = "res://assets/audio/bgm/"
const BGM_BASE_DB: float = -4.0

const FIRST_BGM_KEY: String = "aria_math"
## 肉鸽模式的 BGM 不再随 autoload 启动自动播放：避免在 SCP 收容模式里串音。
## 进入肉鸽主菜单时调用 activate() 开始播放，返回收容模式时调用 deactivate() 停止。
const AUTOPLAY_BGM_ON_BOOT: bool = false
const RANDOM_BGM_KEYS: Array[String] = [
	"biome_fest",
	"blind_spots",
	"dreiton",
	"haunt_muskie",
	"taswell",
]

const BGM_TITLES: Dictionary = {
	"aria_math": "Aria Math",
	"biome_fest": "Biome Fest",
	"blind_spots": "Blind Spots",
	"dreiton": "Dreiton",
	"haunt_muskie": "Haunt Muskie",
	"taswell": "Taswell",
}

const SOUND_KEYS: Array[String] = [
	"bow", "hit", "sweep", "fireball", "potion",
	"zombie_hurt", "zombie_death", "skeleton_hurt", "spider_hurt",
	"creeper_fuse", "explode", "orb", "levelup", "player_hurt", "click",
	"chest_open", "twinkle", "freeze", "use_totem", "throw",
	"wither_spawn", "wither_shoot", "wither_death", "wood_break",
	"crossbow_shoot", "anvil_buy",
	"enderman_teleport", "enderman_hurt", "enderman_death",
	"iron_golem_hurt", "iron_golem_death", "witch_drink", "witch_death",
	"trident_throw", "trident_pierce", "trident_thunder", "spear_attack", "spear_lunge",
	"shield_block", "mace_smash", "sonic_boom", "dragon_breath"
]

const MIN_INTERVALS_MS: Dictionary = {
	"orb": 45,
	"hit": 55,
	"zombie_hurt": 80,
	"zombie_death": 90,
	"skeleton_hurt": 80,
	"spider_hurt": 80,
	"bow": 70,
	"sweep": 120,
	"fireball": 90,
	"potion": 120,
	"explode": 100,
	"creeper_fuse": 220,
	"trident_throw": 75,
	"trident_pierce": 65,
	"trident_thunder": 85,
	"spear_attack": 70,
	"spear_lunge": 110,
	"shield_block": 120,
	"mace_smash": 110,
	"sonic_boom": 140,
	"dragon_breath": 140
}

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _last_play_ms: Dictionary = {}
var _active_by_key: Dictionary = {}
var _bgm_player: AudioStreamPlayer = null
var _current_bgm_key: String = ""
var _active: bool = false  # 是否处于肉鸽模式（决定是否接管 Master 总线音量与 BGM）


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio_buses()
	_preload_streams()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "BGM"
	_bgm_player.volume_db = BGM_BASE_DB
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	RogueState.audio_settings_changed.connect(_on_audio_settings_changed)
	_apply_audio_settings(false)
	if AUTOPLAY_BGM_ON_BOOT:
		_start_initial_bgm()


## 进入肉鸽模式时调用：接管 Master 总线音量并开始 BGM 轮播
func activate() -> void:
	_active = true
	_apply_audio_settings(true)
	if _bgm_player == null:
		return
	if _bgm_player.playing:
		return
	_start_initial_bgm()


## 离开肉鸽模式（返回 SCP 收容模式）时调用：停止 BGM 并把 Master 音量还给收容模式
func deactivate() -> void:
	_active = false
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
		_current_bgm_key = ""
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, false)
		AudioServer.set_bus_volume_db(master_idx, 0.0)


func _exit_tree() -> void:
	if _bgm_player != null and is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
		remove_child(_bgm_player)
		_bgm_player.free()
		_bgm_player = null
	for p: AudioStreamPlayer in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
			remove_child(p)
			p.free()
	_players.clear()
	_active_by_key.clear()
	_streams.clear()


func _setup_audio_buses() -> void:
	for bus_name: String in ["BGM", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _apply_audio_settings(include_master: bool = true) -> void:
	# Master 总线由《SCP：像素收容》共用：只有在肉鸽模式内才允许改动，避免两套音量设置互相覆盖
	if include_master:
		_apply_bus_volume("Master", RogueState.get_audio_volume("master"))
	_apply_bus_volume("BGM", RogueState.get_audio_volume("bgm"))
	_apply_bus_volume("SFX", RogueState.get_audio_volume("sfx"))


func _on_audio_settings_changed() -> void:
	_apply_audio_settings(_active)


func _apply_bus_volume(bus_name: String, ratio: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var muted: bool = ratio <= 0.001
	AudioServer.set_bus_mute(idx, muted)
	if not muted:
		AudioServer.set_bus_volume_db(idx, linear_to_db(ratio))


func _start_initial_bgm() -> void:
	if not _play_bgm_track(FIRST_BGM_KEY):
		var first_fallback: String = _pick_next_random_bgm()
		_play_bgm_track(first_fallback)


func _on_bgm_finished() -> void:
	var next_key: String = _pick_next_random_bgm()
	_play_bgm_track(next_key)


func _pick_next_random_bgm() -> String:
	var candidates: Array[String] = []
	for key: String in RANDOM_BGM_KEYS:
		if key != _current_bgm_key and ResourceLoader.exists(BGM_BASE_PATH + key + ".ogg"):
			candidates.append(key)
	if candidates.is_empty():
		for key: String in RANDOM_BGM_KEYS:
			if ResourceLoader.exists(BGM_BASE_PATH + key + ".ogg"):
				candidates.append(key)
	if candidates.is_empty():
		return ""
	return candidates[randi() % candidates.size()]


func _play_bgm_track(track_key: String) -> bool:
	if track_key == "" or _bgm_player == null:
		return false
	var path: String = BGM_BASE_PATH + track_key + ".ogg"
	if not ResourceLoader.exists(path):
		return false
	var stream: AudioStream = load(path)
	if stream == null:
		return false
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	_current_bgm_key = track_key
	_bgm_player.stream = stream
	_bgm_player.play()
	bgm_changed.emit(_current_bgm_key)
	return true


func get_current_bgm_key() -> String:
	return _current_bgm_key


func get_current_bgm_title() -> String:
	if _current_bgm_key == "":
		return "未播放"
	return str(BGM_TITLES.get(_current_bgm_key, _current_bgm_key))


func _preload_streams() -> void:
	for key in SOUND_KEYS:
		for ext: String in [".ogg", ".wav"]:
			var path: String = AUDIO_BASE_PATH + key + ext
			if ResourceLoader.exists(path):
				_streams[key] = load(path)
				break


func play(key: String, volume_db: float = -6.0, pitch_scale: float = 1.0, pitch_jitter: float = 0.08) -> void:
	if not _streams.has(key):
		return

	var now := Time.get_ticks_msec()
	var cooldown: int = MIN_INTERVALS_MS.get(key, 30)
	var last: int = _last_play_ms.get(key, 0)
	if now - last < cooldown:
		return
	_last_play_ms[key] = now

	var player := _pick_player()
	player.stream = _streams[key]
	player.volume_db = volume_db
	if pitch_jitter > 0.0:
		player.pitch_scale = pitch_scale + randf_range(-pitch_jitter, pitch_jitter)
	else:
		player.pitch_scale = pitch_scale
	player.play()
	_active_by_key[key] = player


func stop_key(key: String) -> void:
	if _active_by_key.has(key):
		var p: AudioStreamPlayer = _active_by_key[key] as AudioStreamPlayer
		if is_instance_valid(p) and p.playing and p.stream == _streams.get(key):
			p.stop()
		_active_by_key.erase(key)


func _pick_player() -> AudioStreamPlayer:
	# 优先找空闲播放器，否则轮转覆盖最旧声道
	for p in _players:
		if not p.playing:
			return p
	var chosen := _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	return chosen
