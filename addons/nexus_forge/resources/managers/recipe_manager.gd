class_name NFRecipeManager
extends RefCounted
## An object that holds [NFRecipeSheet] resources.
##
## This object provides methods for creating and managing recipes.[br]
## When a recipe is modified through this, the signal [Resource.changed] is
## called on the specific resource.

## Emmited when a recipe is created.
signal recipe_created(recipe_id: StringName)
## Emmited when a recipe is erased.
signal recipe_erased(recipe_id: StringName)
## Emitted when the catalog is rebuilt by using [method NFRecipeManager.load_catalog]
signal catalog_loaded


var _recipe_sheets: Dictionary[StringName, NFRecipeSheet] = {}


## Loads a [param catalog] of recipes into this object. If [param clear_recipes]
## is [code]true[/code] then the previous recipes are cleared.
func load_catalog(catalog: NFRecipeCatalog, clear_recipes: bool = true) -> void:
	if catalog == null:
		return
	
	if clear_recipes:
		_recipe_sheets.clear()
	
	for id in catalog.recipes():
		_recipe_sheets[id] = catalog.get_recipe(id)
	
	catalog_loaded.emit()


## Returns an array containing the IDs of the recipes.
func recipes() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_recipe_sheets.keys())
	return ids


## Overwrites the inputs for [param recipe_id] with [param inputs].
func set_recipe_inputs(recipe_id: StringName, inputs: Array[NFRecipeItem]) -> void:
	if not _recipe_sheets.has(recipe_id):
		return
	
	var null_items: bool = false
	var target: Array[NFRecipeItem] = _recipe_sheets[recipe_id].input
	target.clear()
	for item in inputs:
		if item == null:
			null_items = true
			continue
		target.append(item.duplicate(true))
	
	if null_items:
		NFPluginGameHandler._log_msg(
				"blueprints",
				"Setting inputs of recipe '%s' had Nil items that were skipped" % recipe_id,
				NFPluginGameHandler._LogLevel.WARNING)
	
	_recipe_sheets[recipe_id].emit_changed()


## Overwrites the outputs for [param recipe_id] with [param outputs].
func set_recipe_outputs(recipe_id: StringName, outputs: Array[NFRecipeItem]) -> void:
	if not _recipe_sheets.has(recipe_id):
		return
	
	var null_items: bool = false
	var target: Array[NFRecipeItem] = _recipe_sheets[recipe_id].output
	target.clear()
	for item in outputs:
		if item == null:
			null_items = true
			continue
		target.append(item.duplicate(true))
	
	if null_items:
		NFPluginGameHandler._log_msg(
				"blueprints",
				"Setting outputs of recipe '%s' had Nil items that were skipped" % recipe_id,
				NFPluginGameHandler._LogLevel.WARNING)
	
	_recipe_sheets[recipe_id].emit_changed()


## Creates a recipe with param recipe_id unless it already exists.
func register_recipe(recipe_sheet: NFRecipeSheet) -> void:
	if recipe_sheet == null:
		return
	if recipe_sheet.id.is_empty() or _recipe_sheets.has(recipe_sheet.id):
		return
	
	_recipe_sheets[recipe_sheet.id] = recipe_sheet
	recipe_created.emit(recipe_sheet.id)


## Sets the custom data of [param recipe_id] with key [param data_key]
## to [param data]. If param data is [code]null[/code] then the key is erased.
func set_recipe_data(recipe_id: StringName, data_key: String, data: Variant) -> void:
	if not _recipe_sheets.has(recipe_id):
		return
	
	var recipe: NFRecipeSheet = _recipe_sheets[recipe_id]
	var target: Dictionary = recipe.custom_data
	var change: bool = false
	
	if typeof(data) == TYPE_NIL:
		change = target.erase(data_key)
	elif not target.has(data_key) or target[data_key] != data:
		target[data_key] = data
		change = true
	
	if change:
		recipe.emit_changed()


