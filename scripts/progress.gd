class_name Progress
## Levels, attribute points and skills. A "build" is the part of a character that
## is sent to the host: { level, stats: { name: points }, skills: { id: rank } }

const STATS: Array[String] = ["strength", "dexterity", "vitality", "energy"]
const STAT_POINTS := 5
const MAX_LEVEL := 100000
const MAX_RANK := 20
## Legendary items: cost with the hood, cooldown with the gloves.
const CHEAPER := 0.7
const QUICKER := 0.6
const LIFE_PER_LEVEL := 2.0
## Effects of one attribute point.
const DAMAGE_PER_MAIN := 1.0
const ARMOR_PER_STRENGTH := 0.5
const CRIT_PER_DEXTERITY := 0.12
const SPEED_PER_DEXTERITY := 0.25
const MAX_ATTACK_SPEED := 75.0
const LIFE_PER_VITALITY := 2.0
const RESOURCE_PER_ENERGY := 0.5
const REGEN_PER_ENERGY := 1.0
## Each rank adds this part of the base power, less and less above rank 10.
const RANK_POWER := 0.14

## Skill tree: three branches with three places each. Only the first place of each
## branch exists in version 0.1.
const BRANCHES := {
	"warrior": {"arms": ["whirlwind", "", ""], "shouts": ["war_cry", "", ""], "motion": ["leap", "", ""]},
	"rogue": {"archery": ["multishot", "", ""], "daggers": ["lunge", "", ""], "poisons": ["poison_cloud", "", ""]},
}
const SKILLS := {
	"whirlwind": {"hero": "warrior", "kind": "spin", "weapon": "weapon", "power": 0.75, "hits": 3, "radius": 2.9, "cost": 18.0, "cooldown": 0.0},
	"war_cry": {"hero": "warrior", "kind": "buff", "power": 15.0, "radius": 14.0, "time": 10.0, "cost": 0.0, "gain": 10.0, "cooldown": 8.0},
	"leap": {"hero": "warrior", "kind": "leap", "weapon": "weapon", "power": 1.4, "radius": 2.8, "range": 8.0, "range_per_rank": 0.4, "max_range": 16.0, "time": 0.45, "cost": 22.0, "cooldown": 1.2},
	"multishot": {"hero": "rogue", "kind": "arrows", "weapon": "offhand", "power": 0.7, "rank_power": 0.05, "arrows": 3, "max_arrows": 12, "angle": 11.0, "cost": 26.0, "cooldown": 0.4},
	"lunge": {"hero": "rogue", "kind": "lunge", "weapon": "weapon", "power": 2.4, "width": 0.45, "range": 5.5, "time": 0.2, "cost": 24.0, "cooldown": 0.8},
	"poison_cloud": {"hero": "rogue", "kind": "cloud", "weapon": "weapon", "power": 0.55, "radius": 2.8, "range": 12.0, "time": 5.0, "cost": 36.0, "cooldown": 2.0},
}


static func new_build() -> Dictionary:
	# The extra points come from the testing tools only.
	return {"level": 1, "stats": {}, "skills": {}, "extra_stats": 0, "extra_skills": 0}


## Experience needed to reach the next level. There is no last level.
static func xp_needed(level: int) -> float:
	return roundf(50.0 * pow(level, 1.7) + 10.0)


static func free_stat_points(build: Dictionary) -> int:
	return (build.level - 1) * STAT_POINTS + build.extra_stats - _sum(build.stats)


## One skill point per level, including the first.
static func free_skill_points(build: Dictionary) -> int:
	return build.level + build.extra_skills - _sum(build.skills)


static func _sum(points: Dictionary) -> int:
	var total := 0
	for value: int in points.values():
		total += value
	return total


