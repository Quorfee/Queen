# res://sim/adapters/store_adapter.gd
class_name StoreAdapter
extends RefCounted

## Platform-agnostic store adapter interface.
## Concrete Android (Google Play Billing) and Windows (Microsoft Store)
## adapters override these methods behind feature flags so core gameplay
## stays 100% offline-first and deterministic.

signal purchase_completed(sku: String, success: bool)
signal achievement_unlocked(achievement_id: String)

func get_platform_name() -> String:
	return "offline_noop"

func is_store_available() -> bool:
	return false

func query_entitlements() -> PackedStringArray:
	return PackedStringArray()

func request_purchase(sku: String) -> void:
	purchase_completed.emit(sku, false)

func unlock_achievement(achievement_id: String) -> void:
	achievement_unlocked.emit(achievement_id)
