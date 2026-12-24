extends "res://tests/test_case.gd"
## The hand-written data tables (scripts/data_check.gd).

const DataCheck := preload("res://scripts/data_check.gd")


func test_data_tables() -> void:
	for problem in DataCheck.problems():
		check(false, problem)


func test_data_check_catches_a_typo() -> void:
	var problems := PackedStringArray()
	DataCheck._check_keys(problems, "Gun test", {"id": "x", "name": "X", "type": "x",
		"cost": 1, "damage": 1, "intreval": 0.5, "range": 10}, DataCheck.GUN_KEYS)
	check_eq(problems.size(), 1, "one problem")
	check(problems.size() == 1 and problems[0].contains("interval"), "names the missing key")


## Every challenge id the game awards (challenges.award / _award / _add /
## unlock with a literal id) is a real one: ChallengeService ignores ids it
## doesn't know, so a typo would just never be earned.
func test_awarded_challenge_ids_exist() -> void:
	var ChallengeList := preload("res://scripts/challenges/challenge_list.gd")
	var award := RegEx.create_from_string(
		"(?:_award|_add|\\.award|\\.unlock)\\([^,()]*(?:\\([^()]*\\))?[^,()]*, \"([a-z_]+)\"")
	var found := 0
	var stack := ["res://scripts"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + sub)
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			var source := FileAccess.get_file_as_string(dir + "/" + file)
			for m in award.search_all(source):
				found += 1
				var id := m.get_string(1)
				check(not ChallengeList.find(id).is_empty(),
					"%s awards \"%s\", which isn't a challenge" % [file, id])
	check(found >= 40, "found the award calls (%d)" % found)
