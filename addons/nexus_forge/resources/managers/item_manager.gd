class_name NFItemManager
extends RefCounted
## An object that holds items as [NFItemSheet] resources.
##
## This object provides several utilities to create and manage items.


## Emits when an item is created.
signal item_created(item_id: StringName)
## Emits when an item is removed.
signal item_erased(item_id: StringName)
## Emits when a category is created.
signal category_created(category_id: StringName)
## Emits when a category is removed.
signal category_erased(category_id: StringName)
## Emitted when the catalog is rebuilt by using [method NFItemManager.load_catalog]
signal catalog_loaded


var _categories: Dictionary[StringName, Dictionary] = {}

var _items: Dictionary[StringName, NFItemSheet] = {}


## Loads an [NFItemCatalog] into this object. If [param clear_items] is
## [code]true[/code] then the previous registered items will be cleared.
func load_catalog(catalog: NFItemCatalog, clear_items: bool = true) -> void:
	if catalog == null:
		return
	
	if clear_items:
		_items.clear()
		_categories.clear()
	
	for category_id in catalog.categories():
		var category: Dictionary[String, Variant] = {
			"parent_key": catalog.get_category_parent(category_id),
			"name": catalog.get_category_name(category_id),
			"custom_data": catalog.category_data(category_id)}
		_categories[category_id] = category
	
	for item_id in catalog.items():
		var new_item: NFItemSheet = NFItemSheet.new()
		new_item.item_id = item_id
		new_item.name = catalog.get_item_name(item_id)
		new_item.description = catalog.get_item_description(item_id)
		new_item.category = catalog.get_item_category(item_id)
		new_item.rarity = catalog.get_item_rarity(item_id)
		new_item.value = catalog.get_item_value(item_id)
		new_item.flags.assign(catalog.get_item_flags(item_id))
		new_item.custom_data.assign(catalog.item_data(item_id))
		_items[item_id] = new_item
	
	catalog_loaded.emit()


#region Items

## Returns an array with all the registered items.
func items() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_items.keys())
	return ids


## Sets the [param data_key] of [param item_id] to [param data]. If [param data]
## is [code]null[/code] then the key is erased instead.
func set_item_data(item_id: StringName, data_key: String, data: Variant) -> void:
	var item: NFItemSheet = _items.get(item_id)
	
	if item == null:
		return
	
	var update: bool = true
	
	if data == null:
		update = item.custom_data.erase(data_key)
	else:
		item.custom_data[data_key] = data
	
	if update:
		item.emit_changed()


## Clears the custom data from [param item_id].
func clear_item_data(item_id: StringName) -> void:
	var item: NFItemSheet = _items.get(item_id)
	
	if item == null or item.custom_data.is_empty():
		return
	
	item.custom_data.clear()
	item.emit_changed()


## Adds the [param item_sheet] as an item unless [member NFItemSheet.item_id]
## it uses already exists or is empty.[br]
## [b]Note:[/b] Items are passed by reference, and [param item_sheet] will be
## stored AS the reference.
func add_item(item_sheet: NFItemSheet) -> void:
	if item_sheet == null or item_sheet.item_id.is_empty() or _items.has(item_sheet.item_id):
		return
	
	_items[item_sheet.item_id] = item_sheet
	
	item_created.emit(item_sheet.item_id)


## Sets the [param flag] on [param item_id] to [param enabled].
func set_item_flag(item_id: StringName, flag: NFItemSheet.ItemFlag, enabled: bool) -> void:
	var item: NFItemSheet = _items.get(item_id)
	
	if item == null:
		return
	
	var has: bool = item.flags.has(flag)
	
	if enabled and not has:
		item.flags.append(flag)
		item.emit_changed()
	elif not enabled and has:
		item.flags.erase(flag)
		item.emit_changed()


## Sets all the [param flags] on [param item_id] to [param enabled].
func set_item_flags(item_id: StringName, flags: Array[NFItemSheet.ItemFlag], enabled: bool) -> void:
	var item: NFItemSheet = _items.get(item_id)
	
	if item == null:
		return
	
	if enabled and not NFArrayUtils.has_all(item.flags, flags):
		for flag in flags:
			if not item.flags.has(flag):
				item.flags.append(flag)
		item.emit_changed()
	elif not enabled and NFArrayUtils.has_any(item.flags, flags):
		for flag in flags:
			if item.flags.has(flag):
				item.flags.erase(flag)
		item.emit_changed()


