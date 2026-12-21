# res://sim/adapters/records_adapter.gd
class_name RecordsAdapter
extends RefCounted

## Local-first persistent Hall of Pharaohs & Campaign Records (user://hall_of_pharaohs.json).
## Tracks total reigns, victories, fastest unification, monuments raised,
## wins per Patron Deity (12-deity checklist), and recent reign history with map seeds.

const DEFAULT_PATH := "user://hall_of_pharaohs.json"
const MAX_RECENT_REIGNS := 12

static func defaults() -> Dictionary:
	return {
		"matches_played": 0,
		"human_wins": 0,
		"ai_wins": 0,
		"fastest_win_weeks": 0,
		"total_monuments": 0,
		"wins_by_deity": {},
		"recent_reigns": [],
		"daily_completed_dates": [],
		"daily_best_streak": 0,
	}

static func load_records(path: String = DEFAULT_PATH) -> Dictionary:
	var data := defaults()
	if not FileAccess.file_exists(path):
		return data
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return data
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return data
	var d: Dictionary = parsed
	data["matches_played"] = int(d.get("matches_played", 0))
	data["human_wins"] = int(d.get("human_wins", 0))
	data["ai_wins"] = int(d.get("ai_wins", 0))
	data["fastest_win_weeks"] = int(d.get("fastest_win_weeks", 0))
	data["total_monuments"] = int(d.get("total_monuments", 0))
	if d.get("wins_by_deity") is Dictionary:
		data["wins_by_deity"] = (d["wins_by_deity"] as Dictionary).duplicate(true)
	if d.get("recent_reigns") is Array:
		data["recent_reigns"] = (d["recent_reigns"] as Array).duplicate(true)
	if d.get("daily_completed_dates") is Array:
		data["daily_completed_dates"] = (d["daily_completed_dates"] as Array).duplicate(true)
	data["daily_best_streak"] = int(d.get("daily_best_streak", 0))
	return data

static func save_records(data: Dictionary, path: String = DEFAULT_PATH) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return OK

static func delete_records(path: String = DEFAULT_PATH) -> Error:
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func total_campaign_weeks(year: int, week: int) -> int:
	return maxi(1, (maxi(1, year) - 1) * 52 + clampi(week, 1, 52))

static func victory_reason_label(reason: String) -> String:
	match reason:
		"monuments":
			return "Monumental Works"
		"elimination":
			return "Last Pharaoh Standing"
		_:
			return "Military Unification"

static func has_completed_daily(date_key: String, path: String = DEFAULT_PATH) -> bool:
	var data := load_records(path)
	var dates: Array = data.get("daily_completed_dates", [])
	return date_key in dates

static func record_match_outcome(
	state: TurnState,
	winner_seat: int,
	reason: String,
	path: String = DEFAULT_PATH,
	daily_date_key: String = ""
) -> Dictionary:
	if state == null or winner_seat < 0 or winner_seat >= state.players.size():
		return load_records(path)

	var data := load_records(path)
	var winner: Dictionary = state.players[winner_seat]
	var deity: DeityData = winner["deity"]
	var human_won: bool = not bool(winner.get("is_ai", true))
	var elapsed_weeks: int = total_campaign_weeks(state.year, state.week)
	var winner_nomes: int = MatchSimulator.get_owned_nomes(state, winner_seat).size()
	var winner_monuments: int = int(winner.get("monuments", 0))

	data["matches_played"] = int(data["matches_played"]) + 1
	if human_won:
		data["human_wins"] = int(data["human_wins"]) + 1
		var prev_fast: int = int(data["fastest_win_weeks"])
		if prev_fast <= 0 or elapsed_weeks < prev_fast:
			data["fastest_win_weeks"] = elapsed_weeks
		var wbd: Dictionary = data["wins_by_deity"]
		var d_key := String(deity.id)
		wbd[d_key] = int(wbd.get(d_key, 0)) + 1
		data["wins_by_deity"] = wbd
		if not daily_date_key.is_empty():
			var completed: Array = data.get("daily_completed_dates", [])
			if not (daily_date_key in completed):
				completed.append(daily_date_key)
				completed.sort()
				data["daily_completed_dates"] = completed
			var st := DailyChallenge.compute_streaks(completed, daily_date_key)
			data["daily_best_streak"] = maxi(int(data.get("daily_best_streak", 0)), int(st["best_streak"]))
	else:
		data["ai_wins"] = int(data["ai_wins"]) + 1

	var human_monuments := 0
	for p in state.players:
		if not bool(p.get("is_ai", true)):
			human_monuments += int(p.get("monuments", 0))
	data["total_monuments"] = int(data["total_monuments"]) + human_monuments

	var entry := {
		"winner_name": String(winner.get("name", deity.display_name)),
		"deity_id": String(deity.id),
		"deity_name": deity.display_name,
		"human_won": human_won,
		"reason": victory_reason_label(reason),
		"year": state.year,
		"week": state.week,
		"total_weeks": elapsed_weeks,
		"nomes": winner_nomes,
		"monuments": winner_monuments,
		"seed": state.rng_seed,
		"daily_date": daily_date_key,
	}
	var recent: Array = data["recent_reigns"]
	recent.push_front(entry)
	while recent.size() > MAX_RECENT_REIGNS:
		recent.pop_back()
	data["recent_reigns"] = recent

	save_records(data, path)
	return data

