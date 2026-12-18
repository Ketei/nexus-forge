class_name NFSpeciesManager
extends RefCounted
## An object that holds species as [NFSpeciesSheet] resources.
##
## When a species is modified through this object,
## the signal [Resource.changed] is called on the specific resource.


## Emited when a species is added.
signal species_created(species_id: StringName)
## Emited when a species is erased.
signal species_erased(species_id: StringName)
## Emitted when the catalog is rebuilt by using [method NFSpeciesManager.load_catalog]
signal catalog_loaded

var _species: Dictionary[StringName, NFSpeciesSheet] = {}


## Loads a species [param catalog] to this object. If [param clear_species]
## is [code]true[/code] previous species will be cleared.
func load_catalog(catalog: NFSpeciesCatalog, clear_species: bool = true) -> void:
	if catalog == null:
		return
	
	var use_inheritance: bool = ProjectSettings.get_setting(NFPluginGameHandler.get_setting_path("species_genetic_dilution"), 0.0) < 1.0
	if clear_species:
		_species.clear()
	
	for species_id in catalog.species():
		var sheet: NFSpeciesSheet = NFSpeciesSheet.new()
		sheet.id = species_id
		sheet.name = catalog.get_species_name(species_id)
		sheet.description = catalog.get_species_description(species_id)
		sheet.dominant_species = catalog.get_dominant_species_of(species_id)
		sheet.recessive_species = catalog.get_recessive_species_of(species_id)
		sheet.custom_data.assign(catalog.get_species_custom_data(species_id))
		sheet.stats = catalog.get_species_stats(species_id, use_inheritance)
		sheet.skills = catalog.get_species_skills(species_id, use_inheritance)
		sheet.traits = catalog.get_species_traits(species_id, use_inheritance)
		_species[species_id] = sheet
	catalog_loaded.emit()


## Returns an array of all registered species.
func species() -> Array[StringName]:
	var all_species: Array[StringName] = []
	all_species.assign(_species.keys())
	return all_species


## Creates a new species with [param species_id] unless it already exists.
func add_species(new_species: NFSpeciesSheet) -> void:
	if new_species == null:
		return
	
	if _species.has(new_species.id) or new_species.id.is_empty():
		return
	
	_species[new_species.id] = new_species
	
	if new_species.stats == null:
		new_species.stats = NFSpeciesStatCatalog.new()
	if new_species.skills == null:
		new_species.skills = NFSpeciesStatCatalog.new()
	if new_species.traits == null:
		new_species.traits = NFSpeciesStatCatalog.new()
	
	species_created.emit(new_species.id)


## Erases the given species and clears the link of all subspecies linked
## to [param species_id].
func erase_species(species_id: StringName) -> void:
	if not _species.erase(species_id):
		return
	
	for remaining_species in _species:
		var emit_update: bool = false
		if _species[remaining_species].dominant_species == species_id:
			_species[remaining_species].dominant_species = &""
			emit_update = true
		if _species[remaining_species].recessive_species == species_id:
			_species[remaining_species].recessive_species = &""
			emit_update = true
		if emit_update:
			_species[remaining_species].emit_changed()
	species_erased.emit(species_id)


## Sets the [param species_id] to be a subspecies of [param parent_species]
## and [param recessive_species] if specified.
func link_species(species_id: StringName, parent_species: StringName, recessive_species: StringName = &"") -> void:
	var entry: NFSpeciesSheet = _species.get(species_id)
	if entry == null:
		return
	
	if not parent_species.is_empty() and parent_species == recessive_species:
		recessive_species = &""
		NFPluginGameHandler._log_msg(
				"kindred",
				"Parent species and recessive species can't be the same. Clearing recessive species.",
				NFPluginGameHandler._LogLevel.WARNING)
	
	var dominant_found: bool = _species.has(parent_species)
	if not dominant_found and not recessive_species.is_empty():
		recessive_species = &""
	var submissive_found: bool = _species.has(recessive_species)
	
	if (dominant_found and species_id == parent_species) or (submissive_found and species_id == recessive_species):
		NFPluginGameHandler._log_msg(
				"kindred",
				"Cannot link species '%s' as its own direct parent. Aborting." % species_id,
				NFPluginGameHandler._LogLevel.ERROR)
		return
	
	if dominant_found and _is_ancestor_of(species_id, parent_species):
		NFPluginGameHandler._log_msg(
				"kindred",
				"Cannot link species '%s' to dominant parent '%s': cyclic ancestry detected. Aborting." % [
						species_id,
						parent_species],
				NFPluginGameHandler._LogLevel.ERROR)
		return
	
	if submissive_found and _is_ancestor_of(species_id, recessive_species):
		NFPluginGameHandler._log_msg(
				"kindred",
				"Cannot link species '%s' to recessive parent '%s': cyclic ancestry detected. Aborting." % [
						species_id,
						recessive_species],
				NFPluginGameHandler._LogLevel.ERROR)
		return
	
	var emit_change: bool = false
	
	if dominant_found:
		if entry.dominant_species != parent_species:
			entry.dominant_species = parent_species
			emit_change = true
	else:
		if not parent_species.is_empty():
			NFPluginGameHandler._log_msg(
					"kindred",
					"Attempted to link dominant parent '%s', but it does not exist. Clearing dominant parent." % parent_species,
					NFPluginGameHandler._LogLevel.WARNING)
		if entry.dominant_species != &"":
			entry.dominant_species = &""
			emit_change = true
	
	if submissive_found:
		if entry.recessive_species != recessive_species:
			entry.recessive_species = recessive_species
			emit_change = true
	else:
		if not recessive_species.is_empty():
			NFPluginGameHandler._log_msg(
					"kindred",
					"Attempted to link recessive parent '%s', but it does not exist. Clearing recessive parent." % recessive_species,
					NFPluginGameHandler._LogLevel.WARNING)
		if entry.recessive_species != &"":
			entry.recessive_species = &""
			emit_change = true
			
	if emit_change:
		entry.emit_changed()