## Returns true if the [param item_id] has [param flag] enabled.
func item_has_flag(item_id: StringName, flag: NFItemSheet.ItemFlag) -> bool:
	if _items.has(item_id):
		return _items[item_id].flags.has(flag)
	return false


## Clears all the flags from [param item_id].
func clear_item_flags(item_id: StringName) -> void:
	var item: NFItemSheet = _items.get(item_id)
	
	if item == null or item.flags.is_empty():
		return
	
	item.flags.clear()
	item.emit_changed()


## Sets the name of [param item_id] to [param new_name].
func set_item_name(item_id: StringName, new_name: String) -> void:
	var item: NFItemSheet = _items.get(item_id)
	
	if item == null or item.name == new_name:
		return
	
	item.name = new_name
	item.emit_changed()


## Returns the name of [param item_id] or an empty string if the item doesn't exist.
func get_item_name(item_id: StringName) -> String:
	if _items.has(item_id):
		return _items[item_id].name
	return ""


## Sets the category of [param item_id] to [param new_category].
func set_item_category(item_id: StringName, new_category: StringName) -> void:
	var item: NFItemSheet = _items.get(item_id)
	if item == null or item.category == new_category:
		return
	
	if not new_category.is_empty() and not _categories.has(new_category):
		return
	
	item.category = new_category
	item.emit_changed()


## Sets the rarity of [param item_id] to [param new_rarity].
func set_item_rarity(item_id: StringName, new_rarity: NFItemSheet.Rarity) -> void:
	var item: NFItemSheet = _items.get(item_id)
	
	if item == null or item.rarity == new_rarity:
		return
	
	item.rarity = new_rarity
	item.emit_changed()


## Sets the value of [param item_id] to [param new_value].
func set_item_value(item_id: StringName, new_value: int) -> void:
	var item: NFItemSheet = _items.get(item_id)
	var valid_value: int = maxi(0, new_value)
	
	if item == null or item.value == valid_value:
		return
	
	item.value = valid_value
	item.emit_changed()


## Sets the description of [param item_id] to [param new_desc].
func set_item_description(item_id: StringName, new_desc: String) -> void:
	var item: NFItemSheet = _items.get(item_id)
	
	if item == null or item.description == new_desc:
		return
	
	item.description = new_desc
	item.emit_changed()


## Returns true if [param item_id] is registered.
func has_item(item_id: StringName) -> bool:
	return _items.has(item_id)


## Erases [param item_id] from the registry.
func erase_item(item_id: StringName) -> void:
	if _items.erase(item_id):
		item_erased.emit(item_id)

#endregion


#region Categories

## Returns an array with all category IDs.
func categories() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_categories.keys())
	return ids


## Creates a category with id [param category_id] unless it exists already.
func create_category(category_id: StringName) -> void:
	if _categories.has(category_id) or category_id.is_empty():
		return
	
	var cat: Dictionary[String, Variant] = {
		"parent_key": &"",
		"name": "",
		"custom_data": NFDictUtils.create_typed(TYPE_STRING, TYPE_NIL)}
	
	_categories[category_id] = cat
	
	category_created.emit(category_id)


## Sets [param category] to be a subcategory of [param parent_category].
func link_category(category: StringName, parent_category: StringName) -> void:
	if not _can_link_category(category, parent_category):
		return
	
	_categories[category]["parent_key"] = parent_category


## Sets the name of [param category_id] to [param category_name].
func set_category_name(category_id: StringName, category_name: String) -> void:
	if _categories.has(category_id):
		_categories[category_id]["name"] = category_name


## Returns the name of [param category_id] or an empty string if the category
## isn't registered.
func get_category_name(category_id: StringName) -> String:
	if _categories.has(category_id):
		return _categories[category_id]["name"]
	return ""


## Sets the custom data on [param data_key] to [param data].[br]
## If [param data] is [code]null[/code] then [param data_key] is erased.
func set_category_data(category_id: StringName, data_key: String, data: Variant) -> void:
	if not _categories.has(category_id):
		return
	
	if data == null:
		_categories[category_id]["custom_data"].erase(data_key)
	else:
		_categories[category_id]["custom_data"][data_key] = data


## Clears the custom data from the category [param category_id].
func clear_category_data(category_id: StringName) -> void:
	if _categories.has(category_id):
		_categories[category_id]["custom_data"].clear()


## Returns the custom data with key [param data_key] from the [param category_id].[br]
## Returns [code]null[/code] if [param category_id] isn't registered
## or [param data_key] doesn't exist.
func get_category_data(category_id: StringName, data_key: String) -> Variant:
	if _categories.has(category_id) and _categories[category_id]["custom_data"].has(data_key):
		return _categories[category_id]["custom_data"][data_key]
	return null


