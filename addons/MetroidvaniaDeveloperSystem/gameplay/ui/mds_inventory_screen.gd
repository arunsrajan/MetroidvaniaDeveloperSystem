@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_inventory_screen.svg")
class_name MDSInventoryScreen
extends HBoxContainer
## The pause menu's Inventory tab: the items carried by category (keys, consumables, upgrades,
## collectibles; equipment has its own tab), with the focused item's description. Accept uses a
## consumable ([method MDSGameplay.use_item]). In a menu theme ([MDSMenuTheme]) it lays the items
## out as the theme says ([MDSMenuInventory]).

const CATEGORIES: Array[MDSItemData.Category] = [MDSItemData.Category.KEY, MDSItemData.Category.CONSUMABLE, MDSItemData.Category.UPGRADE, MDSItemData.Category.COLLECTIBLE]
# l10n: game
const CATEGORY_NAMES: PackedStringArray = ["Keys", "Consumables", "Equipment", "Upgrades", "Collectibles"]

var _list: VBoxContainer
var _desc: Label
var _themed: MDSMenuInventory

func _ready() -> void:
	add_theme_constant_override(&"separation", 18)
	_list = MDSGameplayUi.scroll_list(self)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(300, 0)
	add_child(right)
	_desc = MDSGameplayUi.label(right, "", 16, MDSGameplayUi.DIM)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

## Shows it in [param theme_data], null for the kit's own look.
func set_menu_theme(theme_data: MDSMenuTheme) -> void:
	if _themed:
		remove_child(_themed)
		_themed.queue_free()
		_themed = null
	for c in get_children():
		(c as Control).visible = theme_data == null
	if theme_data:
		_themed = MDSMenuInventory.new()
		_themed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_themed.setup(theme_data)
		_themed.use_requested.connect(_use)
		add_child(_themed)

## What the player carries, as a themed inventory lists it: a category after the other, then what
## has no data.
func get_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kit := MDSGameplayUi.kit_for(self)
	if not kit:
		return out
	for cat in CATEGORIES:
		for id in kit.get_items(cat):
			var d := kit.get_item_data(id)
			out.append({"id": id, "name": d.get_display_name(), "raw_name": d.display_name, "count": kit.get_item_count(id), "category": cat, "category_name": CATEGORY_NAMES[cat],
				"description": MDSGameText.t(d.description), "icon": d.icon, "usable": cat == MDSItemData.Category.CONSUMABLE})
	for id in kit.get_items():
		if kit.get_item_data(id) == null:
			out.append({"id": id, "name": id.capitalize(), "raw_name": id, "count": kit.get_item_count(id), "category": -1, "category_name": "Other", "description": "", "icon": null, "usable": false})
	return out

## Lists the items again.
func refresh() -> void:
	if _themed:
		_themed.show_entries(get_entries())
		return
	MDSGameplayUi.clear(_list)
	_desc.text = ""
	var kit := MDSGameplayUi.kit_for(self)
	if not kit:
		return
	var any := false
	for cat in CATEGORIES:
		var ids := kit.get_items(cat)
		if ids.is_empty():
			continue
		any = true
		MDSGameplayUi.label(_list, CATEGORY_NAMES[cat], 15, MDSGameplayUi.GOLD)
		for id in ids:
			var d := kit.get_item_data(id)
			var n := kit.get_item_count(id)
			var text := (d.get_display_name() if d else id.capitalize()) + ("  ×%d" % n if n > 1 else "")
			var b := MDSGameplayUi.button(_list, text)
			b.set_meta(&"mds_item", id)
			b.focus_entered.connect(func() -> void: _desc.text = d.description if d else "")
			if d and d.category == MDSItemData.Category.CONSUMABLE:
				b.pressed.connect(_use.bind(id))
	# Items with no data registered (picked up by id only).
	for id in kit.get_items():
		if kit.get_item_data(id) == null:
			any = true
			MDSGameplayUi.button(_list, id.capitalize() + ("  ×%d" % kit.get_item_count(id) if kit.get_item_count(id) > 1 else ""))
	if not any:
		MDSGameplayUi.label(_list, "Nothing yet.", 16, MDSGameplayUi.DIM)

## The item buttons listed.
func get_buttons() -> Array[Button]:
	if _themed:
		return _themed.get_buttons()
	var out: Array[Button] = []
	for c in _list.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out

func _use(id: String) -> void:
	var kit := MDSGameplayUi.kit_for(self)
	if kit and kit.use_item(id):
		refresh()
		for b in get_buttons():
			if b.get_meta(&"mds_item", "") == id:
				b.grab_focus()
				return
		MDSGameplayUi.focus_first(self)
