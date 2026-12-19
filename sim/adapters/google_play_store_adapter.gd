# res://sim/adapters/google_play_store_adapter.gd
class_name GooglePlayStoreAdapter
extends StoreAdapter

## Swappable Android / Google Play Billing adapter.
## Automatically binds to the GodotGooglePlayBilling singleton when running on
## Android with the plugin installed, and degrades cleanly to offline mode otherwise.

const SINGLETON_NAME := "GodotGooglePlayBilling"

var _billing: Object = null
var _connected: bool = false
var _entitlements: PackedStringArray = PackedStringArray()

func _init() -> void:
	if OS.get_name() == "Android" and Engine.has_singleton(SINGLETON_NAME):
		_billing = Engine.get_singleton(SINGLETON_NAME)
		if _billing != null and _billing.has_method("startConnection"):
			if _billing.has_signal("connected"):
				_billing.connect("connected", Callable(self, "_on_connected"))
			if _billing.has_signal("disconnected"):
				_billing.connect("disconnected", Callable(self, "_on_disconnected"))
			if _billing.has_signal("purchases_updated"):
				_billing.connect("purchases_updated", Callable(self, "_on_purchases_updated"))
			if _billing.has_signal("purchase_error"):
				_billing.connect("purchase_error", Callable(self, "_on_purchase_error"))
			_billing.call("startConnection")

static func create_for_current_platform() -> StoreAdapter:
	if OS.get_name() == "Android":
		return GooglePlayStoreAdapter.new()
	return StoreAdapter.new()

func get_platform_name() -> String:
	return "google_play" if _billing != null else "android_offline"

func is_store_available() -> bool:
	return _billing != null and _connected

func query_entitlements() -> PackedStringArray:
	if is_store_available() and _billing.has_method("queryPurchases"):
		_billing.call("queryPurchases", "inapp")
	return _entitlements

func request_purchase(sku: String) -> void:
	if not is_store_available() or not _billing.has_method("purchase"):
		purchase_completed.emit(sku, false)
		return
	_billing.call("purchase", sku)

func _on_connected() -> void:
	_connected = true
	query_entitlements()

func _on_disconnected() -> void:
	_connected = false

func _on_purchases_updated(purchases: Array) -> void:
	for p in purchases:
		if p is Dictionary:
			var sku: String = String(p.get("sku", p.get("product_id", "")))
			var token: String = String(p.get("purchase_token", ""))
			if sku != "" and not (sku in _entitlements):
				_entitlements.append(sku)
			if token != "" and not bool(p.get("is_acknowledged", false)) and _billing.has_method("acknowledgePurchase"):
				_billing.call("acknowledgePurchase", token)
			purchase_completed.emit(sku, true)

func _on_purchase_error(_code: int, _message: String) -> void:
	purchase_completed.emit("", false)
