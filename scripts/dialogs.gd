class_name Dialogs
## Conversations with people. Every person has pages; a page has a text and
## options. An option leads to another page ("goto"), does something ("action")
## or closes the window when it has neither. Quests will be added here too.

## People of the village who are built the same way: actions first, then topics
## that each lead to a page of text.
const TALKS := {
	"merchant": {"actions": ["trade"], "topics": ["who", "roads", "gamble"]},
	"smith": {"actions": ["trade"], "topics": ["who", "iron", "order"]},
	"elder": {"actions": [], "topics": ["who", "tithe", "collector", "missing"]},
	"hunter": {"actions": [], "topics": ["who", "forest", "camp"]},
}

static var PEOPLE := _people()

const MONK := {
	"monk": {
		"start": {"text": "dialog.monk.hello", "options": [
			{"text": "dialog.monk.ask_identify", "action": "identify"},
			{"text": "dialog.monk.ask_who", "goto": "who"},
			{"text": "dialog.monk.ask_order", "goto": "order"},
			{"text": "dialog.monk.ask_missing", "goto": "missing"},
			{"text": "dialog.bye"},
		]},
		"who": {"text": "dialog.monk.who", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"order": {"text": "dialog.monk.order", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"missing": {"text": "dialog.monk.missing", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"identified": {"text": "dialog.monk.identified", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
		"nothing": {"text": "dialog.monk.nothing", "options": [{"text": "dialog.back", "goto": "start"}, {"text": "dialog.bye"}]},
	},
}


static func _people() -> Dictionary:
	var result := MONK.duplicate(true)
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
	return result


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
	return ["start", {}]