## Clears the genetic link of [param species_id] to its parent species.[br]
## [param clear_dominant] and [param clear_recessive] can be used to specify
## which link to clear.
func unlink_species(species_id: StringName, clear_dominant: bool = true, clear_recessive: bool = true) -> void:
	var entry: NFSpeciesSheet = _species.get(species_id)
	if entry == null:
		return
		
	var emit_change: bool = false
	
	if clear_dominant and not entry.dominant_species.is_empty():
		entry.dominant_species = &""
		emit_change = true
		
	if clear_recessive and not entry.recessive_species.is_empty():
		entry.recessive_species = &""
		emit_change = true
		
	if emit_change:
		entry.emit_changed()


## Returns the dominant parent species of [param species_id].
func get_dominant_species_of(species_id: StringName) -> StringName:
	if _species.has(species_id):
		return _species[species_id].dominant_species
	return &""


## Returns the recessive parent species of [param species_id].
func get_recessive_species_of(species_id: StringName) -> StringName:
	if _species.has(species_id):
		return _species[species_id].recessive_species
	return &""


## Returns [code]true[/code] if [param species_id] is registered.
func has_species(species_id: StringName) -> bool:
	return _species.has(species_id)


## Returns the name of [param species_id]. Returns an empty string if the species
## isn't registered.
func get_species_name(species_id: StringName) -> String:
	if _species.has(species_id):
		return _species[species_id].name
	return ""


## Sets the species name of [param species_id] to [param new_name]
func set_species_name(species_id: StringName, new_name: String) -> void:
	if _species.has(species_id) and _species[species_id].name != new_name:
		_species[species_id].name = new_name
		_species[species_id].emit_changed()


## Returns the description of [param species_id]. Returns an empty string if
## the species isn't registered.
func get_species_description(species_id: StringName) -> String:
	if _species.has(species_id):
		return _species[species_id].description
	return ""


## Sets the description of [param species_id] to [param description].
func set_species_description(species_id: StringName, description: String) -> void:
	if not _species.has(species_id) or _species[species_id].description == description:
		return
	
	_species[species_id].description = description
	_species[species_id].emit_changed()


## Sets the value of [param data_key] to [param data] of the [param species_id].
## If [param data] is [code]null[/code] then [param data_key] is erased.
func set_species_data(species_id: StringName, data_key: String, data: Variant) -> void:
	if not _species.has(species_id):
		return
	
	var update: bool = false
	var target: Dictionary = _species[species_id].custom_data
	
	if data == null:
		update = target.erase(data_key)
	elif not target.has(data_key) or target[data_key] != data:
		target[data_key] = data
		update = true
	
	if update:
		_species[species_id].emit_changed()


## Returns the data with [param data_key] from the [param species_id] or
## [code]null[/code] if the species isn't registered or key doesn't exist.
func get_species_data(species_id: StringName, data_key: String) -> Variant:
	if _species.has(species_id):
		return _species[species_id].custom_data.get(data_key)
	return null


## Returns [code]true[/code] if [param species_id] has custom data with key
## [param data_key].
func species_has_data(species_id: StringName, data_key: String) -> bool:
	return _species.has(species_id) and _species[species_id].custom_data.has(data_key)


## Returns an array with all custom data keys that [param species_id] has.
func species_data_keys(species_id: StringName) -> Array[String]:
	var all_keys: Array[String] = []
	if _species.has(species_id):
		all_keys.assign(_species[species_id].custom_data.keys())
	return all_keys


## Clears all the custom data from [param species_id].
func clear_species_data(species_id: StringName) -> void:
	if not _species.has(species_id) or _species[species_id].custom_data.is_empty():
		return
	_species[species_id].custom_data.clear()
	_species[species_id].emit_changed()


## Sets the stat [param stat_id] to [param value] on the [param species_id].
func set_species_stat_value(species_id: StringName, stat_id: StringName, value: float) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.stats == null:
		NFPluginGameHandler._log_msg(
				"kindred",
				"Stats of species '%s' is Nil. Aborting Set" % species_id,
				NFPluginGameHandler._LogLevel.ERROR)
		return
	
	var update: bool = not _species[species_id].stats.has(stat_id) or _species[species_id].stats.get_entry(stat_id) != value
	_species[species_id].stats.set_entry(stat_id, value)
	if update:
		_species[species_id].emit_changed()