## Clean copy of a build from a file or another player. Points that cannot have
## been earned at that level are refused as a whole.
static func sanitize(raw: Variant, hero: String) -> Dictionary:
	var build := new_build()
	if not raw is Dictionary:
		return build
	build.level = clampi(_whole(raw.get("level"), 1), 1, MAX_LEVEL)
	build.extra_stats = clampi(_whole(raw.get("extra_stats"), 0), 0, MAX_LEVEL)
	build.extra_skills = clampi(_whole(raw.get("extra_skills"), 0), 0, MAX_LEVEL)
	if raw.get("stats") is Dictionary:
		for stat in STATS:
			var points := clampi(_whole(raw.stats.get(stat), 0), 0, MAX_LEVEL * STAT_POINTS)
			if points > 0:
				build.stats[stat] = points
	if raw.get("skills") is Dictionary:
		for id: String in SKILLS:
			var rank := clampi(_whole(raw.skills.get(id), 0), 0, MAX_RANK)
			if rank > 0 and SKILLS[id].hero == hero:
				build.skills[id] = rank
	if free_stat_points(build) < 0:
		build.stats = {}
	if free_skill_points(build) < 0:
		build.skills = {}
	return build


static func _whole(value: Variant, default: int) -> int:
	return int(value) if (value is float or value is int) and is_finite(value) else default


## Adds level and attributes to the sums calculated from equipment.
static func apply(sum: Dictionary, hero: String, build: Dictionary) -> void:
	var strength: int = build.stats.get("strength", 0)
	var dexterity: int = build.stats.get("dexterity", 0)
	var energy: int = build.stats.get("energy", 0)
	sum.max_life += (build.level - 1) * LIFE_PER_LEVEL + build.stats.get("vitality", 0) * LIFE_PER_VITALITY
	sum.damage_percent += build.stats.get(Data.HEROES[hero].main_stat, 0) * DAMAGE_PER_MAIN
	sum.armor += strength * ARMOR_PER_STRENGTH
	sum.crit = minf(sum.crit + dexterity * CRIT_PER_DEXTERITY, Items.CAPS.crit)
	sum.attack_speed = minf(dexterity * SPEED_PER_DEXTERITY, MAX_ATTACK_SPEED)
	sum.max_resource += energy * RESOURCE_PER_ENERGY
	## Faster focus, slower loss of fury.
	sum.resource_factor = 1.0 + energy * REGEN_PER_ENERGY / 100.0


static func rank_factor(id: String, rank: int) -> float:
	return 1.0 + SKILLS[id].get("rank_power", RANK_POWER) * (minf(rank - 1, 9) + maxf(rank - 10, 0) * 0.5)


## How far a skill reaches at a rank; the leap grows with points.
static func reach(id: String, rank: int) -> float:
	var skill: Dictionary = SKILLS[id]
	return minf(skill.get("range", 12.0) + skill.get("range_per_rank", 0.0) * maxf(rank - 1, 0), skill.get("max_range", 99.0))


## Seconds a skill keeps the hero busy before the next one; the cyclone chains
## its spins while the key is held.
static func busy_time(skill: Dictionary) -> float:
	return 0.18 * skill.hits - 0.04 if skill.kind == "spin" else 0.25


static func arrow_count(rank: int) -> int:
	return mini(SKILLS.multishot.arrows + rank - 1, SKILLS.multishot.max_arrows)


## Degrees between arrows; a large volley is packed more tightly.
## The further away the aim, the closer together they fly.
static func arrow_step(rank: int, distance := 0.0) -> float:
	var focus := lerpf(1.0, 0.2, clampf(inverse_lerp(2.5, 11.0, distance), 0.0, 1.0))
	return minf(SKILLS.multishot.angle, 100.0 / (arrow_count(rank) - 1)) * focus


## Skill data as changed by legendary items.
static func shape(id: String, totals: Dictionary) -> Dictionary:
	var skill: Dictionary = SKILLS[id]
	var powers: Dictionary = totals.get("powers", {})
	if powers.is_empty():
		return skill
	skill = skill.duplicate()
	if powers.has("penitent_hood"):
		skill.cost *= CHEAPER
	if powers.has("thiefs_hands"):
		skill.cooldown *= QUICKER
	if id == "whirlwind" and powers.has("widowmaker"):
		skill.hits += 2
		skill.radius += 0.8
	if id == "poison_cloud" and powers.has("plague_sisters"):
		skill.radius *= 1.5
		skill.power *= 1.5
	if id == "leap" and powers.has("dead_bell"):
		skill.shocks = 2
	return skill


