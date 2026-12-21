# res://sim/core/daily_challenge.gd
class_name DailyChallenge
extends RefCounted

## Deterministic offline-first Daily Royal Challenge generator and streak calculator.
## Every calendar date (YYYY-MM-DD) maps to a canonical map seed, featured Patron Deity
## rotating cleanly across all 12 deities, and Moderate (weekday) or Hard (weekend) AI trial.

static func days_from_civil(year: int, month: int, day: int) -> int:
	var y: int = year - (1 if month <= 2 else 0)
	var era: int = int(floor(float(y if y >= 0 else y - 399) / 400.0))
	var yoe: int = y - era * 400
	var m: int = month + (9 if month <= 2 else -3)
	var doy: int = int((153 * m + 2) / 5) + day - 1
	var doe: int = yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy
	return era * 146097 + doe - 719468

static func weekday_from_day_index(day_index: int) -> int:
	# 1970-01-01 (day_index 0) was Thursday (4). Returns 0=Sun .. 6=Sat.
	return posmod(day_index + 4, 7)

static func format_date_key(date_dict: Dictionary) -> String:
	var y: int = int(date_dict.get("year", 2026))
	var m: int = clampi(int(date_dict.get("month", 1)), 1, 12)
	var d: int = clampi(int(date_dict.get("day", 1)), 1, 31)
	return "%04d-%02d-%02d" % [y, m, d]

static func today_date_key() -> String:
	return format_date_key(Time.get_date_dict_from_system())

static func date_key_to_day_index(date_key: String) -> int:
	var parts := date_key.strip_edges().split("-")
	if parts.size() != 3:
		return -1
	if not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return -1
	return days_from_civil(parts[0].to_int(), parts[1].to_int(), parts[2].to_int())

static func seed_for_date_key(date_key: String) -> int:
	var tag := "QOTN-DAILY-" + date_key
	var acc: int = 2166136261
	for i in range(tag.length()):
		acc = int((acc * 16777619) % 2147483647)
		acc = int((acc ^ tag.unicode_at(i)) % 2147483647)
	var res: int = abs(acc)
	return res if res != 0 else 1

static func get_challenge_for_date(date_dict: Dictionary = {}) -> Dictionary:
	var d: Dictionary = date_dict if not date_dict.is_empty() else Time.get_date_dict_from_system()
	var y: int = int(d.get("year", 2026))
	var m: int = clampi(int(d.get("month", 1)), 1, 12)
	var day: int = clampi(int(d.get("day", 1)), 1, 31)
	var date_key := "%04d-%02d-%02d" % [y, m, day]
	var day_index: int = days_from_civil(y, m, day)
	var weekday: int = weekday_from_day_index(day_index)
	var is_weekend: bool = (weekday == 0 or weekday == 6)

	var order := DeityRegistry.DEITY_ORDER
	var deity_id: StringName = order[posmod(day_index, order.size())]
	var diff: AIController.Difficulty = AIController.Difficulty.HARD if is_weekend else AIController.Difficulty.MODERATE
	var diff_label := "Hard Trial" if is_weekend else "Moderate"
	var seed_val: int = seed_for_date_key(date_key)

	return {
		"date_key": date_key,
		"day_index": day_index,
		"is_weekend": is_weekend,
		"seed": seed_val,
		"deity_id": deity_id,
		"difficulty": diff,
		"difficulty_label": diff_label,
		"title": "Royal Challenge · %s" % date_key,
	}

static func compute_streaks(completed_dates: Array, reference_date_key: String = "") -> Dictionary:
	var day_set: Dictionary = {}
	for raw in completed_dates:
		var idx: int = date_key_to_day_index(String(raw))
		if idx >= 0:
			day_set[idx] = true
	if day_set.is_empty():
		return {"current_streak": 0, "best_streak": 0, "total_clears": 0}

	var days: Array[int] = []
	for k in day_set.keys():
		days.append(int(k))
	days.sort()

	var best := 1
	var run := 1
	for i in range(1, days.size()):
		if days[i] == days[i - 1] + 1:
			run += 1
		else:
			run = 1
		if run > best:
			best = run

	var ref_key := reference_date_key if not reference_date_key.is_empty() else today_date_key()
	var ref_idx: int = date_key_to_day_index(ref_key)
	var latest: int = days[days.size() - 1]
	var current := 0
	if ref_idx < 0 or (ref_idx - latest) <= 1:
		current = run

	return {
		"current_streak": current,
		"best_streak": best,
		"total_clears": days.size(),
	}