static func format_hall_summary(data: Dictionary, reference_date_key: String = "") -> String:
	var played: int = int(data.get("matches_played", 0))
	var h_wins: int = int(data.get("human_wins", 0))
	var win_pct: int = int(round(100.0 * float(h_wins) / float(played))) if played > 0 else 0
	var fastest: int = int(data.get("fastest_win_weeks", 0))
	var fastest_txt := "%d weeks" % fastest if fastest > 0 else "—"
	var total_mon: int = int(data.get("total_monuments", 0))
	var wbd: Dictionary = data.get("wins_by_deity", {})
	var daily_dates: Array = data.get("daily_completed_dates", [])
	var daily_stats := DailyChallenge.compute_streaks(daily_dates, reference_date_key)
	var best_streak: int = maxi(int(data.get("daily_best_streak", 0)), int(daily_stats["best_streak"]))

	var crowned_count := 0
	for d_id in DeityRegistry.DEITY_ORDER:
		if int(wbd.get(String(d_id), 0)) > 0:
			crowned_count += 1

	var lines: Array[String] = [
		"DYNASTIC CAREER RECORD",
		"• Reigns Completed: %d   ·   Victories: %d (%d%%)" % [played, h_wins, win_pct],
		"• Fastest Unification: %s   ·   Monuments Raised: %d" % [fastest_txt, total_mon],
		"• Pantheon Crowned: %d / 12 Patron Deities" % crowned_count,
		"• Daily Royal Challenges: %d Cleared   ·   Streak: %d (Best %d)" % [
			int(daily_stats["total_clears"]), int(daily_stats["current_streak"]), best_streak
		],
		"",
		"PATRON DEITY HONORS",
	]

	var deities := DeityRegistry.load_all_deities()
	var row_parts: Array[String] = []
	for d_id in DeityRegistry.DEITY_ORDER:
		var d: DeityData = deities.get(d_id, null)
		var d_name: String = d.display_name if d != null else String(d_id).capitalize()
		var cnt: int = int(wbd.get(String(d_id), 0))
		var mark := "★" if cnt > 0 else "○"
		row_parts.append("%s %s: %d" % [mark, d_name, cnt])
		if row_parts.size() == 3:
			lines.append("  " + "   ·   ".join(row_parts))
			row_parts.clear()
	if not row_parts.is_empty():
		lines.append("  " + "   ·   ".join(row_parts))

	lines.append("")
	lines.append("RECENT REIGNS")
	var recent: Array = data.get("recent_reigns", [])
	if recent.is_empty():
		lines.append("• Complete your first campaign to inscribe your dynasty here.")
	else:
		for item in recent:
			var r: Dictionary = item
			var badge := "VICTORY" if bool(r.get("human_won", false)) else "DEFEAT"
			var daily_tag := " · Daily %s" % String(r.get("daily_date", "")) if not String(r.get("daily_date", "")).is_empty() else ""
			lines.append("• [%s] %s (%s) — %s · Yr %d Wk %d · %d Nomes · Seed %s%s" % [
				badge,
				String(r.get("winner_name", "?")),
				String(r.get("deity_name", "?")),
				String(r.get("reason", "Unification")),
				int(r.get("year", 1)),
				int(r.get("week", 1)),
				int(r.get("nomes", 0)),
				str(r.get("seed", 0)),
				daily_tag,
			])

	return "\n".join(lines)