## Percent of extra damage from the war cry.
static func buff_power(rank: int) -> float:
	return SKILLS.war_cry.power + (rank - 1) * 2.0


## Attack description understood by Combat and Items.attack_damage.
static func as_attack(id: String, rank: int, totals := {}) -> Dictionary:
	var skill := shape(id, totals)
	return {
		"type": {"arrows": "arrow", "lunge": "thrust"}.get(skill.kind, "melee"), "weapon": skill.weapon,
		"power": skill.power * rank_factor(id, rank),
		# The lunge pierces everyone on the way and a little further.
		"range": {"arrows": 20.0, "lunge": skill.get("range", 0.0) + 1.5}.get(skill.kind, skill.get("radius", 2.5)),
		"arc": 360.0, "speed": 22.0, "width": skill.get("width", 0.3), "max_hits": 99,
		"pierce": totals.get("powers", {}).has("poachers_pride"),
		"knockback": {"spin": 1.0, "leap": 7.0, "lunge": 3.0, "arrows": 1.5, "cloud": 0.0}[skill.kind], "gain": 0.0,
	}


## Lines of the skill tooltip: [text, color].
static func describe(id: String, build: Dictionary, totals: Dictionary) -> Array[Array]:
	var skill := shape(id, totals)
	var rank: int = build.skills.get(id, 0)
	var lines: Array[Array] = [[Lang.t("skill." + id), Color("e6d3a3")]]
	for line in Lang.t("skill_text." + id).split("\n"):
		lines.append([line, UiStyle.TEXT])
	for shown: int in ([maxi(rank, 1)] if rank == 0 or rank >= MAX_RANK else [rank, rank + 1]):
		lines.append([Lang.t("skill.rank", {"rank": shown}), UiStyle.GOLD if shown == rank else UiStyle.TEXT_DIM])
		lines.append([_numbers(id, shown, totals), Color("8fb0f0") if shown == rank else UiStyle.TEXT_DIM])
	var resource_name := Lang.t("hud." + str(Data.HEROES[skill.hero].resource))
	if skill.get("gain", 0.0) > 0.0:
		lines.append([Lang.t("skill.gain", {"gain": roundi(skill.gain), "resource": resource_name,
				"cooldown": "%.1f" % skill.cooldown}), UiStyle.TEXT_DIM])
	elif skill.cooldown > 0.0:
		lines.append([Lang.t("skill.cost", {"cost": roundi(skill.cost), "resource": resource_name,
				"cooldown": "%.1f" % skill.cooldown}), UiStyle.TEXT_DIM])
	else:
		lines.append([Lang.t("skill.cost_only", {"cost": roundi(skill.cost), "resource": resource_name}), UiStyle.TEXT_DIM])
	if rank > 0:
		lines.append([Lang.t("skill.assign"), UiStyle.TEXT_DIM])
	return lines


static func _numbers(id: String, rank: int, totals: Dictionary) -> String:
	if id == "war_cry":
		return Lang.t("skill.buff", {"power": roundi(buff_power(rank)), "time": roundi(SKILLS[id].time)})
	var damage := Items.attack_damage(as_attack(id, rank, totals), totals)
	if damage.is_empty():
		return Lang.t("skill.no_weapon")
	var text := "%d-%d" % [damage[0], damage[1]]
	match id:
		"whirlwind": return Lang.t("skill.hits", {"damage": text, "count": shape(id, totals).hits})
		"multishot": return Lang.t("skill.arrows", {"damage": text, "count": arrow_count(rank)})
		"poison_cloud": return Lang.t("skill.poison", {"damage": text, "time": roundi(SKILLS[id].time)})
		"leap": return Lang.t("skill.leap", {"damage": text, "range": "%.1f" % reach(id, rank)})
	return Lang.t("skill.damage", {"damage": text})
