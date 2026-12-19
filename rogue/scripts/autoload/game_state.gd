extends Node
## 全局游戏状态、局外持久化存档与信号总线（Autoload 单例）

signal hp_changed(current_hp: int, max_hp: int)
signal xp_changed(current_xp: int, xp_to_next: int, level: int)
signal stats_changed()
signal weapons_changed()
signal inventory_changed()
signal level_up_requested(options: Array)
signal chest_opened(rewards: Array)
signal upgrade_applied(upgrade_id: String)
signal game_finished(victory: bool)
signal trigger_camera_shake(intensity: float)
signal enemy_freeze_changed(remaining: float)
signal totem_activated(revive_hp: int)
signal boss_spawned(boss_node: Node)
signal boss_hp_changed(current_hp: int, max_hp: int)
signal spawn_floating_text(world_pos: Vector2, text: String, color: Color)
signal spawn_floating_notice(world_pos: Vector2, text: String, color: Color, icon_path: String)
signal diamonds_changed(total_diamonds: int)
signal meta_changed()
signal game_mode_changed(mode: String)
signal poison_changed(remaining: float)
signal audio_settings_changed()
signal unlocks_changed()

const SAVE_PATH: String = "user://save_data.json"
const MAX_WEAPON_SLOTS: int = 5
const MAX_PASSIVE_SLOTS: int = 5
const LEVELUP_EVOLUTION_CHANCE: float = 0.18
const TOTEM_REVIVE_RATIOS: Array[float] = [0.20, 0.28, 0.35, 0.42, 0.50]
const SHIELD_COOLDOWN: float = 3.0
const SHIELD_ARC_DEGREES: Array[float] = [100.0, 120.0, 140.0, 160.0, 180.0]
const SHIELD_KNOCKBACKS: Array[float] = [110.0, 125.0, 140.0, 158.0, 178.0]

const NORMAL_ELITE_DIAMONDS: int = 2
const FAST_ELITE_DIAMONDS: int = 1
const NORMAL_VICTORY_DIAMONDS: int = 5
const FAST_VICTORY_DIAMONDS: int = 3
const MENDING_XP_STEP: int = 100
const HIGH_LEVEL_XP_THRESHOLD: int = 50
const HIGH_LEVEL_XP_SCALE: float = 0.20
const PASSIVE_STEP_BONUSES_10_30: Array[float] = [0.0, 0.10, 0.15, 0.20, 0.25, 0.30]
const MAP_HALF_TILES: int = 64  # 128x128 地图半边格数（坐标 [-64, 63]）
const TILE_SIZE: int = 16
const MAP_HALF_PX: float = float(MAP_HALF_TILES * TILE_SIZE)  # 1024.0 px
const ARENA_PLAYABLE_BOUND: float = MAP_HALF_PX - 48.0  # 扣除2格围墙+安全距离 -> 976.0 px