## Sets the custom data of an input ingredient in the [param recipe_id]
## to [param data]. If param data is [code]null[/code] then the key is erased.
func set_recipe_input_item_data(recipe_id: StringName, ingredient_idx: int, data_key: String, data: Variant) -> void:
	if not _recipe_sheets.has(recipe_id):
		return
	
	var recipe: NFRecipeSheet = _recipe_sheets[recipe_id]
	var target: Array[NFRecipeItem] = recipe.input
	var size: int = target.size()
	
	if ingredient_idx < -size or size <= ingredient_idx:
		return
	
	var t_dict: Dictionary = target[ingredient_idx].custom_data
	var value: Variant = t_dict.get(data_key)
	var is_changed: bool = value != data
	
	if typeof(data) == TYPE_NIL:
		t_dict.erase(data_key)
	else:
		t_dict[data_key] = data
	
	if is_changed:
		recipe.emit_changed()


## Sets the custom data of an output ingredient in the [param recipe_id]
## to [param data]. If param data is [code]null[/code] then the key is erased.
func set_recipe_output_item_data(recipe_id: StringName, ingredient_idx: int, data_key: String, data: Variant) -> void:
	if not _recipe_sheets.has(recipe_id):
		return
	
	var recipe: NFRecipeSheet = _recipe_sheets[recipe_id]
	var target: Array[NFRecipeItem] = recipe.output
	var size: int = target.size()
	
	if ingredient_idx < -size or size <= ingredient_idx:
		return
	
	var t_dict: Dictionary = target[ingredient_idx].custom_data
	var value: Variant = t_dict.get(data_key)
	var is_changed: bool = value != data
	
	if typeof(data) == TYPE_NIL:
		t_dict.erase(data_key)
	else:
		t_dict[data_key] = data
	
	if is_changed:
		recipe.emit_changed()


## Clears the custom data from the input ingredient with index [param ingredient_idx]
## on [param recipe_id].
func clear_recipe_input_item_data(recipe_id: StringName, ingredient_idx: int) -> void:
	if not _recipe_sheets.has(recipe_id):
		return
	
	var recipe: NFRecipeSheet = _recipe_sheets[recipe_id]
	var target: Array[NFRecipeItem] = recipe.input
	var size: int = target.size()
	if ingredient_idx < -size or size <= ingredient_idx:
		return
	
	var t_dict: Dictionary = target[ingredient_idx].custom_data
	if not t_dict.is_empty():
		t_dict.clear()
		recipe.emit_changed()


## Clears the custom data from the output ingredient with index [param ingredient_idx]
## on [param recipe_id].
func clear_recipe_output_item_data(recipe_id: StringName, ingredient_idx: int) -> void:
	if not _recipe_sheets.has(recipe_id):
		return
	
	var recipe: NFRecipeSheet = _recipe_sheets[recipe_id]
	var target: Array[NFRecipeItem] = recipe.output
	var size: int = target.size()
	if ingredient_idx < -size or size <= ingredient_idx:
		return
	
	var t_dict: Dictionary = target[ingredient_idx].custom_data
	if not t_dict.is_empty():
		t_dict.clear()
		recipe.emit_changed()


## Clears the custom data of [param recipe_id].
func clear_recipe_data(recipe_id: StringName) -> void:
	if not _recipe_sheets.has(recipe_id):
		return
	
	var recipe: NFRecipeSheet = _recipe_sheets[recipe_id]
	var t_dict: Dictionary = recipe.custom_data
	if not t_dict.is_empty():
		t_dict.clear()
		recipe.emit_changed()


## Returns [code]true[/code] if param recipe_id is registered.
func has_recipe(recipe_id: StringName) -> bool:
	return _recipe_sheets.has(recipe_id)


## Erases the recipe with id [param recipe_id].
func erase_recipe(recipe_id: StringName) -> void:
	if _recipe_sheets.erase(recipe_id):
		recipe_erased.emit(recipe_id)