## Returns true if [param category_id] is registered.
func has_category(category_id: StringName) -> bool:
	return _categories.has(category_id)


# Will remove itself from any item that has it. Use with caution
## Erases the category [param category_id] and removes the category from
## any item that has it.
func erase_category(category_id: StringName) -> void:
	if not _categories.has(category_id):
		return
	
	var upper_category: StringName = _categories[category_id]["parent_key"]
	_categories.erase(category_id)
	
	var items_changed: Array[NFItemSheet] = []
	for item in _items:
		var target: NFItemSheet = _items[item]
		if target.category == category_id:
			target.category = &""
			items_changed.append(_items[item])
	
	for cat in _categories:
		var target: Dictionary = _categories[cat]
		if target["parent_key"] == category_id:
			target["parent_key"] = upper_category
	
	category_erased.emit(category_id)
	for item in items_changed:
		item.emit_changed()


## Returns a dictionary with all the parent categories from [param from_category].[br]
## get_supercategories_of(&"c") = [code]{&"a": { &"b": {&"c": {} } } }[/code]
func get_supercategories_of(from_category: StringName) -> Dictionary[StringName, Dictionary]:
	var category_map: Dictionary[StringName, Dictionary] = {}
	
	if not _categories.has(from_category):
		return category_map
	
	var explored_categories: Array[StringName] = [from_category]
	var current_category: StringName = _categories[from_category]["parent_key"]
	
	while current_category != &"" and not explored_categories.has(current_category):
		explored_categories.append(current_category)
		current_category = _categories[current_category]["parent_key"]
	
	explored_categories.reverse()
	
	var level: Dictionary[StringName, Dictionary] = category_map
	for category in explored_categories:
		var new_level: Dictionary[StringName, Dictionary] = {}
		level[category] = new_level
		level = new_level
	
	return category_map


## Gets all the subcategories of [param from_category] and their respective
## subcategories.
func get_subcategories_of(from_category: StringName) -> Dictionary[StringName, Dictionary]:
	var map: Dictionary[StringName, Dictionary] = {}
	if _categories.has(from_category):
		map[from_category] = _get_subcategories_of(from_category, [], categories())
	return map


func _get_subcategories_of(from: StringName, exclude: Array[StringName] = [], existing_categories: Array[StringName] = []) -> Dictionary[StringName, Dictionary]:
	var map: Dictionary[StringName, Dictionary] = {}
	var required_levels: Array[StringName] = []
	
	for category in existing_categories:
		if category == from or exclude.has(category):
			continue
		if _categories[category]["parent_key"] == from:
			required_levels.append(category)
	
	exclude.append(from)
	for level in required_levels:
		map[level] = _get_subcategories_of(level, exclude.duplicate(), existing_categories)
	
	return map


func _can_link_category(category: StringName, parent_category: StringName, allow_new_child: bool = false, log_message: bool = true) -> bool:
	if category.is_empty() or category == parent_category:
		return false
	
	if not allow_new_child and not _categories.has(category):
		return false
	
	if parent_category.is_empty():
		return true
	
	if not _categories.has(parent_category):
		if log_message:
			NFPluginGameHandler._log_msg(
					"depot",
					"Tried to link category '%s' to an inexistent category '%s'. Aborting" % [category, parent_category],
					NFPluginGameHandler._LogLevel.ERROR)
		return false
	
	var visited: Array[StringName] = [parent_category]
	var ancestor: StringName = _categories.get(parent_category, NFDictUtils.EMPTY).get("parent_key", &"")
	while not ancestor.is_empty():
		if ancestor == category:
			if log_message:
				NFPluginGameHandler._log_msg(
						"depot",
						"Linking category '%s' to '%s' creates infinite recursion. Aborting" % [category, parent_category],
						NFPluginGameHandler._LogLevel.ERROR)
			return false
		if visited.has(ancestor):
			if log_message:
				NFPluginGameHandler._log_msg(
						"depot",
						"Cannot link category '%s' to '%s': ancestor '%s' is part of an existing cycle. Aborting" % [category, parent_category, ancestor],
						NFPluginGameHandler._LogLevel.ERROR)
			return false
		visited.append(ancestor)
		ancestor = _categories.get(ancestor, NFDictUtils.EMPTY).get("parent_key", &"")
	
	return true

#endregion
