extends Node
## Simple sequential quests. Game code reports events, e.g.
## QuestManager.report("collect", "fish") or QuestManager.report("visit", "fountain").

signal quest_changed(quest: Dictionary, progress: int)
signal quest_completed(quest: Dictionary)

## Extra energy for quests marked "energy".
const ENERGY_REWARD := 30.0
## Places for "visit" quests: map position (tile units) + radius.
const PLACES := {
	"fountain": {"pos": Vector2(30, 30), "radius": 2.4},
	"dock": {"pos": Vector2(23.6, 22.5), "radius": 1.0},
	"bakery": {"pos": Vector2(34.0, 4.5), "radius": 2.2},
	"bench_hill": {"pos": Vector2(40.5, 17.5), "radius": 1.5},
}

const STORY := [
	{"type": "visit", "key": "fountain", "count": 1, "text": "Finde den Brunnen im Park", "score": 100},
	{"type": "collect", "key": "fish", "count": 3, "text": "Sammle %d Fische am See", "score": 150},
	{"type": "pet", "key": "person", "count": 1, "text": "Bleib bei einem Passanten sitzen und lass dich streicheln", "score": 150},
	{"type": "scare", "key": "duck", "count": 3, "text": "Erschrecke %d Enten am See: Spring auf sie zu!", "score": 200, "energy": true},
	{"type": "attack", "key": "person", "count": 3, "text": "Kratz oder beiß %d Fußgänger", "score": 250},
	{"type": "visit", "key": "dock", "count": 1, "text": "Lauf bis ans Ende des Stegs", "score": 150},
	{"type": "collect", "key": "snack", "count": 5, "text": "Sammle %d Dosen Katzenfutter", "score": 200},
	{"type": "visit", "key": "bakery", "count": 1, "text": "Überquere die Straße: Besuche die Bäckerei", "score": 300, "energy": true},
	{"type": "play", "key": "dog", "count": 1, "text": "Spiel mit dem Hund im Park (bleib bei ihm)", "score": 300},
	{"type": "scare", "key": "duck", "count": 5, "text": "Erschrecke %d Enten am See: Spring auf sie zu!", "score": 300},
	{"type": "visit", "key": "bench_hill", "count": 1, "text": "Mach eine Pause auf der Parkbank im Nordosten", "score": 200},
	{"type": "collect", "key": "fish", "count": 6, "text": "Sammle %d Fische", "score": 350, "energy": true},
]

var index := 0
var progress := 0
var current := {}
var completed_count := 0


func start() -> void:
	index = 0
	completed_count = 0
	_set_quest(_quest_for(0))


func report(type: String, key: String, amount: int = 1) -> void:
	if current.is_empty() or not GameState.playing:
		return
	if current.type != type or current.key != key:
		return
	progress += amount
	if progress >= current.count:
		_complete()
	else:
		quest_changed.emit(current, progress)


func is_current(type: String, key: String) -> bool:
	return not current.is_empty() and current.type == type and current.key == key


func target_position() -> Variant:
	if not current.is_empty() and current.type == "visit":
		return PLACES[current.key].pos
	return null


## Called every frame by the game with the player's map position.
func check_visit(map_pos: Vector2) -> void:
	if current.is_empty() or current.type != "visit":
		return
	var place: Dictionary = PLACES[current.key]
	if map_pos.distance_to(place.pos) <= place.radius:
		report("visit", current.key)


func describe(q: Dictionary) -> String:
	var text := tr(q.text)
	if "%d" in text:
		text = text % q.count
	return text


func _complete() -> void:
	var done := current
	completed_count += 1
	GameState.add_score(done.score)
	if done.get("energy", false):
		GameState.add_energy(ENERGY_REWARD)
	quest_completed.emit(done)
	index += 1
	_set_quest(_quest_for(index))


func _set_quest(q: Dictionary) -> void:
	current = q
	progress = 0
	quest_changed.emit(current, progress)


func _quest_for(i: int) -> Dictionary:
	if i < STORY.size():
		return STORY[i].duplicate()
	# Endless mode: generated quests with growing targets.
	var round_no := i - STORY.size() + 1
	var kinds := [
		{"type": "collect", "key": "fish", "text": "Sammle %d Fische"},
		{"type": "scare", "key": "duck", "text": "Erschrecke %d Enten am See: Spring auf sie zu!"},
		{"type": "collect", "key": "snack", "text": "Sammle %d Dosen Katzenfutter"},
		{"type": "attack", "key": "person", "text": "Kratz %d Fußgänger"},
		{"type": "pet", "key": "person", "text": "Lass dich %d-mal streicheln"},
		{"type": "play", "key": "dog", "text": "Spiel %d-mal mit dem Hund"},
		{"type": "visit", "key": ["fountain", "dock", "bakery", "bench_hill"][round_no % 4], "text": "Besuche einen Ort"},
	]
	var q: Dictionary = kinds[i % kinds.size()].duplicate()
	if q.type == "visit":
		q.count = 1
		q.text = {"fountain": "Zurück zum Brunnen!", "dock": "Ab auf den Steg!",
			"bakery": "Hol dir was bei der Bäckerei!", "bench_hill": "Ab zur Parkbank im Nordosten!"}[q.key]
	else:
		q.count = 4 + round_no * 2
		if q.type in ["attack", "pet", "play"]:
			q.count = 2 + round_no if q.key == "person" else 1 + round_no / 2
	q.score = 300 + round_no * 50
	q.energy = round_no % 3 == 0
	return q