## Returns the value of [param stat_id] assigned to the species [param species_id]
## or 0.0 if the stat isn't assigned on the species.
func get_species_stat_value(species_id: StringName, stat_id: StringName) -> float:
	if not _species.has(species_id):
		return 0.0
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.stats == null:
		return 0.0
	
	return target.stats.get_entry(stat_id) # Already returns 0.0 if not exists


## Returns [code]true[/code] if [param species_id] has [param stat_id] assigned.
func species_has_stat(species_id: StringName, stat_id: StringName) -> bool:
	if not _species.has(species_id):
		return false
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.stats == null:
		return false
	return target.stats.has(stat_id)


## Removes the [param stat_id] from the [param species_id] if it had it assigned.
func erase_species_stat(species_id: StringName, stat_id: StringName) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.stats == null:
		return
	if target.stats.erase(stat_id):
		_species[species_id].emit_changed()


## Sets the [param skill_id] to [param value] on [param species_id].
func set_species_skill_value(species_id: StringName, skill_id: StringName, value: int) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.skills == null:
		return
	
	var update: bool = not target.skills.has(skill_id) or target.skills.get_entry(skill_id) != value
	
	target.skills.set_entry(skill_id, value)
	if update:
		target.emit_changed()


## Returns the value of [param skill_id] assigned to the species with
## [param species_id] or 0 if the skill isn't assigned on the species.
func get_species_skill_value(species_id: StringName, skill_id: StringName) -> int:
	if not _species.has(species_id):
		return 0
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.skills == null:
		return 0
	
	return target.skills.get_entry(skill_id)


## Returns true if [param species_id] has a [param skill_id] assigned.
func species_has_skill(species_id: StringName, skill_id: StringName) -> bool:
	if not _species.has(species_id):
		return false
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.skills == null:
		return false
	
	return target.skills.has(skill_id)


## Erases the assigned [param skill_id] from the [param species_id].
func erase_species_skill(species_id: StringName, skill_id: StringName) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.skills == null:
		return
	
	if target.skills.erase(skill_id):
		_species[species_id].emit_changed()


## Sets [param trait_id] to [param value] on the [param species_id].
func set_species_trait_value(species_id: StringName, trait_id: StringName, value: int) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.traits == null:
		return
	
	var update: bool = not target.traits.has(trait_id) or target.traits.get_entry(trait_id) != value
	
	target.traits.set_entry(trait_id, value)
	if update:
		target.emit_changed()


## Returns the value of [param trait_id] assigned to the species with
## [param species_id] or 0 if the trait isn't assigned on the species.
func get_species_trait_value(species_id: StringName, trait_id: StringName) -> int:
	if not _species.has(species_id):
		return 0
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.traits == null:
		return 0
	
	return target.traits.get_entry(trait_id)


## Returns [code]true[/code] if [param species_id] has an assigned [param trait_id].
func species_has_trait(species_id: StringName, trait_id: StringName) -> bool:
	if not _species.has(species_id):
		return false
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.traits == null:
		return false
	
	return target.traits.has(trait_id)


## Erases the assigned [param trait_id] from the [param species_id].
func erase_species_trait(species_id: StringName, trait_id: StringName) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.traits == null:
		return
	
	if target.traits.erase(trait_id):
		target.emit_changed()


## Erases all the assigned stats of [param species_id].
func clear_species_stats(species_id: StringName) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.stats == null:
		return
	
	if not target.stats.is_empty():
		target.stats.clear()
		target.emit_changed()


## Erases all the assigned skills of [param species_id].
func clear_species_skills(species_id: StringName) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.skills == null:
		return
	
	if not target.skills.is_empty():
		target.skills.clear()
		target.emit_changed()


## Erases all the assigned traits of [param species_id].
func clear_species_traits(species_id: StringName) -> void:
	if not _species.has(species_id):
		return
	
	var target: NFSpeciesSheet = _species[species_id]
	if target.traits == null:
		return
	
	if not target.traits.is_empty():
		target.traits.clear()
		target.emit_changed()


func _is_ancestor_of(potential_ancestor: StringName, start_species: StringName) -> bool:
	var species_to_validate: Array[StringName] = [start_species]
	
	var visited: Dictionary[StringName, Variant] = {}
	while not species_to_validate.is_empty():
		var current: StringName = species_to_validate.pop_back()
		if current == potential_ancestor:
			return true
		if visited.has(current):
			continue
		visited[current] = null
		
		var species_data: NFSpeciesSheet = _species.get(current)
		if species_data == null:
			continue
		
		var dom: StringName = species_data.dominant_species
		var sub: StringName = species_data.recessive_species
		if not dom.is_empty():
			species_to_validate.append(dom)
		if not sub.is_empty():
			species_to_validate.append(sub)
	
	return false
