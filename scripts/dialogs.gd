class_name Dialogs
## Conversations with people. Every person has pages; a page has a text and
## options. An option leads to another page ("goto"), does something ("action")
## or closes the window when it has neither. Quests will be added here too.

const PEOPLE := {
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