const ENCHANT_DEFS: Dictionary = {
	"fire_aspect": {
		"id": "fire_aspect",
		"name": "火焰附加",
		"short": "火",
		"targets": ["sword", "axe", "spear"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(1.0, 0.55, 0.22),
		"desc": "斩击、飞斧与长矛附着烈焰，点燃命中敌人（3 秒持续灼烧）"
	},
	"efficiency": {
		"id": "efficiency",
		"name": "效率",
		"short": "效",
		"targets": ["sword", "axe"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(0.50, 0.88, 1.0),
		"desc": "大幅缩短该武器的挥砍/投掷冷却时间（冷却 -28%）"
	},
	"sweeping": {
		"id": "sweeping",
		"name": "横扫之刃",
		"short": "扫",
		"targets": ["sword"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(0.80, 0.88, 1.0),
		"desc": "剑气扇面大幅拓宽，攻击半径提升 35%"
	},
	"knockback": {
		"id": "knockback",
		"name": "击退",
		"short": "击",
		"targets": ["axe", "spear"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(0.95, 0.80, 0.42),
		"desc": "斧头劈砍与长矛突刺大幅击退前方尸潮（击退 ×2.1）"
	},
	"lunge": {
		"id": "lunge",
		"name": "突进",
		"short": "突",
		"targets": ["spear"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/feather.png",
		"color": Color(0.35, 0.96, 0.78),
		"desc": "双击方向键发动长矛冲锋时突进距离提升 65%，并强化穿刺波幅"
	},
	"flame": {
		"id": "flame",
		"name": "火矢",
		"short": "火",
		"targets": ["ranged_bow"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(1.0, 0.46, 0.20),
		"desc": "射出的弓箭裹挟烈焰，命中后点燃敌人 3 秒"
	},
	"quick_charge": {
		"id": "quick_charge",
		"name": "快速装填",
		"short": "快",
		"targets": ["ranged_crossbow"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(0.76, 0.56, 1.0),
		"desc": "大幅加速重弩拉弦装填节奏（冷却 -35%）"
	},
	"proj_prot": {
		"id": "proj_prot",
		"name": "弹射物保护",
		"short": "弹",
		"targets": ["armor"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(0.45, 0.84, 1.0),
		"desc": "完全无效来自骨骼箭与凋灵骷髅头的直击弹射物伤害与击退，并提速 15% 持续 1.5 秒"
	},
	"blast_prot": {
		"id": "blast_prot",
		"name": "爆炸保护",
		"short": "爆",
		"targets": ["armor"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(1.0, 0.72, 0.34),
		"desc": "完全无效来自苦力怕、女巫药水与凋灵紫圈的爆炸伤害与击飞，并免疫女巫药水中毒"
	},
	"mending": {
		"id": "mending",
		"name": "经验修补",
		"short": "修",
		"targets": ["armor"],
		"icon": "res://assets/textures/items/book_enchanted.png",
		"badge_icon": "res://assets/textures/items/lapis_lazuli.png",
		"color": Color(0.98, 0.86, 0.25),
		"desc": "吸收经验为角色修补生命（每 100 经验回复 1 点生命，即半颗红心，至生命上限）"
	}
}

const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_ENEMY: int = 4
const LAYER_PLAYER_PROJECTILE: int = 8
const LAYER_PICKUP: int = 16
const LAYER_ENEMY_PROJECTILE: int = 32

const NORMAL_DURATION: float = 1200.0
const FAST_DURATION: float = 600.0

const CHARACTER_DEFS: Dictionary = {
	"steve": {
		"id": "steve",
		"name": "Steve",
		"title": "剑士",
		"sheet": "res://assets/textures/entities/steve_sheet.png",
		"starter_weapon": "sword",
		"base_hp": 20,
		"base_speed_mult": 1.00,
		"base_pickup_mult": 1.25,
		"speed_text": "100%（标准）",
		"pickup_text": "125%（+25% 扩大）",
		"desc": "吃经验与补给极其轻松，适合近战硬刚、边砍边获取经验滚雪球。"
	},
	"alex": {
		"id": "alex",
		"name": "Alex",
		"title": "游侠",
		"sheet": "res://assets/textures/entities/alex_sheet.png",
		"starter_weapon": "ranged",
		"base_hp": 20,
		"base_speed_mult": 1.10,
		"base_pickup_mult": 1.00,
		"speed_text": "110%（+10% 加速）",
		"pickup_text": "100%（标准）",
		"desc": "走位灵活机动性强，擅长高速拉扯风筝尸潮与躲避弹幕。"
	},
	"ari": {
		"id": "ari",
		"name": "Ari",
		"title": "伐木工",
		"sheet": "res://assets/textures/entities/ari_sheet.png",
		"starter_weapon": "axe",
		"base_hp": 20,
		"base_speed_mult": 1.05,
		"base_pickup_mult": 1.10,
		"speed_text": "105%（+5% 加速）",
		"pickup_text": "110%（+10% 扩大）",
		"unlock_hint": "通关标准模式解锁",
		"desc": "以近战重斧劈砍为核心，兼顾飞斧远程补刀，攻守均衡全能。"
	},
	"efe": {
		"id": "efe",
		"name": "Efe",
		"title": "长矛手",
		"sheet": "res://assets/textures/entities/efe_sheet.png",
		"starter_weapon": "spear",
		"base_hp": 24,
		"base_speed_mult": 1.00,
		"base_pickup_mult": 1.00,
		"speed_text": "100%（标准）",
		"pickup_text": "100%（标准）",
		"unlock_hint": "通关快速模式解锁",
		"desc": "初始高血量，手持可附魔长矛，移动自动戳刺、双击方向键高速冲锋。"
	}
}

const SHOP_ITEMS: Array[Dictionary] = [
	{
		"id": "weapon_t1_gold",
		"name": "武器镀金工艺",
		"subtitle": "剑 / 斧 / 矛 Lv.1：木 → 金",
		"cost": 5,
		"icon": "res://assets/textures/items/gold_sword.png",
		"desc": "永久将剑、斧、矛的初始 1 级由木升级为金：基础伤害 +3，冷却小幅加快"
	},
	{
		"id": "weapon_t2_copper",
		"name": "武器锻铜工艺",
		"subtitle": "剑 / 斧 / 矛 Lv.2：石 → 铜",
		"cost": 10,
		"icon": "res://assets/textures/items/copper_sword.png",
		"desc": "永久将剑、斧、矛的 2 级由石升级为铜：Lv.2 起全阶额外伤害 +3，范围略增"
	},
	{
		"id": "armor_t1_copper",
		"name": "护甲锻铜工艺",
		"subtitle": "护甲 Lv.1：皮 → 铜",
		"cost": 4,
		"icon": "res://assets/textures/items/copper_chestplate.png",
		"desc": "永久将《护甲护体》1 级由皮甲升级为铜甲：Lv.1 即减免 2 点伤害"
	},
	{
		"id": "armor_t2_gold",
		"name": "护甲镶金工艺",
		"subtitle": "护甲 Lv.2：锁 → 金",
		"cost": 8,
		"icon": "res://assets/textures/items/gold_chestplate.png",
		"desc": "永久将《护甲护体》2 级由锁链甲升级为金甲：Lv.2 起额外多减免 1 点伤害"
	},
	{
		"id": "unlock_crossbow",
		"name": "解锁连发重弩",
		"subtitle": "商店解锁可切换弩形态",
		"cost": 10,
		"icon": "res://assets/textures/items/crossbow_arrow.png",
		"desc": "解锁后可在商店切换弓/弩（弩不进局内卡池）；1~4 级为高穿透普通箭，5 级觉醒爆炸烟花箭"
	}
]

const WEAPON_DEFS: Dictionary = {
	"sword": {
		"id": "sword",
		"name": "剑挥砍",
		"icon": "res://assets/textures/items/wooden_sword.png",
		"max_level": 5,
		"desc_unlock": "沿面朝左/右水平挥砍长剑（Lv.1 木/金 → Lv.5 下界合金）",
		"desc_levels": [
			"解锁剑挥砍：以初始木/金剑沿面向横劈",
			"进阶石/铜剑并解锁反方向双斩：左右清扫近身怪",
			"进阶铁剑：剑气范围与基础伤害显著提升",
			"进阶钻石剑：冷却大幅缩短，高击退撕裂尸潮",
			"终极下界合金剑：超高伤巨型双面剑气横扫战场"
		]
	},
	"ranged": {
		"id": "ranged",
		"name": "猎手之弓",
		"icon": "res://assets/textures/items/bow_standby.png",
		"max_level": 5,
		"desc_unlock": "自动瞄准最近敌人发射远程弹幕（可在商店切换弓或弩）",
		"desc_levels": [
			"解锁远程武器：自动索敌远距离精准打击",
			"升级火力：提升基础伤害与连发效果",
			"强化输出：攻击间隔更短，压制扑面敌潮",
			"火力全开：单轮威力与覆盖范围大幅提高",
			"终极觉醒：远程输出最大化，弹幕撕碎尸群"
		]
	},
	"axe": {
		"id": "axe",
		"name": "伐木战斧",
		"icon": "res://assets/textures/items/wooden_axe.png",
		"max_level": 5,
		"desc_unlock": "近战重劈为主并顺带投出穿透飞斧（Lv.1 木/金 → Lv.5 下界合金）",
		"desc_levels": [
			"解锁伐木战斧：近战木/金斧扇形重劈 + 飞斧远程补刀",
			"进阶石/铜斧：近战劈砍更猛，投出 1 把更快飞斧",
			"进阶铁斧：重劈范围扩大，近战并连掷 2 把穿透飞斧",
			"进阶钻石斧：冷却缩短，劈砍与飞斧伤害大幅提升",
			"终极下界合金斧：巨型扇形重斩并齐射 3 把强力飞斧"
		]
	},
	"spear": {
		"id": "spear",
		"name": "长矛突刺",
		"icon": "res://assets/textures/items/wooden_spear.png",
		"max_level": 5,
		"desc_unlock": "移动时向移动朝向穿刺长矛（静止不攻），双击方向键向前冲锋（Lv.1 木/金 → Lv.5 下界合金）",
		"desc_levels": [
			"解锁长矛（木/金）：移动时向前戳刺；双击方向键小距冲锋（CD 3.4s）",
			"进阶石/铜矛：戳刺与冲锋伤害提高，冲锋冷却缩至 3.0s",
			"进阶铁矛：刺距延长至 74px，强力穿刺冲锋冷却缩至 2.6s",
			"进阶钻石矛：高频连刺压制近敌，冲锋猛击冷却降至 2.2s",
			"终极下界合金矛：96px 超长贯穿枪芒，1.8s 极速高伤神兵冲锋"
		]
	},
	"fireball": {
		"id": "fireball",
		"name": "烈焰弹",
		"icon": "res://assets/textures/items/fireball.png",
		"max_level": 5,
		"desc_unlock": "重制【爆裂熔岩弹】：优先追踪点射敌群并滞留灼烧地面余烬",
		"desc_levels": [
			"解锁烈焰弹：锁定近敌射出高爆熔岩弹并点燃地面火星",
			"爆炸威力提高至 22，范围扩至 38px",
			"连发 2 颗熔岩弹并激活 1.4s 炙热余烬火海",
			"主爆伤提升至 33，烈焰范围扩大到 48px",
			"满级觉醒：三发连射暴裂熔岩，覆盖大范围炙热余烬海"
		]
	},
	"poison_potion": {
		"id": "poison_potion",
		"name": "剧毒滞留药水",
		"icon": "res://assets/textures/items/lingering_potion_poison.png",
		"max_level": 5,
		"desc_unlock": "重制【腐蚀炼金】：抛掷滞留毒瓶制造强减速与叠伤毒雾区",
		"desc_levels": [
			"解锁药水：在敌群脚下生成减速滞留毒雾，持续腐蚀叠伤",
			"毒雾扩散至 35px，腐蚀间隔加快、叠伤至最高 4 层",
			"同时抛掷 2 瓶滞留药水分散封锁战场",
			"每跳基伤升至 11 点，强力减速 42% 并快速叠毒",
			"满级觉醒：三瓶齐掷覆盖大片滞留腐蚀毒沼"
		]
	},
	"blaze_aura": {
		"id": "blaze_aura",
		"name": "烈焰火轮阵",
		"icon": "res://assets/textures/items/blaze_rod.png",
		"max_level": 5,
		"desc_unlock": "重制【近战守护】：周身炽焰灼烧环 + 公转烈焰棒近战撞击（破末影人/凋灵护甲）",
		"desc_levels": [
			"解锁火轮阵：30px 烈焰灼烧内环 + 2 根高速公转烈焰棒护体",
			"火轮半径扩至 35px，烈焰棒近战撞击伤害提高至 13",
			"召唤第 3 根公转烈焰棒，半径扩至 40px 且灼伤频率加快至 0.45s",
			"半径扩至 45px，烈焰棒撞击跃升至 22 点并强击退贴脸怪",
			"满级觉醒：4 根烈焰棒高速环绕护体 + 52px 狂暴近战火轮"
		]
	},
	"trident": {
		"id": "trident",
		"name": "潮汐三叉戟",
		"icon": "res://assets/textures/items/trident.png",
		"max_level": 5,
		"desc_unlock": "向前方投掷高速无限穿透回旋三叉戟，往返各造成一次穿刺伤害",
		"desc_levels": [
			"解锁三叉戟：向最近敌人掷出穿透飞戟，飞到极限后自动折返",
			"射程提升至 215px，单程穿透伤害升至 20 点",
			"同时掷出 2 把潮汐三叉戟交替往返收割敌群",
			"射程增至 260px，返程更快且伤害提高至 30 点",
			"满级觉醒：3 把三叉戟高频扇形穿透往返清场"
		]
	},
	"mace": {
		"id": "mace",
		"name": "震荡重锤",
		"icon": "res://assets/textures/items/mace.png",
		"max_level": 5,
		"desc_unlock": "跃起蓄势砸下近战破甲地裂冲击波，移速越高额外重击倍率越高",
		"desc_levels": [
			"解锁重锤：高举蓄势重砸地面，内圈造成 1.5x 粉碎近战暴击",
			"冲击半径扩大至 45px，基础粉碎伤害提升至 30 点",
			"半径扩至 50px，高移速冲锋额外伤害最高增幅 +35%",
			"强化为顺次前后双砸地裂，强力震飞铁傀儡与护甲怪",
			"满级觉醒：60px 毁灭级双连砸地，62 基伤（内圈 93）一锤清屏"
		]
	},
	"sonic_boom": {
		"id": "sonic_boom",
		"name": "回响声波",
		"icon": "res://assets/textures/items/echo_shard.png",
		"max_level": 5,
		"desc_unlock": "蓄能发射幽匿深暗直线穿透声波，无视遮挡且可穿透凋灵远程护甲",
		"desc_levels": [
			"解锁声波：锁定高血量目标贯穿 240px 近战穿透深暗冲击波",
			"波道延长至 270px，幽匿穿甲伤害提升至 34 点",
			"波宽扩张至 42px，贯通整条直线群怪并附带强击退",
			"觉醒交叉双道声波齐发，同时撕裂前后两条战线",
			"满级觉醒：360px 双线幽匿音爆，高达 72 点近战穿甲贯穿全场"
		]
	}
}

const EVOLUTION_DEFS: Dictionary = {
	"evo_inferno_meteor": {
		"id": "evo_inferno_meteor",
		"name": "炼狱熔岩陨爆",
		"icon": "res://assets/textures/items/nether_star.png",
		"kind": "weapon_passive",
		"material_a": {"category": "weapon", "id": "fireball"},
		"material_b": {"category": "passive", "id": "wisdom"},
		"max_level": 1,
		"desc": "连射 4 发超巨型炽炎陨星，大范围熔岩爆炸与余烬火海持续焚毁尸潮"
	},
	"evo_soul_resonance": {
		"id": "evo_soul_resonance",
		"name": "幽匿魂火共振",
		"icon": "res://assets/textures/items/soul_lantern.png",
		"kind": "weapon_weapon",
		"material_a": {"category": "weapon", "id": "blaze_aura"},
		"material_b": {"category": "weapon", "id": "sonic_boom"},
		"max_level": 1,
		"desc": "6 根苍蓝灵魂焰轮近战护体，并每 1.35s 向四象限齐射贯通灵魂回响音爆"
	},
	"evo_dragon_breath": {
		"id": "evo_dragon_breath",
		"name": "末影龙息领域",
		"icon": "res://assets/textures/items/dragon_breath.png",
		"kind": "weapon_passive",
		"material_a": {"category": "weapon", "id": "poison_potion"},
		"material_b": {"category": "passive", "id": "area_boost"},
		"max_level": 1,
		"desc": "抛掷 4 团黑紫末影龙息铺满广阔毒焰领域，高频腐蚀叠加 6 层并在消散时二段引爆"
	},
	"evo_storm_trident": {
		"id": "evo_storm_trident",
		"name": "雷霆激流圣戟",
		"icon": "res://assets/textures/items/heart_of_the_sea.png",
		"kind": "weapon_passive",
		"material_a": {"category": "weapon", "id": "trident"},
		"material_b": {"category": "passive", "id": "haste"},
		"max_level": 1,
		"desc": "高频齐射 4 把附魔激流圣戟往返贯穿，命中敌人有 55% 概率召落蓝白引雷范围劈斩"
	},
	"evo_starfall_mace": {
		"id": "evo_starfall_mace",
		"name": "沉重碎星神锤",
		"icon": "res://assets/textures/items/starfall_mace.png",
		"kind": "weapon_passive",
		"material_a": {"category": "weapon", "id": "mace"},
		"material_b": {"category": "passive", "id": "might"},
		"max_level": 1,
		"desc": "连续砸下 3 记高威破甲天降碎星雷击（近战+雷电判定），引爆二段外扩余震（苦力怕免疫并充能）"
	},
	"evo_immortal_totem": {
		"id": "evo_immortal_totem",
		"name": "金果不死图腾",
		"icon": "res://assets/textures/items/immortal_totem.png",
		"kind": "passive_passive",
		"material_a": {"category": "passive", "id": "totem"},
		"material_b": {"category": "passive", "id": "vitality"},
		"max_level": 1,
		"desc": "保留已增生命上限并腾出 1 被动槽；受到致命伤害时按当前上限 100% 满血复活（复活后仍会消耗消失）"
	}
}

const PASSIVE_DEFS: Dictionary = {
	"armor": {
		"id": "armor",
		"name": "护甲护体",
		"icon": "res://assets/textures/items/leather_chestplate.png",
		"max_level": 5,
		"desc": "减免怪物攻击与爆炸伤害（按 皮/铜→锁/金→铁→钻→下界合金 进阶）",
		"desc_levels": [
			"穿戴皮甲/铜甲：受到敌人与爆炸伤害减免（首升保底）",
			"进阶锁链甲/金甲：进一步减少每次受到的伤害",
			"进阶铁甲：基础减免 3 点伤害（可叠加铁匠铺强化），站撸更稳",
			"进阶钻石甲：高额防御大幅抵消高频弹幕",
			"终极下界合金甲：极致护体减伤，硬抗魔王重击"
		]
	},
	"swiftness": {
		"id": "swiftness",
		"name": "迅捷之羽",
		"icon": "res://assets/textures/items/feather.png",
		"max_level": 5,
		"desc": "移动速度 +12%，更容易走位拉扯尸潮"
	},
	"vitality": {
		"id": "vitality",
		"name": "金苹果祝福",
		"icon": "res://assets/textures/items/apple_golden.png",
		"max_level": 5,
		"desc": "最大生命 +2（+1 颗黄心），并立即回复 4 点生命"
	},
	"magnet": {
		"id": "magnet",
		"name": "附魔磁吸书",
		"icon": "res://assets/textures/items/book_enchanted.png",
		"max_level": 5,
		"desc": "经验球与掉落物磁吸范围 +35%"
	},
	"haste": {
		"id": "haste",
		"name": "红石激流",
		"icon": "res://assets/textures/items/redstone_dust.png",
		"max_level": 5,
		"desc": "全武器攻击冷却时间缩短 7%"
	},
	"might": {
		"id": "might",
		"name": "力量钻石",
		"icon": "res://assets/textures/items/diamond.png",
		"max_level": 5,
		"desc": "所有武器造成伤害 +15%"
	},
	"wisdom": {
		"id": "wisdom",
		"name": "智慧经验瓶",
		"icon": "res://assets/textures/items/experience_bottle.png",
		"max_level": 5,
		"desc": "拾取经验球获得的经验值提升（Lv.1 +10%，满级 +30%）",
		"desc_levels": [
			"经验获取提升 +10%",
			"经验获取提升至 +15%",
			"经验获取提升至 +20%",
			"经验获取提升至 +25%",
			"满级智慧：经验获取提升至最大 +30%"
		]
	},
	"totem": {
		"id": "totem",
		"name": "不死图腾",
		"icon": "res://assets/textures/items/totem.png",
		"max_level": 5,
		"desc": "受到致命伤害时抵消死亡并消耗图腾，复活并震退周围敌人",
		"desc_levels": [
			"抵消致命死亡并消耗图腾：复活恢复 20% 最大生命",
			"复活血量提升：触发消耗后恢复 28% 最大生命",
			"复活血量提升：触发消耗后恢复 35% 最大生命",
			"复活血量提升：触发消耗后恢复 42% 最大生命",
			"满级神佑：触发消耗后恢复 50% 最大生命"
		]
	},
	"shield": {
		"id": "shield",
		"name": "铁木盾牌",
		"icon": "res://assets/textures/items/shield.png",
		"max_level": 5,
		"desc": "举盾抵挡移动方向（静止时沿用最后朝向）正前方的近战、弹幕与爆炸攻击，格挡后冷却 3.0s",
		"desc_levels": [
			"解锁盾牌：格挡正面 100° 来袭攻击并小幅震退身前敌怪（格挡冷却 3.0s）",
			"正面防区扩至 120°，格挡时盾反击退力度提升",
			"正面防区扩至 140°，有效阻挡侧前方箭矢与毒药瓶",
			"正面防区扩至 160°，触发格挡时大幅震退贴脸尸潮",
			"满级壁垒：完整 180° 前方半圆绝对守护，强力盾反震开前路（冷却 3.0s）"
		]
	},
	"area_boost": {
		"id": "area_boost",
		"name": "紫晶棱镜",
		"icon": "res://assets/textures/items/amethyst_shard.png",
		"max_level": 5,
		"desc": "所有武器攻击范围、爆炸半径与弹幕尺寸提升（Lv.1 +10%，满级 +30%）",
		"desc_levels": [
			"攻击、光环与爆炸范围扩大 +10%",
			"攻击与爆炸范围提升至 +15%",
			"攻击与爆炸范围提升至 +20%",
			"攻击与爆炸范围提升至 +25%",
			"满级棱镜：攻击与爆炸范围提升至最大 +30%"
		]
	}
}

# 局外持久状态
var diamonds: int = 0
var meta_upgrades: Dictionary = {
	"weapon_t1_gold": false,
	"weapon_t2_copper": false,
	"armor_t1_copper": false,
	"armor_t2_gold": false,
	"unlock_crossbow": false,
}
var equipped_ranged: String = "bow"  # "bow" 或 "crossbow"
var game_mode: String = "normal"  # "normal" (20分钟) 或 "fast" (10分钟快速)
var unlocked_characters: Dictionary = {
	"steve": true,
	"alex": true,
	"ari": false,
	"efe": false,
}
var unlocked_modes: Dictionary = {
	"normal": true,
	"fast": false,
}
var last_run_unlocks: Array[String] = []
var audio_settings: Dictionary = {
	"master": 1.0,
	"bgm": 1.0,
	"sfx": 1.0,
}
var save_disabled: bool = false

# 局内即时状态
var selected_character: String = "steve"
var max_hp: int = 20
var hp: int = 20
var level: int = 1
var xp: int = 0
var xp_to_next: int = 10

var elapsed_time: float = 0.0
var kills: int = 0
var total_damage: int = 0
var run_diamonds: int = 0
var current_wave: int = 1
var is_game_over: bool = false
var is_victory: bool = false

var weapons: Dictionary = {}
var passives: Dictionary = {}
var enchants: Dictionary = {}
var absorption_hp: int = 0
var _mending_xp_acc: int = 0
var _xp_frac_acc: float = 0.0

var speed_mult: float = 1.0
var cooldown_mult: float = 1.0
var damage_mult: float = 1.0
var area_mult: float = 1.0
var pickup_radius_mult: float = 1.0
var xp_gain_mult: float = 1.0
var armor_reduction: int = 0
var enemy_freeze_timer: float = 0.0
var poison_timer: float = 0.0
var _poison_tick_timer: float = 0.0
var _poison_dps: int = 1
var _soft_light_tex: GradientTexture2D = null
var _consumed_totem: bool = false
var _consumed_evos: Dictionary = {}
var rerolls_left: int = 1
var skips_left: int = 1
var boss_active: bool = false
var boss_victory_pending: bool = false
var pending_victory_after_chest: bool = false
var _boss_diamonds_granted: bool = false
var _first_upgrade_pending: bool = true
var _active_modal: String = ""
var _modal_queue: Array[Dictionary] = []


func _ready() -> void:
	load_save()


# ---------------------------------------------------------------------------
# 局外持久化存档与商店管理
# ---------------------------------------------------------------------------

func load_save() -> void:
	if save_disabled or not FileAccess.file_exists(SAVE_PATH):
		return
	var text: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed as Dictionary
	diamonds = maxi(0, int(data.get("diamonds", 0)))
	var saved_meta: Variant = data.get("meta_upgrades", {})
	if saved_meta is Dictionary:
		for k: String in meta_upgrades.keys():
			if (saved_meta as Dictionary).has(k):
				meta_upgrades[k] = bool((saved_meta as Dictionary)[k])
	var rng_mode: String = str(data.get("equipped_ranged", "bow"))
	if rng_mode == "crossbow" and bool(meta_upgrades.get("unlock_crossbow", false)):
		equipped_ranged = "crossbow"
	else:
		equipped_ranged = "bow"
	var saved_uchars: Variant = data.get("unlocked_characters", {})
	if saved_uchars is Dictionary:
		for cid: String in unlocked_characters.keys():
			if cid == "steve" or cid == "alex":
				unlocked_characters[cid] = true
			elif (saved_uchars as Dictionary).has(cid):
				unlocked_characters[cid] = bool((saved_uchars as Dictionary)[cid])
	var saved_umodes: Variant = data.get("unlocked_modes", {})
	if saved_umodes is Dictionary:
		for mid: String in unlocked_modes.keys():
			if mid == "normal":
				unlocked_modes[mid] = true
			elif (saved_umodes as Dictionary).has(mid):
				unlocked_modes[mid] = bool((saved_umodes as Dictionary)[mid])
	var saved_mode: String = str(data.get("game_mode", "normal"))
	game_mode = "fast" if (saved_mode == "fast" and is_mode_unlocked("fast")) else "normal"
	var saved_audio: Variant = data.get("audio_settings", {})
	if saved_audio is Dictionary:
		for ak: String in audio_settings.keys():
			if (saved_audio as Dictionary).has(ak):
				audio_settings[ak] = clampf(float((saved_audio as Dictionary)[ak]), 0.0, 1.0)


func save_data() -> void:
	if save_disabled:
		return
	var payload: Dictionary = {
		"diamonds": diamonds,
		"meta_upgrades": meta_upgrades,
		"equipped_ranged": equipped_ranged,
		"game_mode": game_mode,
		"unlocked_characters": unlocked_characters,
		"unlocked_modes": unlocked_modes,
		"audio_settings": audio_settings,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


## 删除肉鸽局外存档，并把内存中的局外状态重置为初始值。
## 注意：不要在这里调用 save_data()，否则会立刻把默认档写回磁盘。
func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	# 重置局外状态（与脚本中字段的初始值保持一致）
	diamonds = 0
	meta_upgrades = {
		"weapon_t1_gold": false,
		"weapon_t2_copper": false,
		"armor_t1_copper": false,
		"armor_t2_gold": false,
		"unlock_crossbow": false,
	}
	equipped_ranged = "bow"
	game_mode = "normal"
	unlocked_characters = {
		"steve": true,
		"alex": true,
		"ari": false,
		"efe": false,
	}
	unlocked_modes = {
		"normal": true,
		"fast": false,
	}
	last_run_unlocks.clear()
	audio_settings = {
		"master": 1.0,
		"bgm": 1.0,
		"sfx": 1.0,
	}
	# 通知 UI 刷新（钻石、升级、解锁、模式、音量）
	diamonds_changed.emit(diamonds)
	meta_changed.emit()
	unlocks_changed.emit()
	game_mode_changed.emit(game_mode)
	audio_settings_changed.emit()


func get_audio_volume(bus_key: String) -> float:
	return clampf(float(audio_settings.get(bus_key, 1.0)), 0.0, 1.0)


func set_audio_volume(bus_key: String, value: float, commit_save: bool = true) -> void:
	if not audio_settings.has(bus_key):
		return
	var clamped: float = clampf(snappedf(value, 0.01), 0.0, 1.0)
	if not is_equal_approx(float(audio_settings[bus_key]), clamped):
		audio_settings[bus_key] = clamped
		audio_settings_changed.emit()
	if commit_save:
		save_data()


func reset_audio_settings() -> void:
	audio_settings["master"] = 1.0
	audio_settings["bgm"] = 1.0
	audio_settings["sfx"] = 1.0
	audio_settings_changed.emit()
	save_data()


func add_diamonds(amount: int) -> void:
	if amount <= 0:
		return
	diamonds += amount
	run_diamonds += amount
	save_data()
	diamonds_changed.emit(diamonds)


func has_shop_upgrade(key: String) -> bool:
	return bool(meta_upgrades.get(key, false))


func get_shop_item(item_id: String) -> Dictionary:
	for item: Dictionary in SHOP_ITEMS:
		if item["id"] == item_id:
			return item
	return {}


func buy_shop_item(item_id: String) -> bool:
	var item: Dictionary = get_shop_item(item_id)
	if item.is_empty() or has_shop_upgrade(item_id):
		return false
	var cost: int = int(item["cost"])
	if diamonds < cost:
		return false
	diamonds -= cost
	meta_upgrades[item_id] = true
	if item_id == "unlock_crossbow":
		equipped_ranged = "crossbow"
	save_data()
	RogueAudio.play("anvil_buy", -3.0, 1.0, 0.04)
	diamonds_changed.emit(diamonds)
	meta_changed.emit()
	return true


func set_equipped_ranged(mode: String) -> bool:
	if mode == "crossbow" and not has_shop_upgrade("unlock_crossbow"):
		return false
	if mode != "bow" and mode != "crossbow":
		return false
	equipped_ranged = mode
	save_data()
	RogueAudio.play("click", -4.0, 1.1, 0.0)
	meta_changed.emit()
	return true


# ---------------------------------------------------------------------------
# 5 阶动态材质查询（剑 / 斧 / 矛 / 护甲 / 远程武器）
# ---------------------------------------------------------------------------

func _build_tiered_weapon_info(lv: int, labels: Dictionary, icons: Dictionary) -> Dictionary:
	var clv: int = clampi(lv, 1, 5)
	var gold_t1: bool = has_shop_upgrade("weapon_t1_gold")
	var copper_t2: bool = has_shop_upgrade("weapon_t2_copper")
	var bonus_dmg: int = (3 if gold_t1 else 0) + (3 if (copper_t2 and clv >= 2) else 0)
	var cd_scale: float = (0.94 if gold_t1 else 1.0) * (0.95 if (copper_t2 and clv >= 2) else 1.0)
	var tier_key: String = ""
	var col := Color.WHITE
	match clv:
		1:
			tier_key = "gold" if gold_t1 else "wood"
			col = Color(1.0, 0.88, 0.35) if gold_t1 else Color(0.76, 0.60, 0.38)
		2:
			tier_key = "copper" if copper_t2 else "stone"
			col = Color(0.95, 0.56, 0.34) if copper_t2 else Color(0.76, 0.78, 0.82)
		3:
			tier_key = "iron"
			col = Color(0.86, 0.92, 1.0)
		4:
			tier_key = "diamond"
			col = Color(0.35, 0.95, 1.0)
		_:
			tier_key = "netherite"
			col = Color(0.72, 0.45, 0.90)
	return {
		"name": labels[tier_key],
		"icon": icons[tier_key],
		"color": col,
		"dmg_bonus": bonus_dmg,
		"cd_scale": cd_scale
	}


func get_sword_tier_info(lv: int) -> Dictionary:
	return _build_tiered_weapon_info(lv, {
		"wood": "木剑", "gold": "金剑", "stone": "石剑", "copper": "铜剑",
		"iron": "铁剑", "diamond": "钻石剑", "netherite": "下界合金剑"
	}, {
		"wood": "res://assets/textures/items/wooden_sword.png",
		"gold": "res://assets/textures/items/gold_sword.png",
		"stone": "res://assets/textures/items/stone_sword.png",
		"copper": "res://assets/textures/items/copper_sword.png",
		"iron": "res://assets/textures/items/iron_sword.png",
		"diamond": "res://assets/textures/items/diamond_sword.png",
		"netherite": "res://assets/textures/items/netherite_sword.png"
	})


func get_axe_tier_info(lv: int) -> Dictionary:
	return _build_tiered_weapon_info(lv, {
		"wood": "木斧", "gold": "金斧", "stone": "石斧", "copper": "铜斧",
		"iron": "铁斧", "diamond": "钻石斧", "netherite": "下界合金斧"
	}, {
		"wood": "res://assets/textures/items/wooden_axe.png",
		"gold": "res://assets/textures/items/gold_axe.png",
		"stone": "res://assets/textures/items/stone_axe.png",
		"copper": "res://assets/textures/items/copper_axe.png",
		"iron": "res://assets/textures/items/iron_axe.png",
		"diamond": "res://assets/textures/items/diamond_axe.png",
		"netherite": "res://assets/textures/items/netherite_axe.png"
	})


func get_spear_tier_info(lv: int) -> Dictionary:
	return _build_tiered_weapon_info(lv, {
		"wood": "木矛", "gold": "金矛", "stone": "石矛", "copper": "铜矛",
		"iron": "铁矛", "diamond": "钻石矛", "netherite": "下界合金矛"
	}, {
		"wood": "res://assets/textures/items/wooden_spear.png",
		"gold": "res://assets/textures/items/gold_spear.png",
		"stone": "res://assets/textures/items/stone_spear.png",
		"copper": "res://assets/textures/items/copper_spear.png",
		"iron": "res://assets/textures/items/iron_spear.png",
		"diamond": "res://assets/textures/items/diamond_spear.png",
		"netherite": "res://assets/textures/items/netherite_spear.png"
	})


func get_armor_tier_info(lv: int) -> Dictionary:
	var clv: int = clampi(lv, 1, 5)
	var copper_t1: bool = has_shop_upgrade("armor_t1_copper")
	var gold_t2: bool = has_shop_upgrade("armor_t2_gold")
	var reduction: int = clv + (1 if copper_t1 else 0) + (1 if (gold_t2 and clv >= 2) else 0)
	match clv:
		1:
			if copper_t1:
				return {"tier": "copper", "name": "铜甲护体", "icon": "res://assets/textures/items/copper_chestplate.png", "reduction": reduction}
			return {"tier": "leather", "name": "皮甲护体", "icon": "res://assets/textures/items/leather_chestplate.png", "reduction": reduction}
		2:
			if gold_t2:
				return {"tier": "gold", "name": "金甲护体", "icon": "res://assets/textures/items/gold_chestplate.png", "reduction": reduction}
			return {"tier": "chainmail", "name": "锁链护体", "icon": "res://assets/textures/items/chainmail_chestplate.png", "reduction": reduction}
		3:
			return {"tier": "iron", "name": "铁甲护体", "icon": "res://assets/textures/items/iron_chestplate.png", "reduction": reduction}
		4:
			return {"tier": "diamond", "name": "钻石甲护体", "icon": "res://assets/textures/items/diamond_chestplate.png", "reduction": reduction}
		_:
			return {"tier": "netherite", "name": "下界合金甲", "icon": "res://assets/textures/items/netherite_chestplate.png", "reduction": reduction}


func is_crossbow_equipped() -> bool:
	return equipped_ranged == "crossbow" and has_shop_upgrade("unlock_crossbow")


func get_item_enchant(slot_id: String) -> String:
	return str(enchants.get(slot_id, ""))


func has_enchant(slot_id: String, enchant_id: String) -> bool:
	return get_item_enchant(slot_id) == enchant_id


func get_effective_total_hp() -> int:
	return maxi(0, hp) + maxi(0, absorption_hp)


func get_ranged_display_info(lv: int) -> Dictionary:
	var clv: int = clampi(lv, 1, 5)
	if is_crossbow_equipped():
		var descs: Array[String] = [
			"解锁重弩：射出 2 穿透强力普通箭矢（升级加穿透与直伤，5 级觉醒爆炸）",
			"穿透提升至 3，单箭直伤提高至 19",
			"穿透提升至 4，单箭直伤提高至 25",
			"穿透提升至 5，单箭直伤提高至 31",
			"满级觉醒：双发烟花箭齐射！穿透 6 并引发 46px 一次性爆炸"
		]
		return {
			"name": "连发重弩",
			"icon": "res://assets/textures/items/crossbow_firework.png" if clv >= 5 else "res://assets/textures/items/crossbow_arrow.png",
			"desc": descs[clv - 1],
		}
	var bow_descs: Array[String] = [
		"解锁猎手之弓：自动瞄准最近敌人射出 1 支高伤羽箭",
		"箭矢数量增至 2 支，单箭基础伤害提升至 11",
		"箭矢数量增至 3 支，单箭基础伤害提升至 14",
		"箭矢数量增至 4 支，单箭基础伤害提升至 18",
		"满级觉醒：5 箭齐发扇形覆盖，单箭高达 23 点基础伤害"
	]
	return {
		"name": "猎手之弓",
		"icon": "res://assets/textures/items/bow_standby.png",
		"desc": bow_descs[clv - 1],
	}


func is_evolution_item(item_id: String) -> bool:
	return EVOLUTION_DEFS.has(item_id)


func is_evolution_weapon(item_id: String) -> bool:
	return EVOLUTION_DEFS.has(item_id)


func get_shield_half_angle_rad(lv: int) -> float:
	var clv: int = clampi(lv, 1, SHIELD_ARC_DEGREES.size())
	return deg_to_rad(SHIELD_ARC_DEGREES[clv - 1] * 0.5)


func get_shield_knockback(lv: int) -> float:
	var clv: int = clampi(lv, 1, SHIELD_KNOCKBACKS.size())
	return SHIELD_KNOCKBACKS[clv - 1]


func get_blocked_base_items(category: String) -> Dictionary:
	var blocked: Dictionary = {}
	for evo_id: String in EVOLUTION_DEFS.keys():
		if not weapons.has(evo_id) and not passives.has(evo_id) and not _consumed_evos.has(evo_id):
			continue
		var edef: Dictionary = EVOLUTION_DEFS[evo_id]
		for mat_key: String in ["material_a", "material_b"]:
			var mat: Dictionary = edef[mat_key]
			var mat_id: String = str(mat["id"])
			# 金苹果祝福允许在合成消耗后继续回到卡池，不死图腾永久封存
			if mat_id == "vitality":
				continue
			if str(mat.get("category", "")) == category:
				blocked[mat_id] = true
	if category == "passive" and _consumed_totem:
		blocked["totem"] = true
	return blocked


func get_blocked_base_weapons() -> Dictionary:
	return get_blocked_base_items("weapon")


func get_available_evolutions() -> Array:
	var result: Array = []
	for evo_id: String in EVOLUTION_DEFS.keys():
		if weapons.has(evo_id) or passives.has(evo_id) or _consumed_evos.has(evo_id):
			continue
		var edef: Dictionary = EVOLUTION_DEFS[evo_id]
		var ca: Dictionary = edef["material_a"]
		var cb: Dictionary = edef["material_b"]
		var a_id: String = str(ca["id"])
		var b_id: String = str(cb["id"])
		var a_cat: String = str(ca.get("category", "weapon"))
		var b_cat: String = str(cb.get("category", "passive"))
		var a_lv: int = get_weapon_level(a_id) if a_cat == "weapon" else get_passive_level(a_id)
		var a_req: int = int(WEAPON_DEFS[a_id]["max_level"]) if a_cat == "weapon" else int(PASSIVE_DEFS[a_id]["max_level"])
		if a_lv < a_req:
			continue
		var b_lv: int = get_weapon_level(b_id) if b_cat == "weapon" else get_passive_level(b_id)
		var b_req: int = int(WEAPON_DEFS[b_id]["max_level"]) if b_cat == "weapon" else int(PASSIVE_DEFS[b_id]["max_level"])
		if b_lv < b_req:
			continue

		var disp_a: Dictionary = get_item_display_info(a_cat, a_id, a_req)
		var disp_b: Dictionary = get_item_display_info(b_cat, b_id, b_req)
		var slot_word: String = "武器" if edef["kind"] == "weapon_weapon" else "被动"
		result.append({
			"type": "evolution",
			"action": "evolve",
			"id": evo_id,
			"kind": edef["kind"],
			"consume_a": ca,
			"consume_b": cb,
			"name": edef["name"],
			"icon": edef["icon"],
			"mat_a_icon": disp_a["icon"],
			"mat_b_icon": disp_b["icon"],
			"mat_a_name": disp_a["name"],
			"mat_b_name": disp_b["name"],
			"current_level": 0,
			"next_level": 1,
			"is_new": true,
			"is_replace": false,
			"weight": 1.0,
			"desc": "【二合一 · 腾出 1 %s槽】融合「%s」Lv.%d +「%s」Lv.%d：\n%s" % [
				slot_word, disp_a["name"], a_req, disp_b["name"], b_req, edef["desc"]
			]
		})
	return result


func get_item_display_info(category: String, item_id: String, lv: int) -> Dictionary:
	var clv: int = clampi(lv, 1, 5)
	if EVOLUTION_DEFS.has(item_id):
		var edef: Dictionary = EVOLUTION_DEFS[item_id]
		return {"name": edef["name"], "icon": edef["icon"], "desc": edef["desc"]}
	if category == "weapon":
		if item_id == "sword":
			var info: Dictionary = get_sword_tier_info(clv)
			var lvl_descs: Array = WEAPON_DEFS["sword"]["desc_levels"]
			return {"name": info["name"], "icon": info["icon"], "desc": lvl_descs[clv - 1]}
		elif item_id == "axe":
			var info: Dictionary = get_axe_tier_info(clv)
			var lvl_descs: Array = WEAPON_DEFS["axe"]["desc_levels"]
			return {"name": info["name"], "icon": info["icon"], "desc": lvl_descs[clv - 1]}
		elif item_id == "spear":
			var info: Dictionary = get_spear_tier_info(clv)
			var lvl_descs: Array = WEAPON_DEFS["spear"]["desc_levels"]
			return {"name": info["name"], "icon": info["icon"], "desc": lvl_descs[clv - 1]}
		elif item_id == "ranged":
			return get_ranged_display_info(clv)
		var def: Dictionary = WEAPON_DEFS[item_id]
		var desc_w: String = def["desc_levels"][clv - 1] if def.has("desc_levels") else def["desc_unlock"]
		return {"name": def["name"], "icon": def["icon"], "desc": desc_w}

	if item_id == "armor":
		var info: Dictionary = get_armor_tier_info(clv)
		return {
			"name": info["name"],
			"icon": info["icon"],
			"desc": "【%s】受到攻击或爆炸时减免 %d 点伤害（最低 1 点）" % [info["name"], int(info["reduction"])],
		}
	var pdef: Dictionary = PASSIVE_DEFS[item_id]
	var desc_p: String = pdef["desc_levels"][clv - 1] if pdef.has("desc_levels") else pdef["desc"]
	return {"name": pdef["name"], "icon": pdef["icon"], "desc": desc_p}


# ---------------------------------------------------------------------------
# 单局流程控制
# ---------------------------------------------------------------------------

func get_character_def(cid: String = "") -> Dictionary:
	var key: String = cid if cid != "" else selected_character
	if not CHARACTER_DEFS.has(key):
		key = "steve"
	return CHARACTER_DEFS[key]


func get_base_max_hp() -> int:
	return int(get_character_def().get("base_hp", 20))


func reset_run() -> void:
	last_run_unlocks.clear()
	if not is_character_unlocked(selected_character):
		selected_character = "steve"
	if game_mode == "fast" and not is_mode_unlocked("fast"):
		game_mode = "normal"
	var cdef: Dictionary = get_character_def()
	max_hp = int(cdef.get("base_hp", 20))
	hp = max_hp
	level = 1
	xp = 0
	xp_to_next = _calc_xp_needed(1)
	elapsed_time = 0.0
	kills = 0
	total_damage = 0
	run_diamonds = 0
	current_wave = 1
	is_game_over = false
	is_victory = false
	if get_tree() != null:
		get_tree().paused = false
	enemy_freeze_timer = 0.0
	poison_timer = 0.0
	_poison_tick_timer = 0.0
	_poison_dps = 1
	_consumed_totem = false
	_consumed_evos.clear()
	rerolls_left = 1
	skips_left = 1
	boss_active = false
	boss_victory_pending = false
	pending_victory_after_chest = false
	_boss_diamonds_granted = false
	_first_upgrade_pending = true
	_active_modal = ""
	_modal_queue.clear()

	var starter: String = cdef.get("starter_weapon", "sword")
	weapons = {starter: 1}
	passives = {}
	enchants = {}
	absorption_hp = 0
	_mending_xp_acc = 0
	_xp_frac_acc = 0.0
	_recalc_passives()

	hp_changed.emit(hp, max_hp)
	xp_changed.emit(xp, xp_to_next, level)
	weapons_changed.emit()
	inventory_changed.emit()
	stats_changed.emit()
	enemy_freeze_changed.emit(0.0)
	poison_changed.emit(0.0)


func is_character_unlocked(cid: String) -> bool:
	if cid == "steve" or cid == "alex":
		return true
	return bool(unlocked_characters.get(cid, false))


func is_mode_unlocked(mode: String) -> bool:
	if mode == "normal":
		return true
	return bool(unlocked_modes.get(mode, false))


func get_character_unlock_hint(cid: String) -> String:
	return str(get_character_def(cid).get("unlock_hint", ""))


func set_game_mode(mode: String) -> void:
	var normalized: String = "fast" if mode == "fast" else "normal"
	if normalized == "fast" and not is_mode_unlocked("fast"):
		return
	if game_mode == normalized:
		return
	game_mode = normalized
	save_data()
	game_mode_changed.emit(game_mode)


func is_fast_mode() -> bool:
	return game_mode == "fast"


func get_match_duration() -> float:
	return FAST_DURATION if game_mode == "fast" else NORMAL_DURATION


func get_time_scale() -> float:
	return 2.0 if game_mode == "fast" else 1.0


func get_mc_elapsed_time() -> float:
	return clampf(elapsed_time * get_time_scale(), 0.0, NORMAL_DURATION)


func get_elite_diamond_reward() -> int:
	return FAST_ELITE_DIAMONDS if game_mode == "fast" else NORMAL_ELITE_DIAMONDS


func get_victory_diamond_reward() -> int:
	return FAST_VICTORY_DIAMONDS if game_mode == "fast" else NORMAL_VICTORY_DIAMONDS


func grant_boss_diamond_reward() -> int:
	if _boss_diamonds_granted:
		return 0
	_boss_diamonds_granted = true
	var amount: int = get_victory_diamond_reward()
	add_diamonds(amount)
	return amount


func get_mc_day_hours() -> float:
	return (get_mc_elapsed_time() / NORMAL_DURATION) * 24.0


func is_daylight() -> bool:
	var h: float = get_mc_day_hours()
	return h >= 6.5 and h < 18.0


func get_night_intensity() -> float:
	var h: float = get_mc_day_hours()
	if h < 4.5 or h >= 20.5:
		return 1.0
	elif h < 7.5:
		return clampf(1.0 - (h - 4.5) / 3.0, 0.0, 1.0)
	elif h >= 16.5:
		return clampf((h - 16.5) / 4.0, 0.0, 1.0)
	return 0.0


func get_soft_light_texture() -> Texture2D:
	if _soft_light_tex == null:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
		_soft_light_tex = GradientTexture2D.new()
		_soft_light_tex.width = 128
		_soft_light_tex.height = 128
		_soft_light_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_light_tex.fill_from = Vector2(0.5, 0.5)
		_soft_light_tex.fill_to = Vector2(1.0, 0.5)
		_soft_light_tex.gradient = grad
	return _soft_light_tex


func get_mc_phase_name() -> String:
	var h: float = get_mc_day_hours()
	if h < 5.0 or h >= 20.5:
		return "午夜"
	elif h < 7.5:
		return "黎明"
	elif h < 10.5:
		return "上午"
	elif h < 14.0:
		return "正午"
	elif h < 17.0:
		return "午后"
	elif h < 19.5:
		return "黄昏"
	return "夜晚"


func format_mc_clock() -> String:
	var total_mc_secs: int = clampi(int(get_mc_elapsed_time() * 72.0), 0, 86400)
	var hh: int = total_mc_secs / 3600
	var rem: int = total_mc_secs % 3600
	var mm: int = rem / 60
	var ss: int = rem % 60
	return "%02d:%02d:%02d" % [hh, mm, ss]


func _calc_xp_needed(lv: int) -> int:
	return 11 + (lv - 1) * 10 + int(pow(float(lv), 1.38))


func add_xp(amount: int) -> void:
	if is_game_over:
		return
	var gained: int = 0
	if amount > 0:
		var lv_scale: float = HIGH_LEVEL_XP_SCALE if level >= HIGH_LEVEL_XP_THRESHOLD else 1.0
		_xp_frac_acc += float(amount) * xp_gain_mult * lv_scale
		gained = int(floor(_xp_frac_acc + 0.0001))
		_xp_frac_acc = maxf(0.0, _xp_frac_acc - float(gained))
	xp += gained
	if gained > 0 and has_enchant("armor", "mending"):
		_apply_mending_xp(gained)
	if xp >= xp_to_next:
		# 已有弹窗开启时延后抽卡，避免基于旧装备提前生成过期或超槽选项
		if _active_modal != "":
			xp_changed.emit(xp, xp_to_next, level)
			return
		xp -= xp_to_next
		level += 1
		xp_to_next = _calc_xp_needed(level)
		RogueAudio.play("levelup", -4.0, 1.0, 0.0)
		xp_changed.emit(xp, xp_to_next, level)
		var options := roll_upgrade_options(3, is_all_equipment_maxed(), [], false, "levelup")
		_first_upgrade_pending = false
		enqueue_modal("upgrade", options)
		return
	xp_changed.emit(xp, xp_to_next, level)


func _apply_mending_xp(gained: int) -> void:
	if hp >= max_hp:
		_mending_xp_acc = 0
		return
	_mending_xp_acc += gained
	var healed_red: bool = false
	while _mending_xp_acc >= MENDING_XP_STEP:
		_mending_xp_acc -= MENDING_XP_STEP
		if hp < max_hp:
			hp += 1
			healed_red = true
		else:
			_mending_xp_acc = 0
			break
	if hp >= max_hp:
		_mending_xp_acc = 0
	if healed_red:
		hp_changed.emit(hp, max_hp)
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			spawn_floating_notice.emit(player.global_position + Vector2(0, -16), "+1 修补", Color(0.55, 1.0, 0.65), "res://assets/textures/ui/heart_full.png")


func is_modal_open() -> bool:
	return _active_modal != ""


func enqueue_modal(modal_type: String, payload: Variant) -> void:
	if is_game_over:
		return
	if _active_modal == "":
		_dispatch_modal(modal_type, payload)
	else:
		_modal_queue.append({"type": modal_type, "payload": payload})


func _dispatch_modal(modal_type: String, payload: Variant) -> void:
	_active_modal = modal_type
	if modal_type == "upgrade":
		var opts: Array = payload as Array if payload is Array else roll_upgrade_options(3, is_all_equipment_maxed(), [], false, "levelup")
		level_up_requested.emit(opts)
	elif modal_type == "chest":
		var rewards: Array = payload as Array if payload is Array else _roll_chest_rewards()
		chest_opened.emit(rewards)


func notify_modal_closed(modal_type: String) -> void:
	if _active_modal == modal_type:
		_active_modal = ""
	if not _modal_queue.is_empty() and not is_game_over:
		call_deferred("_open_next_queued_modal")
		return
	get_tree().paused = false
	if pending_victory_after_chest and _active_modal == "" and _modal_queue.is_empty():
		pending_victory_after_chest = false
		finish_game(true)
		return
	if xp >= xp_to_next and not is_game_over:
		call_deferred("_check_overflow_xp")


func _open_next_queued_modal() -> void:
	if _active_modal != "" or _modal_queue.is_empty() or is_game_over:
		return
	var next_item: Dictionary = _modal_queue.pop_front()
	_dispatch_modal(next_item["type"] as String, next_item["payload"])


func use_reroll(prev_options: Array = []) -> Array:
	if rerolls_left <= 0:
		return []
	rerolls_left -= 1
	RogueAudio.play("click", -4.0, 1.15, 0.0)
	return roll_upgrade_options(3, is_all_equipment_maxed(), prev_options, false, "levelup")


func use_skip() -> bool:
	if skips_left <= 0:
		return false
	skips_left -= 1
	heal(4)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		spawn_floating_notice.emit(player.global_position + Vector2(0, -16), "+4 跳过", Color(0.55, 1.0, 0.65), "res://assets/textures/ui/heart_full.png")
	return true


func calc_taken_damage(raw_amount: int, _dmg_kind: String = "melee") -> int:
	return maxi(1, raw_amount - armor_reduction)


func trigger_enemy_freeze(duration: float = 3.0) -> void:
	if is_game_over:
		return
	enemy_freeze_timer = maxf(enemy_freeze_timer, duration)
	RogueAudio.play("freeze", -4.0, 1.0, 0.04)
	enemy_freeze_changed.emit(enemy_freeze_timer)


func begin_boss_victory_transition() -> void:
	boss_victory_pending = true
	poison_timer = 0.0
	_poison_tick_timer = 0.0
	_poison_dps = 1
	poison_changed.emit(0.0)
	for atk in get_tree().get_nodes_in_group("enemy_attack"):
		if is_instance_valid(atk):
			atk.queue_free()


func take_damage(amount: int) -> void:
	if is_game_over or boss_victory_pending:
		return
	var rem: int = amount
	if absorption_hp > 0:
		var absorbed: int = mini(absorption_hp, rem)
		absorption_hp -= absorbed
		rem -= absorbed
	if rem > 0:
		hp = maxi(0, hp - rem)
	if hp <= 0:
		if passives.has("evo_immortal_totem"):
			hp = max_hp
			passives.erase("evo_immortal_totem")
			_consumed_evos["evo_immortal_totem"] = true
			_consumed_totem = true
			poison_timer = 0.0
			_poison_tick_timer = 0.0
			poison_changed.emit(0.0)
			_recalc_passives()
			hp_changed.emit(hp, max_hp)
			stats_changed.emit()
			inventory_changed.emit()
			upgrade_applied.emit("evo_immortal_totem")
			RogueAudio.play("use_totem", -2.0, 1.0, 0.0)
			trigger_camera_shake.emit(9.5)
			totem_activated.emit(hp)
			return
		var totem_lv: int = get_passive_level("totem")
		if totem_lv > 0:
			var ratio: float = TOTEM_REVIVE_RATIOS[mini(totem_lv - 1, TOTEM_REVIVE_RATIOS.size() - 1)]
			var revive_hp: int = maxi(1, roundi(float(max_hp) * ratio))
			hp = mini(max_hp, revive_hp)
			passives.erase("totem")
			_consumed_totem = true
			poison_timer = 0.0
			_poison_tick_timer = 0.0
			poison_changed.emit(0.0)
			_recalc_passives()
			hp_changed.emit(hp, max_hp)
			stats_changed.emit()
			inventory_changed.emit()
			upgrade_applied.emit("totem")
			RogueAudio.play("use_totem", -2.0, 1.0, 0.0)
			trigger_camera_shake.emit(8.5)
			totem_activated.emit(hp)
			return
	hp_changed.emit(hp, max_hp)
	trigger_camera_shake.emit(6.5)
	if hp <= 0:
		finish_game(false)


func heal(amount: int) -> void:
	if is_game_over:
		return
	var prev := hp
	hp = mini(max_hp, hp + amount)
	if hp != prev:
		hp_changed.emit(hp, max_hp)


func register_damage(amount: int) -> void:
	if amount > 0:
		total_damage += amount


func register_kill(damage_num: int = 0) -> void:
	kills += 1
	if damage_num > 0:
		total_damage += damage_num
	stats_changed.emit()


func apply_poison(duration: float = 4.0, dps: int = 1) -> void:
	if is_game_over or boss_victory_pending:
		return
	poison_timer = maxf(poison_timer, duration)
	_poison_dps = maxi(_poison_dps, dps)
	poison_changed.emit(poison_timer)


func _apply_poison_tick(dmg: int) -> void:
	if is_game_over or boss_victory_pending or hp <= 1:
		return
	var actual: int = mini(dmg, hp - 1)
	if actual <= 0:
		return
	hp -= actual
	hp_changed.emit(hp, max_hp)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		spawn_floating_text.emit(player.global_position + Vector2(0, -14), "-%d 剧毒" % actual, Color(0.38, 0.94, 0.35))


func update_time(delta: float) -> void:
	if is_game_over:
		return
	if enemy_freeze_timer > 0.0:
		enemy_freeze_timer = maxf(0.0, enemy_freeze_timer - delta)
		enemy_freeze_changed.emit(enemy_freeze_timer)

	if poison_timer > 0.0:
		poison_timer = maxf(0.0, poison_timer - delta)
		_poison_tick_timer += delta
		if _poison_tick_timer >= 1.0:
			_poison_tick_timer -= 1.0
			_apply_poison_tick(_poison_dps)
		if poison_timer <= 0.0:
			_poison_tick_timer = 0.0
			_poison_dps = 1
		poison_changed.emit(poison_timer)

	elapsed_time = minf(get_match_duration(), elapsed_time + delta)
	current_wave = 1 + int(get_mc_elapsed_time() / 120.0)


func finish_game(victory: bool) -> void:
	if is_game_over:
		return
	is_game_over = true
	is_victory = victory
	_modal_queue.clear()
	_active_modal = ""
	last_run_unlocks.clear()
	if victory:
		_process_victory_unlocks()
	if victory and not _boss_diamonds_granted:
		_boss_diamonds_granted = true
		add_diamonds(get_victory_diamond_reward())
	game_finished.emit(victory)


func _process_victory_unlocks() -> void:
	var unlocked_any: bool = false
	if game_mode == "normal":
		if not is_mode_unlocked("fast"):
			unlocked_modes["fast"] = true
			last_run_unlocks.append("快速模式（10分钟双倍速）")
			unlocked_any = true
		if not is_character_unlocked("ari"):
			unlocked_characters["ari"] = true
			last_run_unlocks.append("新角色：Ari（伐木工）")
			unlocked_any = true
	elif game_mode == "fast":
		if not is_character_unlocked("efe"):
			unlocked_characters["efe"] = true
			last_run_unlocks.append("新角色：Efe（长矛手）")
			unlocked_any = true
	if unlocked_any:
		save_data()
		unlocks_changed.emit()


func get_weapon_level(weapon_id: String) -> int:
	return weapons.get(weapon_id, 0)


func get_passive_level(passive_id: String) -> int:
	return passives.get(passive_id, 0)


func _get_effective_slot_limit(equipped: Dictionary, defs: Dictionary, slot_limit: int, blocked_ids: Dictionary = {}) -> int:
	if blocked_ids.is_empty():
		return slot_limit
	var pool_ids: Dictionary = {}
	for k: String in equipped.keys():
		pool_ids[k] = true
	for d_id: String in defs.keys():
		if not blocked_ids.has(d_id):
			pool_ids[d_id] = true
	return mini(slot_limit, pool_ids.size())


func are_all_equipped_max(equipped: Dictionary, defs: Dictionary, slot_limit: int, blocked_ids: Dictionary = {}) -> bool:
	var effective_cap: int = _get_effective_slot_limit(equipped, defs, slot_limit, blocked_ids)
	if equipped.size() < effective_cap:
		return false
	for item_id: String in equipped.keys():
		if EVOLUTION_DEFS.has(item_id):
			if int(equipped[item_id]) < int(EVOLUTION_DEFS[item_id]["max_level"]):
				return false
			continue
		if not defs.has(item_id):
			continue
		if int(equipped[item_id]) < int(defs[item_id]["max_level"]):
			return false
	return true


func _collect_category_options(category: String, equipped: Dictionary, defs: Dictionary, slot_limit: int, allow_replace: bool, blocked_ids: Dictionary = {}) -> Array:
	var result: Array = []
	var all_max: bool = are_all_equipped_max(equipped, defs, slot_limit, blocked_ids)
	var replace_pool: Array = []
	for eq_id: String in equipped.keys():
		if is_evolution_item(eq_id):
			continue
		replace_pool.append(eq_id)
	replace_pool.shuffle()
	var replace_idx: int = 0

	for item_id: String in defs.keys():
		var def: Dictionary = defs[item_id]
		var max_lv: int = int(def["max_level"])
		if equipped.has(item_id):
			var lv: int = int(equipped[item_id])
			if lv < max_lv:
				var next_lv: int = lv + 1
				var disp: Dictionary = get_item_display_info(category, item_id, next_lv)
				result.append({
					"type": category,
					"action": "upgrade",
					"id": item_id,
					"name": disp["name"],
					"icon": disp["icon"],
					"current_level": lv,
					"next_level": next_lv,
					"is_new": false,
					"is_replace": false,
					"desc": disp["desc"]
				})
		else:
			if blocked_ids.has(item_id):
				continue
			if equipped.size() < slot_limit:
				var disp_new: Dictionary = get_item_display_info(category, item_id, 1)
				result.append({
					"type": category,
					"action": "unlock",
					"id": item_id,
					"name": disp_new["name"],
					"icon": disp_new["icon"],
					"current_level": 0,
					"next_level": 1,
					"is_new": true,
					"is_replace": false,
					"desc": disp_new["desc"]
				})
			elif allow_replace and all_max and not replace_pool.is_empty():
				var replace_id: String = replace_pool[replace_idx % replace_pool.size()]
				replace_idx += 1
				var old_lv: int = int(equipped.get(replace_id, 1))
				var old_name: String = get_item_display_info(category, replace_id, old_lv)["name"] as String
				var disp_rep: Dictionary = get_item_display_info(category, item_id, max_lv)
				result.append({
					"type": category,
					"action": "replace",
					"id": item_id,
					"replace_id": replace_id,
					"replace_name": old_name,
					"name": disp_rep["name"],
					"icon": disp_rep["icon"],
					"current_level": 0,
					"next_level": max_lv,
					"is_new": false,
					"is_replace": true,
					"desc": "【满级替换】直接获得满级 Lv.%d，并替换掉「%s」" % [max_lv, old_name]
				})
	return result


func is_all_equipment_maxed() -> bool:
	return are_all_equipped_max(weapons, WEAPON_DEFS, MAX_WEAPON_SLOTS, get_blocked_base_items("weapon")) and are_all_equipped_max(passives, PASSIVE_DEFS, MAX_PASSIVE_SLOTS, get_blocked_base_items("passive"))


func _get_enchant_slot_targets() -> Array[Dictionary]:
	var slot_targets: Array[Dictionary] = []
	if weapons.has("sword"):
		var disp_s: Dictionary = get_item_display_info("weapon", "sword", get_weapon_level("sword"))
		slot_targets.append({"slot": "sword", "target": "sword", "name": disp_s["name"], "icon": disp_s["icon"]})
	if weapons.has("axe"):
		var disp_a: Dictionary = get_item_display_info("weapon", "axe", get_weapon_level("axe"))
		slot_targets.append({"slot": "axe", "target": "axe", "name": disp_a["name"], "icon": disp_a["icon"]})
	if weapons.has("spear"):
		var disp_sp: Dictionary = get_item_display_info("weapon", "spear", get_weapon_level("spear"))
		slot_targets.append({"slot": "spear", "target": "spear", "name": disp_sp["name"], "icon": disp_sp["icon"]})
	if weapons.has("ranged"):
		var disp_r: Dictionary = get_item_display_info("weapon", "ranged", get_weapon_level("ranged"))
		var r_target: String = "ranged_crossbow" if is_crossbow_equipped() else "ranged_bow"
		slot_targets.append({"slot": "ranged", "target": r_target, "name": disp_r["name"], "icon": disp_r["icon"]})
	if passives.has("armor"):
		var disp_p: Dictionary = get_item_display_info("passive", "armor", get_passive_level("armor"))
		slot_targets.append({"slot": "armor", "target": "armor", "name": disp_p["name"], "icon": disp_p["icon"]})
	return slot_targets


func are_all_enchantable_items_enchanted() -> bool:
	for st: Dictionary in _get_enchant_slot_targets():
		if get_item_enchant(str(st["slot"])) == "":
			return false
	return true


func _collect_enchant_options() -> Array:
	if not is_all_equipment_maxed():
		return []
	var slot_targets: Array[Dictionary] = _get_enchant_slot_targets()

	var result: Array = []
	for st: Dictionary in slot_targets:
		var slot_id: String = st["slot"]
		var target_key: String = st["target"]
		var cur_enc: String = get_item_enchant(slot_id)
		for eid: String in ENCHANT_DEFS.keys():
			var edef: Dictionary = ENCHANT_DEFS[eid]
			var valid_targets: Array = edef["targets"]
			if not valid_targets.has(target_key):
				continue
			if cur_enc == eid:
				continue
			var is_rep: bool = cur_enc != ""
			var old_name: String = str(ENCHANT_DEFS[cur_enc]["name"]) if is_rep and ENCHANT_DEFS.has(cur_enc) else ""
			var desc_txt: String = edef["desc"]
			if is_rep:
				desc_txt = "【附魔替换】将「%s」原有附魔「%s」替换为「%s」：%s" % [st["name"], old_name, edef["name"], edef["desc"]]
			else:
				desc_txt = "【附魔台】为「%s」附魔：%s" % [st["name"], edef["desc"]]
			result.append({
				"type": "enchant",
				"action": "replace_enchant" if is_rep else "apply_enchant",
				"id": eid,
				"target_slot": slot_id,
				"target_name": st["name"],
				"target_icon": st["icon"],
				"name": "%s：%s" % [st["name"], edef["name"]],
				"enchant_name": edef["name"],
				"icon": edef["icon"],
				"badge_icon": edef["badge_icon"],
				"old_enchant_id": cur_enc,
				"old_enchant_name": old_name,
				"enchant_color": edef["color"],
				"current_level": 1 if is_rep else 0,
				"next_level": 1,
				"is_new": not is_rep,
				"is_replace": is_rep,
				"weight": 1.45,
				"desc": desc_txt
			})
	return result


func _pick_weighted_option(pool: Array) -> int:
	var total_w: float = 0.0
	for item: Dictionary in pool:
		total_w += float(item.get("weight", 1.0))
	if total_w <= 0.0:
		return 0
	var roll: float = randf() * total_w
	var acc: float = 0.0
	for i in range(pool.size()):
		acc += float((pool[i] as Dictionary).get("weight", 1.0))
		if roll <= acc:
			return i
	return pool.size() - 1


func _option_identity(opt: Dictionary) -> String:
	return "%s:%s:%s:%s" % [opt.get("type", ""), opt.get("id", ""), opt.get("target_slot", ""), opt.get("replace_id", "")]


func _update_chest_sim_slots(chosen: Dictionary, sim_weapons: Dictionary, sim_passives: Dictionary) -> void:
	var c_type: String = str(chosen.get("type", ""))
	var oid: String = str(chosen.get("id", ""))
	if c_type == "evolution":
		var ca: Dictionary = chosen.get("consume_a", {})
		var cb: Dictionary = chosen.get("consume_b", {})
		for cons: Dictionary in [ca, cb]:
			var cid: String = str(cons.get("id", ""))
			if cid == "":
				continue
			if str(cons.get("category", "weapon")) == "weapon":
				sim_weapons.erase(cid)
			else:
				sim_passives.erase(cid)
		var edef: Dictionary = EVOLUTION_DEFS.get(oid, {})
		if str(edef.get("kind", "")) == "passive_passive":
			sim_passives[oid] = 1
		else:
			sim_weapons[oid] = 1
	elif c_type == "weapon":
		if str(chosen.get("action", "")) == "replace":
			sim_weapons.erase(str(chosen.get("replace_id", "")))
		sim_weapons[oid] = 1
	elif c_type == "passive":
		if str(chosen.get("action", "")) == "replace":
			sim_passives.erase(str(chosen.get("replace_id", "")))
		sim_passives[oid] = 1


func _filter_chest_conflicts(pool: Array, chosen: Dictionary, sim_weapons: Dictionary, sim_passives: Dictionary) -> Array:
	_update_chest_sim_slots(chosen, sim_weapons, sim_passives)
	var c_type: String = str(chosen.get("type", ""))
	var c_action: String = str(chosen.get("action", ""))
	var ca_id: String = str((chosen.get("consume_a", {}) as Dictionary).get("id", ""))
	var cb_id: String = str((chosen.get("consume_b", {}) as Dictionary).get("id", ""))
	var evo_id: String = str(chosen.get("id", ""))
	var c_slot: String = str(chosen.get("target_slot", ""))
	var r_id: String = str(chosen.get("replace_id", ""))
	var full_w: bool = sim_weapons.size() >= MAX_WEAPON_SLOTS
	var full_p: bool = sim_passives.size() >= MAX_PASSIVE_SLOTS

	var kept: Array = []
	for item: Dictionary in pool:
		var itype: String = str(item.get("type", ""))
		var iaction: String = str(item.get("action", ""))
		var iid: String = str(item.get("id", ""))
		var rid: String = str(item.get("replace_id", ""))
		var tid: String = str(item.get("target_slot", ""))

		if c_type == "evolution" and (iid == evo_id or iid == ca_id or iid == cb_id or rid == ca_id or rid == cb_id or tid == ca_id or tid == cb_id):
			continue
		elif c_type == "enchant" and c_slot != "" and (tid == c_slot or rid == c_slot):
			continue
		elif c_action == "replace" and ((r_id != "" and (rid == r_id or tid == r_id)) or (iaction == "replace" and iid == evo_id)):
			continue
		# 多连抽宝箱若剩余空槽已被前面奖励占满，立即过滤其余未拥有新装备以防收下时被吞
		if full_w and itype == "weapon" and iaction != "replace" and not sim_weapons.has(iid):
			continue
		if full_p and itype == "passive" and iaction != "replace" and not sim_passives.has(iid):
			continue
		kept.append(item)
	return kept


func roll_upgrade_options(count: int = 3, allow_replace: bool = true, prev_options: Array = [], unique_chest_slots: bool = false, source: String = "levelup") -> Array:
	var pool: Array = []
	var maxed: bool = is_all_equipment_maxed()
	var can_replace: bool = allow_replace and maxed
	var blocked_weapons: Dictionary = get_blocked_base_items("weapon")
	var blocked_passives: Dictionary = get_blocked_base_items("passive")
	pool.append_array(_collect_category_options("weapon", weapons, WEAPON_DEFS, MAX_WEAPON_SLOTS, can_replace, blocked_weapons))
	pool.append_array(_collect_category_options("passive", passives, PASSIVE_DEFS, MAX_PASSIVE_SLOTS, can_replace, blocked_passives))
	if maxed:
		pool.append_array(_collect_enchant_options())

	var evo_opts: Array = get_available_evolutions()
	evo_opts.shuffle()
	var sim_weapons: Dictionary = weapons.duplicate()
	var sim_passives: Dictionary = passives.duplicate()

	var avoid_keys: Dictionary = {}
	for prev: Dictionary in prev_options:
		if prev.get("type", "") != "consumable":
			avoid_keys[_option_identity(prev)] = true
	var fallback_pool: Array = []
	if not avoid_keys.is_empty():
		var fresh_pool: Array = []
		for item: Dictionary in pool:
			if avoid_keys.has(_option_identity(item)):
				fallback_pool.append(item)
			else:
				fresh_pool.append(item)
		pool = fresh_pool

	if maxed:
		_rebalance_maxed_weights(pool)
		_rebalance_maxed_weights(fallback_pool)

	pool.shuffle()
	fallback_pool.shuffle()
	var picked: Array = []

	# 每次开局的首次升级，默认必定出现《护甲护体》被动
	if source == "levelup" and _first_upgrade_pending and not passives.has("armor") and passives.size() < MAX_PASSIVE_SLOTS:
		for i in range(pool.size()):
			var cand: Dictionary = pool[i]
			if cand.get("type", "") == "passive" and cand.get("id", "") == "armor":
				picked.append(cand)
				pool.remove_at(i)
				break

	# 双通道合成注入：宝箱优先必出（多连抽可顺带合成全套达标配方），升级三选一低概率偶发刷出
	if source == "chest" and not evo_opts.is_empty():
		for evo: Dictionary in evo_opts:
			if picked.size() >= count:
				break
			picked.append(evo)
			if unique_chest_slots:
				pool = _filter_chest_conflicts(pool, evo, sim_weapons, sim_passives)
				fallback_pool = _filter_chest_conflicts(fallback_pool, evo, sim_weapons.duplicate(), sim_passives.duplicate())
				if maxed:
					_rebalance_maxed_weights(pool)
					_rebalance_maxed_weights(fallback_pool)
	elif source == "levelup" and not evo_opts.is_empty() and randf() < LEVELUP_EVOLUTION_CHANCE:
		var chosen_evo: Dictionary = evo_opts[0]
		for evo: Dictionary in evo_opts:
			if not avoid_keys.has(_option_identity(evo)):
				chosen_evo = evo
				break
		if picked.size() < count:
			picked.append(chosen_evo)

	# 满级满配且可附魔物品均已附魔过、血量未满时，升级三选一保底出现 1 个可回血道具
	if source == "levelup" and maxed and are_all_enchantable_items_enchanted() and hp < max_hp and picked.size() < count:
		picked.append(_make_heal_supply_option())

	while picked.size() < count and (not pool.is_empty() or not fallback_pool.is_empty()):
		if pool.is_empty():
			pool = fallback_pool
			fallback_pool = []
		var pick_idx: int = _pick_weighted_option(pool) if maxed else 0
		var chosen: Dictionary = pool[pick_idx]
		pool.remove_at(pick_idx)
		picked.append(chosen)
		if unique_chest_slots:
			pool = _filter_chest_conflicts(pool, chosen, sim_weapons, sim_passives)
			if maxed:
				_rebalance_maxed_weights(pool)

	picked.shuffle()

	while picked.size() < count:
		picked.append(_make_heal_supply_option())
	return picked


func _make_heal_supply_option() -> Dictionary:
	return {
		"type": "consumable",
		"action": "heal",
		"id": "emergency_apple",
		"name": "附魔金苹果补给",
		"icon": "res://assets/textures/items/apple_golden.png",
		"current_level": 0,
		"next_level": 1,
		"is_new": false,
		"is_replace": false,
		"desc": "恢复 6 点生命值，整备状态再战尸潮"
	}


func _rebalance_maxed_weights(target_pool: Array) -> void:
	if target_pool.is_empty():
		return
	var enc_n: int = 0
	var rep_n: int = 0
	for item: Dictionary in target_pool:
		if item.get("type", "") == "enchant":
			enc_n += 1
		elif item.get("action", "") == "replace":
			rep_n += 1
	var enc_w: float = 1.38 / float(maxi(1, enc_n))
	var rep_w: float = 1.00 / float(maxi(1, rep_n))
	for item: Dictionary in target_pool:
		if item.get("type", "") == "enchant":
			item["weight"] = enc_w
		elif item.get("action", "") == "replace":
			item["weight"] = rep_w
		else:
			item["weight"] = 1.0


func _roll_chest_rewards() -> Array:
	var r: float = randf()
	var draw_count: int = 1 if r < 0.45 else (3 if r < 0.80 else 5)
	return roll_upgrade_options(draw_count, is_all_equipment_maxed(), [], true, "chest")


func open_treasure_chest() -> void:
	if is_game_over:
		return
	RogueAudio.play("chest_open", -3.0, 1.0, 0.03)
	if _active_modal == "":
		enqueue_modal("chest", _roll_chest_rewards())
	else:
		# 排队中延后至实际出队弹出时再按最新状态抽选，避免重复或吞奖励
		enqueue_modal("chest", null)


func apply_upgrade(option: Dictionary, check_overflow: bool = true) -> void:
	var oid: String = option["id"]
	var otype: String = option["type"]
	var action: String = option.get("action", "upgrade")

	if otype == "evolution":
		if not EVOLUTION_DEFS.has(oid):
			return
		var edef_evo: Dictionary = EVOLUTION_DEFS[oid]
		var ca: Dictionary = option.get("consume_a", {})
		var cb: Dictionary = option.get("consume_b", {})
		var a_id: String = str(ca.get("id", ""))
		var a_cat: String = str(ca.get("category", "weapon"))
		var b_id: String = str(cb.get("id", ""))
		var b_cat: String = str(cb.get("category", "passive"))
		if a_cat == "weapon":
			weapons.erase(a_id)
		else:
			passives.erase(a_id)
		enchants.erase(a_id)
		if b_cat == "weapon":
			weapons.erase(b_id)
		else:
			passives.erase(b_id)
		enchants.erase(b_id)
		var is_passive_evo: bool = str(edef_evo.get("kind", "")) == "passive_passive"
		if is_passive_evo:
			passives[oid] = 1
			heal(6)
		else:
			weapons[oid] = 1
		_recalc_passives()
		weapons_changed.emit()
		RogueAudio.play("levelup", -4.0, 1.18, 0.0)
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			spawn_floating_notice.emit(player.global_position + Vector2(0, -24), "二合一：%s" % str(option.get("name", "")), Color(1.0, 0.84, 0.28), str(option.get("icon", "")))

	elif otype == "weapon":
		var max_lv: int = int(WEAPON_DEFS[oid]["max_level"])
		if action == "replace":
			var old_wid: String = option.get("replace_id", "")
			if old_wid != "":
				weapons.erase(old_wid)
				enchants.erase(old_wid)
			weapons[oid] = max_lv
		else:
			if not weapons.has(oid) and weapons.size() >= MAX_WEAPON_SLOTS:
				return
			weapons[oid] = mini(max_lv, get_weapon_level(oid) + 1)
		weapons_changed.emit()

	elif otype == "passive":
		var max_lv: int = int(PASSIVE_DEFS[oid]["max_level"])
		if action == "replace":
			var old_pid: String = option.get("replace_id", "")
			if old_pid != "":
				var old_lv: int = int(passives.get(old_pid, 0))
				passives.erase(old_pid)
				enchants.erase(old_pid)
				if old_pid == "vitality":
					max_hp = maxi(2, max_hp - old_lv * 2)
					hp = mini(hp, max_hp)
					hp_changed.emit(hp, max_hp)
			passives[oid] = max_lv
			_recalc_passives()
			if oid == "vitality":
				max_hp += max_lv * 2
				heal(max_lv * 2)
				hp_changed.emit(hp, max_hp)
		else:
			if not passives.has(oid) and passives.size() >= MAX_PASSIVE_SLOTS:
				return
			passives[oid] = mini(max_lv, get_passive_level(oid) + 1)
			_recalc_passives()
			if oid == "vitality":
				max_hp += 2
				heal(4)
				hp_changed.emit(hp, max_hp)

	elif otype == "enchant":
		var target_slot: String = str(option.get("target_slot", ""))
		if target_slot != "" and (weapons.has(target_slot) or passives.has(target_slot)):
			enchants[target_slot] = oid
			if oid == "mending":
				_mending_xp_acc = 0

	elif otype == "consumable":
		heal(6)

	upgrade_applied.emit(oid)
	inventory_changed.emit()
	stats_changed.emit()

	if check_overflow and _active_modal == "" and xp >= xp_to_next and not is_game_over:
		call_deferred("_check_overflow_xp")


func _check_overflow_xp() -> void:
	if xp >= xp_to_next and not is_game_over:
		add_xp(0)


func _recalc_passives() -> void:
	var cdef: Dictionary = get_character_def()
	var base_spd: float = float(cdef.get("base_speed_mult", 1.0))
	var base_mag: float = float(cdef.get("base_pickup_mult", 1.0))
	speed_mult = base_spd * (1.0 + 0.12 * get_passive_level("swiftness"))
	cooldown_mult = maxf(0.45, pow(0.93, float(get_passive_level("haste"))))
	damage_mult = 1.0 + 0.15 * get_passive_level("might")
	var area_lv: int = clampi(int(get_passive_level("area_boost")), 0, PASSIVE_STEP_BONUSES_10_30.size() - 1)
	var wis_lv: int = clampi(int(get_passive_level("wisdom")), 0, PASSIVE_STEP_BONUSES_10_30.size() - 1)
	area_mult = 1.0 + PASSIVE_STEP_BONUSES_10_30[area_lv]
	pickup_radius_mult = base_mag * (1.0 + 0.35 * get_passive_level("magnet"))
	xp_gain_mult = (1.0 + PASSIVE_STEP_BONUSES_10_30[wis_lv]) * (1.45 if is_fast_mode() else 1.0)
	var armor_lv: int = get_passive_level("armor")
	if armor_lv > 0:
		armor_reduction = int(get_armor_tier_info(armor_lv)["reduction"])
	else:
		armor_reduction = 0


func format_time(seconds: float) -> String:
	var s: int = maxi(0, int(ceil(seconds)))
	var mins: int = s / 60
	var secs: int = s % 60
	return "%02d:%02d" % [mins, secs]
