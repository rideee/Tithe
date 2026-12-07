class_name Dialogs
## Conversations with people. Every person has pages; a page has a text and
## options. An option leads to another page ("goto"), does something ("action")
## or closes the window when it has neither. An option with "if" is only shown
## while its condition holds (see allowed()). Quests live in Quests.

## People of the village who are built the same way: actions first, then topics
## that each lead to a page of text.
const TALKS := {
	"merchant": {"actions": ["trade"], "topics": ["who", "roads", "gamble"]},
	"smith": {"actions": ["trade"], "topics": ["who", "iron", "order"]},
	"elder": {"actions": [], "topics": ["who", "tithe", "collector", "missing"]},
	"hunter": {"actions": [], "topics": ["who", "forest", "camp"]},
}

const LEDGER := {
	"ledger": {
		"note": {"text": "dialog.ledger.note", "options": [{"text": "dialog.ledger.close"}]},
	},
}

static var PEOPLE := _people()

## Said by the elder himself when he walks up to a hero new to the village
## (World._elder_by_fire): who lives here, the stash, portals and where to start.
const WELCOME := {
	"welcome": {"text": "dialog.elder.welcome", "options": [{"text": "dialog.elder.welcome_go", "goto": "welcome_order"}]},
	"welcome_order": {"text": "dialog.elder.welcome_order", "options": [{"text": "dialog.elder.welcome_people_ask", "goto": "welcome_people"}]},
	"welcome_people": {"text": "dialog.elder.welcome_people", "options": [{"text": "dialog.elder.welcome_stash_ask", "goto": "welcome_stash"}]},
	"welcome_stash": {"text": "dialog.elder.welcome_stash", "options": [{"text": "dialog.elder.welcome_task_ask", "goto": "welcome_task"}]},
	"welcome_task": {"text": "dialog.elder.welcome_task", "options": [{"text": "dialog.elder.welcome_bye"}]},
}

## The elder's quest: stop the tax collector at the tithe barn on the fields.
const ELDER_QUEST := {
	"collector_accepted": {"text": "dialog.elder.collector_accepted", "options": [{"text": "dialog.bye"}]},
	"collector_where": {"text": "dialog.elder.collector_where", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
	"collector_done": {"text": "dialog.elder.collector_done", "options": [{"text": "dialog.bye"}]},
	"missing_accepted": {"text": "dialog.elder.missing_accepted", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
}

const MONK := {
	"monk": {
		# Said by the monk himself the first time a hero comes to the gate.
		"intro": {"text": "dialog.monk.intro", "options": [
			{"text": "dialog.monk.ask_identify", "action": "identify"},
			{"text": "dialog.monk.ask_quest", "goto": "quest", "if": "ring_new"},
			{"text": "dialog.monk.later"},
		]},
		"start": {"text": "dialog.monk.hello", "options": [
			{"text": "dialog.monk.give_ring", "action": "return_ring", "if": "ring_has"},
			{"text": "dialog.monk.keep_ring", "goto": "kept", "if": "ring_has"},
			{"text": "dialog.monk.ask_quest", "goto": "quest", "if": "ring_new"},
			{"text": "dialog.monk.ask_cave", "goto": "cave", "if": "ring_seek"},
			{"text": "dialog.monk.ask_identify", "action": "identify"},
			{"text": "dialog.monk.ask_who", "goto": "who"},
			{"text": "dialog.monk.ask_order", "goto": "order"},
			{"text": "dialog.monk.ask_missing", "goto": "missing"},
			{"text": "dialog.bye"},
		]},
		"quest": {"text": "dialog.monk.quest", "options": [
			{"text": "dialog.monk.accept", "action": "accept_ring"},
			{"text": "dialog.monk.decline", "goto": "start"},
		]},
		"accepted": {"text": "dialog.monk.accepted", "options": [{"text": "dialog.bye"}]},
		"cave": {"text": "dialog.monk.cave", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"kept": {"text": "dialog.monk.kept", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"returned": {"text": "dialog.monk.returned", "options": [{"text": "dialog.bye"}]},
		"who": {"text": "dialog.monk.who", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"order": {"text": "dialog.monk.order", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"missing": {"text": "dialog.monk.missing", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"identified": {"text": "dialog.monk.identified", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"nothing": {"text": "dialog.monk.nothing", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
	},
}


static func _people() -> Dictionary:
	var result := MONK.duplicate(true)
	result.merge(LEDGER)
	for person: String in TALKS:
		var prefix := "dialog.%s." % person
		var options: Array = []
		for action: String in TALKS[person].actions:
			options.append({"text": prefix + "ask_" + action, "action": action})
		var pages := {}
		for topic: String in TALKS[person].topics:
			options.append({"text": prefix + "ask_" + topic, "goto": topic})
			pages[topic] = {"text": prefix + topic, "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]}
		options.append({"text": "dialog.bye"})
		pages["start"] = {"text": prefix + "hello", "options": options}
		result[person] = pages
	result.elder.merge(WELCOME)
	result.elder.merge(ELDER_QUEST)
	# The page about the collector offers his quest; the greeting page takes the report.
	result.elder.collector.options.push_front({"text": "dialog.elder.collector_accept", "action": "accept_collector", "if": "collector_new"})
	result.elder.missing.options.push_front({"text": "dialog.elder.missing_accept", "action": "accept_missing", "if": "missing_new"})
	result.elder.start.options.push_front({"text": "dialog.elder.collector_report", "action": "report_collector", "if": "collector_killed"})
	result.elder.start.options.insert(1, {"text": "dialog.elder.collector_where_ask", "goto": "collector_where", "if": "collector_seek"})
	return result


## Options of a page that can be chosen now.
static func options(person: String, page: String) -> Array:
	return PEOPLE[person][page].options.filter(allowed)


static func allowed(option: Dictionary) -> bool:
	match option.get("if", ""):
		"ring_new": return Quests.stage("ring") == 0
		"ring_seek": return Quests.stage("ring") == 1 and not Quests.has_item("monks_ring")
		"ring_has": return Quests.stage("ring") == 1 and Quests.has_item("monks_ring")
		"collector_new": return Quests.stage("collector") == 0
		"collector_seek": return Quests.stage("collector") == 1
		"collector_killed": return Quests.stage("collector") == Quests.KILLED
		"missing_new": return Quests.stage("missing") == 0
	return true


## Identifies an option that only leads to more text, "" for all others. Those
## texts are greyed out once they have been read.
static func topic(person: String, option: Dictionary) -> String:
	return "%s/%s" % [person, option.goto] if option.has("goto") and option.goto != "start" else ""


## Runs an action. Returns [page to show next, values for its text].
static func run(action: String) -> Array:
	match action:
		"identify":
			var count := Save.inventory.identify_all()
			return ["identified" if count > 0 else "nothing", {"count": count}]
		"accept_ring":
			Quests.start("ring")
			return ["accepted", {}]
		"return_ring":
			Quests.finish("ring")
			return ["returned", Quests.LIST.ring]
		"accept_collector":
			Quests.start("collector")
			return ["collector_accepted", {}]
		"accept_missing":
			Quests.start("missing")
			return ["missing_accepted", {}]
		"report_collector":
			Quests.finish("collector")
			return ["collector_done", Quests.LIST.collector]
	return ["start", {}]
