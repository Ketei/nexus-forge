@tool
@icon("res://addons/nexus_forge/icons/dna.svg")
class_name NFSpeciesCatalog
extends Resource
## A resource holding species basic data.
##
## This resource holds values for names, description, data, stats, skills and
## traits in a raw form (String, int, float, etc.)[br]
## For stats, skills and traits it can hold the values for non-existent properties
## but these will be ignored when calling a method that returns an object.

# When inheriting stats, after the multiplication, it'll be snapped to this
# decimal step.
const _INHERITANCE_SNAP_VALUE: float = 0.001
# This is not meant to be edited manually, as the exporter will clean it,
# losing any custom species stats/skills/traits added manually.
@export_storage var _species: Dictionary[StringName, Dictionary] = {}


func _species_stat_data(species_id: StringName, use_inheritance: bool) -> Dictionary[StringName, float]:
	var stats: Dictionary[StringName, float] = {}
	
	if not _species.has(species_id):
		return stats
	
	stats.assign(_species[species_id]["stats"])
	
	if not use_inheritance:
		return stats
	
	var dilution_factor: float = clampf(
			ProjectSettings.get_setting(
					NFPluginGameHandler.get_setting_path(
							"species_genetic_dilution"),
					0.0),
			0.0,
			1.0)
	
	var recessive_parent: StringName = _species[species_id]["parent_recessive"]
	var dominant_parent: StringName = _species[species_id]["parent_dominant"]
	
	if not _species.has(dominant_parent):
		return stats
	
	var dilute_parents: bool = ProjectSettings.get_setting(
			NFPluginGameHandler.get_setting_path(
					"species_dilute_parents"),
			false)
	
	var dilution_multiplier: float = 1.0
	
	if dilute_parents:
		dilution_multiplier -= dilution_factor
	
	if dilution_multiplier <= 0:
		return stats
	
	var explored_species: Dictionary[StringName, Variant] = {
		dominant_parent: null}
	
	if _species.has(recessive_parent):
		var dominant_genes: Dictionary = _species[dominant_parent]["stats"]
		var recessive_genes: Dictionary = _species[recessive_parent]["stats"]
		var hybrid_genes: Dictionary[StringName, float] = {}
		
		for stat_id in dominant_genes.keys():
			var full_value: float = 0.0
			if recessive_genes.has(stat_id):
				full_value = ((
							(dominant_genes[stat_id] * 0.75) +\
							(recessive_genes[stat_id] / 4.0)
						) * dilution_multiplier)
				
			else:
				full_value = (dominant_genes[stat_id] *\
						dilution_multiplier)
			
			hybrid_genes[stat_id] = snappedf(
					full_value,
					_INHERITANCE_SNAP_VALUE)
		
		for stat_id in recessive_genes.keys():
			if hybrid_genes.has(stat_id):
				continue
			var full_value: float = (
					(recessive_genes[stat_id] / 2.0) *\
					dilution_multiplier)
			
			hybrid_genes[stat_id] = snappedf(
					full_value,
					_INHERITANCE_SNAP_VALUE)
		
		stats.merge(hybrid_genes)
		explored_species[recessive_parent] = null
	else:
		var dominant_genes: Dictionary[StringName, float] = {}
		for stat_id in _species[dominant_parent]["stats"].keys():
			var full_value: float = (
					_species[dominant_parent]["stats"][stat_id] *\
					dilution_multiplier)
			
			dominant_genes[stat_id] = snappedf(
					full_value,
					_INHERITANCE_SNAP_VALUE)
		stats.merge(dominant_genes)
	
	dominant_parent = _species[dominant_parent]["parent_dominant"]
	
	if dilution_multiplier <= dilution_factor:
		return stats
	
	while _species.has(dominant_parent) and dilution_factor < dilution_multiplier and not dominant_parent.is_empty() and not explored_species.has(dominant_parent):
		dilution_multiplier -= dilution_factor
		explored_species[dominant_parent] = null
		for stat in _species[dominant_parent]["stats"].keys():
			if stats.has(stat):
				continue
			var full_value: float = (
					_species[dominant_parent]["stats"][stat] *\
					dilution_multiplier)
			stats[stat] = snappedf(
					full_value,
					_INHERITANCE_SNAP_VALUE)
		
		dominant_parent = _species[dominant_parent]["parent_dominant"]
	
	return stats


func _species_skill_data(species_id: StringName, use_inheritance: bool) -> Dictionary[StringName, int]:
	var skills: Dictionary[StringName, int] = {}
	
	if not _species.has(species_id):
		return skills
	
	skills.assign(_species[species_id]["skills"])
	
	if not use_inheritance:
		return skills
	
	var dilution_factor: float = clampf(
			ProjectSettings.get_setting(
					NFPluginGameHandler.get_setting_path(
							"species_genetic_dilution"),
					0.0),
			0.0,
			1.0)
	
	var recessive_parent: StringName = _species[species_id]["parent_recessive"]
	var dominant_parent: StringName = _species[species_id]["parent_dominant"]
	
	if not _species.has(dominant_parent):
		return skills
	
	var dilute_parents: bool = ProjectSettings.get_setting(
			NFPluginGameHandler.get_setting_path(
					"species_dilute_parents"),
			false)
	
	var dilution_multiplier: float = 1.0
	
	if dilute_parents:
		dilution_multiplier -= dilution_factor
	
	if dilution_multiplier <= 0:
		return skills
	
	var explored_species: Dictionary[StringName, Variant] = {
		dominant_parent: null}
	
	if _species.has(recessive_parent):
		var dominant_genes: Dictionary = _species[dominant_parent]["skills"]
		var recessive_genes: Dictionary = _species[recessive_parent]["skills"]
		var hybrid_genes: Dictionary[StringName, int] = {}
		
		for skill_id in dominant_genes.keys():
			if recessive_genes.has(skill_id):
				hybrid_genes[skill_id] = roundi(
						((dominant_genes[skill_id] * 0.75) +\
						(recessive_genes[skill_id] / 4.0)) *\
						dilution_multiplier)
			else:
				hybrid_genes[skill_id] = roundi(
						dominant_genes[skill_id] *\
						dilution_multiplier)
		
		for skill_id in recessive_genes.keys():
			if hybrid_genes.has(skill_id):
				continue
			hybrid_genes[skill_id] = roundi(
					(recessive_genes[skill_id] / 2.0) *\
					dilution_multiplier)
		
		skills.merge(hybrid_genes)
		explored_species[recessive_parent] = null
	else:
		var dominant_genes: Dictionary[StringName, int] = {}
		for skill_id in _species[dominant_parent]["skills"].keys():
			dominant_genes[skill_id] = roundi(
					_species[dominant_parent]["skills"][skill_id] *\
					dilution_multiplier)
		
		skills.merge(dominant_genes)
	
	dominant_parent = _species[dominant_parent]["parent_dominant"]
	
	if dilution_multiplier <= dilution_factor:
		return skills
	
	while _species.has(dominant_parent) and dilution_factor < dilution_multiplier and not dominant_parent.is_empty() and not explored_species.has(dominant_parent):
		dilution_multiplier -= dilution_factor
		explored_species[dominant_parent] = null
		for skill in _species[dominant_parent]["skills"].keys():
			if skills.has(skill):
				continue
			skills[skill] = roundi(
					_species[dominant_parent]["skills"][skill] *\
					dilution_multiplier)
			
		dominant_parent = _species[dominant_parent]["parent_dominant"]
	
	return skills


func _species_trait_data(species_id: StringName, use_inheritance: bool) -> Dictionary[StringName, int]:
	var traits: Dictionary[StringName, int] = {}
	
	if not _species.has(species_id):
		return traits
	
	traits.assign(_species[species_id]["traits"])
	
	if not use_inheritance:
		return traits
	
	var dilution_factor: float = clampf(
			ProjectSettings.get_setting(
					NFPluginGameHandler.get_setting_path(
							"species_genetic_dilution"),
					0.0),
			0.0,
			1.0)
	
	var recessive_parent: StringName = _species[species_id]["parent_recessive"]
	var dominant_parent: StringName = _species[species_id]["parent_dominant"]
	
	if not _species.has(dominant_parent):
		return traits
	
	var dilute_parents: bool = ProjectSettings.get_setting(
			NFPluginGameHandler.get_setting_path(
					"species_dilute_parents"),
			false)
	
	var dilution_multiplier: float = 1.0
	
	if dilute_parents:
		dilution_multiplier -= dilution_factor
	
	if dilution_multiplier <= 0:
		return traits
	
	var explored_species: Dictionary[StringName, Variant] = {
		dominant_parent: null}
	
	if _species.has(recessive_parent):
		var dominant_genes: Dictionary = _species[dominant_parent]["traits"]
		var recessive_genes: Dictionary = _species[recessive_parent]["traits"]
		var hybrid_genes: Dictionary[StringName, int] = {}
		
		for trait_id in dominant_genes.keys():
			if recessive_genes.has(trait_id):
				hybrid_genes[trait_id] = roundi(
							(
								(dominant_genes[trait_id] * 0.75) +\
								(recessive_genes[trait_id] / 4.0)
							) * dilution_multiplier)
			else:
				hybrid_genes[trait_id] = roundi(
						dominant_genes[trait_id] *\
						dilution_multiplier)
		
		for trait_id in recessive_genes.keys():
			if hybrid_genes.has(trait_id):
				continue
			hybrid_genes[trait_id] = roundi(
					(recessive_genes[trait_id] / 2.0) *\
					dilution_multiplier)
		
		traits.merge(hybrid_genes)
		explored_species[recessive_parent] = null
	else:
		var dominant_genes: Dictionary[StringName, int] = {}
		for trait_id in _species[dominant_parent]["traits"].keys():
			dominant_genes[trait_id] = roundi(
					_species[dominant_parent]["traits"][trait_id] *\
					dilution_multiplier)
		
		traits.merge(dominant_genes)
	
	dominant_parent = _species[dominant_parent]["parent_dominant"]
	
	if dilution_multiplier <= dilution_factor:
		return traits
	
	while _species.has(dominant_parent) and dilution_factor < dilution_multiplier and not dominant_parent.is_empty() and not explored_species.has(dominant_parent):
		dilution_multiplier -= dilution_factor
		explored_species[dominant_parent] = null
		for trait_id in _species[dominant_parent]["traits"].keys():
			if traits.has(trait_id):
				continue
			traits[trait_id] = roundi(
					_species[dominant_parent]["traits"][trait_id] *
					dilution_multiplier)
			
		dominant_parent = _species[dominant_parent]["parent_dominant"]
	
	return traits

## Returns a [NFSpeciesSheet] with data, stats, skills and traits of the species.
## Stats, skills and traits will have inherited values from the parent species
## if [code]settings/species_use_genetic_inheritance[/code] is enabled on 
## [code]ProjectSettings/NexusForge[/code].[br]
## Returns [code]null[/code] if the species is not found.
func get_species(species_id: StringName) -> NFSpeciesSheet:
	if not _species.has(species_id):
		return null
	
	var inherit: bool = ProjectSettings.get_setting(
			NFPluginGameHandler.get_setting_path(
					"species_genetic_dilution"), 0.0) < 1.0
	
	var new_species: NFSpeciesSheet = NFSpeciesSheet.new()
	var species_entry: Dictionary = _species[species_id]
	
	new_species.id = species_id
	new_species.name = species_entry["name"]
	new_species.description = species_entry["description"]
	new_species.custom_data.assign(species_entry["custom_data"].duplicate(true))
	new_species.dominant_species = species_entry["parent_dominant"]
	new_species.recessive_species = species_entry["parent_recessive"]
	new_species.stats = get_species_stats(species_id, inherit)
	new_species.skills = get_species_skills(species_id, inherit)
	new_species.traits = get_species_traits(species_id, inherit)
	
	return new_species


## Returns a [NFSpeciesSheet] object containing the base data of a species
## without using inheritance. Useful if you need the base data but
## [code]settings/species_use_genetic_inheritance[/code] is
## [code]On[/code] in [code]ProjectSettings/NexusForge[/code].
func get_species_base(species_id: StringName) -> NFSpeciesSheet:
	if not _species.has(species_id):
		return null
	
	var species_entry: Dictionary = _species[species_id]
	var new_species: NFSpeciesSheet = NFSpeciesSheet.new()
	
	new_species.id = species_id
	new_species.name = species_entry["name"]
	new_species.description = species_entry["description"]
	new_species.dominant_species = species_entry["parent_dominant"]
	new_species.recessive_species = species_entry["parent_recessive"]
	new_species.custom_data.assign(species_entry["custom_data"].duplicate(true))
	new_species.stats = get_species_stats(species_id, false)
	new_species.skills = get_species_skills(species_id, false)
	new_species.traits = get_species_traits(species_id, false)
	
	return new_species


## Returns an array of all registered species.
func species() -> Array[StringName]:
	var all_species: Array[StringName] = []
	all_species.assign(_species.keys())
	return all_species


## Creates a new species with [param species_id] unless it already exists.
func create_species(species_id: StringName, parent_species: StringName = &"", recessive_species: StringName = &"") -> void:
	if _species.has(species_id) or species_id.is_empty():
		return
	elif species_id == parent_species or species_id == recessive_species:
		NFPluginGameHandler._log_msg(
				"kindred",
				"Tried to register species '%s' with itself as their genetic parent. Aborting." % species_id,
				NFPluginGameHandler._LogLevel.ERROR)
		return
	
	var valid_parent: StringName = parent_species if _species.has(parent_species) else &""
	var valid_recessive: StringName = recessive_species
	
	if valid_parent.is_empty() or valid_parent == valid_recessive or not _species.has(valid_recessive):
		valid_recessive = &""
	
	var data: Dictionary[String, Variant] = {}
	var stats: Dictionary[StringName, float] = {}
	var skills: Dictionary[StringName, int] = {}
	var traits: Dictionary[StringName, int] = {}
	var default_data: Dictionary = NFSpeciesSheet.new().custom_data.duplicate(true)
	
	data.assign(default_data)
	
	var new_species: Dictionary[String, Variant] = {
		"parent_dominant": valid_parent,
		"parent_recessive": valid_recessive,
		"name": "",
		"description": "",
		"custom_data": data,
		"stats": stats,
		"skills": skills,
		"traits": traits}
	
	_species[species_id] = new_species


## Returns an array of species IDs that are a subspecies of [param from_species].
## A species is considered a subspecies if [param from_species]
## is registered as either its dominant or recessive parent.
## Returns an empty array if [param from_species] is not found
## or has no subspecies.
func get_subspecies_of(from_species: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	if not _species.has(from_species):
		return ids
	
	for species_id in _species:
		if _species[species_id]["parent_dominant"] == from_species or _species[species_id]["parent_recessive"] == from_species:
			ids.append(species_id)
	
	return ids


## Creates a new species using a [NFSpeciesSheet]. Creation will fail if the species
## already exists.[br]
func register_species(species_sheet: NFSpeciesSheet) -> void:
	if species_sheet == null or species_sheet.id.is_empty() or _species.has(species_sheet.id):
		return
	
	var stats: Dictionary[StringName, float] = {}
	var skills: Dictionary[StringName, int] = {}
	var traits: Dictionary[StringName, int] = {}
	
	if species_sheet.stats != null:
		var stat_block: Dictionary[StringName, int] = NFStatBlock.stats()
		var stat_obj: NFSpeciesStatCatalog = species_sheet.stats
		for stat_id in stat_block.keys():
			if not stat_obj.has(stat_id):
				continue
			var stat_value: float = stat_obj.get_entry(stat_id)
			stats[stat_id] = stat_value
	
	if species_sheet.skills != null:
		var skill_obj: NFSpeciesStatCatalog = species_sheet.skills
		for skill_id in NFSkillSet.skills():
			if not skill_obj.has(skill_id):
				continue
			var skill_value: int = int(skill_obj.get_entry(skill_id))
			skills[skill_id] = skill_value
	
	if species_sheet.traits != null:
		var trait_obj: NFSpeciesStatCatalog = species_sheet.traits
		for trait_id in NFTraitBlock.traits():
			if not trait_obj.has(trait_id):
				continue
			var trait_value: int = int(trait_obj.get_entry(trait_id))
			traits[trait_id] = trait_value
	
	var true_dom: StringName = species_sheet.dominant_species
	var true_sub: StringName = species_sheet.recessive_species
	
	if not true_dom.is_empty() and not _species.has(true_dom):
		true_dom = &""
	if not true_sub.is_empty():
		if true_dom.is_empty() or true_dom == true_sub or not _species.has(true_sub):
			true_sub = &""
	
	var new_species: Dictionary[String, Variant] = {
		"parent_dominant": true_dom,
		"parent_recessive": true_sub,
		"name": species_sheet.name,
		"description": species_sheet.description,
		"custom_data": species_sheet.custom_data.duplicate(true),
		"stats":stats,
		"skills": skills,
		"traits": traits}
	
	_species[species_sheet.id] = new_species


## Erases the given species and clears the link of all subspecies linked
## to [param species_id].
func erase_species(species_id: StringName) -> void:
	if not _species.erase(species_id):
		return
	
	for remaining_species in _species.keys():
		if _species[remaining_species]["parent_dominant"] == species_id:
			_species[remaining_species]["parent_dominant"] = &""
		if _species[remaining_species]["parent_recessive"] == species_id:
			_species[remaining_species]["parent_recessive"] = &""


## Sets the [param species_id] to be a subspecies of [param parent_species].
func link_species(species_id: StringName, parent_species: StringName, recessive_species: StringName = &"") -> void:
	var entry: Variant = _species.get(species_id)
	if entry == null:
		return
	
	if not parent_species.is_empty() and recessive_species == parent_species:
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
	
	if dominant_found:
		entry["parent_dominant"] = parent_species
	else:
		if not parent_species.is_empty():
			NFPluginGameHandler._log_msg(
					"kindred",
					"Attempted to link dominant parent '%s', but it does not exist. Clearing dominant parent." % parent_species,
					NFPluginGameHandler._LogLevel.WARNING)
		entry["parent_dominant"] = &""
	
	if submissive_found:
		entry["parent_recessive"] = recessive_species
	else:
		if not recessive_species.is_empty():
			NFPluginGameHandler._log_msg(
					"kindred",
					"Attempted to link recessive parent '%s', but it does not exist. Clearing recessive parent." % recessive_species,
					NFPluginGameHandler._LogLevel.WARNING)
		entry["parent_recessive"] = &""


## Clears the genetic link of [param species_id] to it's parent species.[br]
## [param clear_dominant] and [param clear_recessive] can be used to specify
## which link to clear.
func unlink_species(species_id: StringName, clear_dominant: bool = true, clear_recessive: bool = true) -> void:
	var entry: Variant = _species.get(species_id)
	if entry == null:
		return
	
	if clear_dominant:
		entry["parent_dominant"] = &""
	if clear_recessive:
		entry["parent_recessive"] = &""


## Returns the parent species of [param species_id].
func get_dominant_species_of(species_id: StringName) -> StringName:
	return _species.get(species_id, NFDictUtils.EMPTY).get("parent_dominant", &"")


## Returns the recessive species of [param species_id].[br]
## Returns an empty StringName if the species isn't found or has
## no parent.
func get_recessive_species_of(species_id: StringName) -> StringName:
	return _species.get(species_id, NFDictUtils.EMPTY).get("parent_recessive", &"")


## Returns [code]true[/code] if [param species_id] is registered.
func has_species(species_id: StringName) -> bool:
	return _species.has(species_id)


## Returns the name of [param species_id]. Returns an empty string if the species
## isn't registered.
func get_species_name(species_id: StringName) -> String:
	return _species.get(species_id, NFDictUtils.EMPTY).get("name", "")


## Sets the species name of [param species_id] to [param new_name]
func set_species_name(species_id: StringName, new_name: String) -> void:
	if not _species.has(species_id):
		return
	
	_species[species_id]["name"] = new_name


## Returns the description of [param species_id]. Returns an empty string if
## the species isn't registered.
func get_species_description(species_id: StringName) -> String:
	return _species.get(species_id, NFDictUtils.EMPTY).get("description", "")


## Sets the description of [param species_id] to [param description].
func set_species_description(species_id: StringName, description: String) -> void:
	if not _species.has(species_id):
		return
	
	_species[species_id]["description"] = description


## Sets the value of [param data_key] to [param data] of the [param species_id].
## If [param data] is [code]null[/code] then [param data_key] is erased.
func set_species_data(species_id: StringName, data_key: String, data: Variant) -> void:
	if not _species.has(species_id):
		return
	
	var s_data: Dictionary = _species[species_id]
	if not s_data.has("custom_data"):
		s_data["custom_data"] = NFDictUtils.create_typed(TYPE_STRING, TYPE_NIL)
	var target: Dictionary = s_data["custom_data"]
	
	if data == null:
		target.erase(data_key)
	else:
		target[data_key] = data


## Returns the data with [param data_key] from the [param species_id] or
## [code]null[/code] if the species isn't registered or key doesn't exist.
func get_species_data(species_id: StringName, data_key: String) -> Variant:
	var e: Dictionary = NFDictUtils.EMPTY
	var custom_data: Dictionary = _species.get(species_id, e).get("custom_data", e)
	
	return custom_data.get(data_key)


## Returns a copy of the custom data of species [param species_id].
func get_species_custom_data(species_id: StringName) -> Dictionary[String, Variant]:
	var entry: Dictionary = _species.get(species_id, NFDictUtils.EMPTY)
	var c_data: Dictionary = entry.get("custom_data", NFDictUtils.EMPTY)
	var custom_data: Dictionary[String, Variant] = {}
	if not c_data.is_empty():
		custom_data.assign(c_data.duplicate(true))
	return custom_data


## Returns [code]true[/code] if [param species_id] has custom data with key
## [param data_key].
func has_species_data(species_id: StringName, data_key: String) -> bool:
	return _species.has(species_id) and _species[species_id]["custom_data"].has(data_key)


## Returns an array with all custom data keys that [param species_id] has.
func species_data_keys(species_id: StringName) -> Array[String]:
	var all_keys: Array[String] = []
	if _species.has(species_id):
		all_keys.assign(_species[species_id]["custom_data"].keys())
	return all_keys


## Clears all the custom data from [param species_id].
func clear_species_data(species_id: StringName) -> void:
	if not _species.has(species_id):
		return
	
	var target: Dictionary = _species[species_id].get("custom_data", NFDictUtils.EMPTY)
	if not target.is_empty():
		_species[species_id]["custom_data"].clear()


## Returns the value of [param stat_id] assigned to the species with
## [param species_id] or 0 if the stat isn't assigned on the species.
func get_species_stat_value(species_id: StringName, stat_id: StringName) -> float:
	var e: Dictionary = NFDictUtils.EMPTY
	var stats_dict: Dictionary = _species.get(species_id, e).get("stats", e)
	var stat_data: Variant = stats_dict.get(stat_id, 0.0)
	
	var type: int = typeof(stat_data)
	if type == TYPE_INT or type == TYPE_FLOAT:
		return stat_data
	return 0.0


## Returns an object with the stats of the [param species_id].[br]
## The species will have inherited the stats of the parent species
## using the [code]Species Genetic Dilution[/code] setting if
## [param inherit] is [code]true[/code].
func get_species_stats(species_id: StringName, inherit: bool = true) -> NFSpeciesStatCatalog:
	var new_block: NFSpeciesStatCatalog = NFSpeciesStatCatalog.new()
	var data_stats: Dictionary[StringName, float] = _species_stat_data(species_id, inherit)
	
	var properties: Dictionary[StringName, int] = NFStatBlock.stats()
	
	for stat in data_stats.keys():
		if not properties.has(stat):
			continue
		new_block.set_entry(stat, data_stats[stat])
	
	return new_block


## Sets the stat [param stat_id] to [param value] on the [param species_id].
func set_species_stat_value(species_id: StringName, stat_id: StringName, value: float) -> void:
	if not _species.has(species_id):
		return
	var data: Dictionary = _species[species_id]
	if not data.has("stats"):
		data["stats"] = NFDictUtils.create_typed(TYPE_STRING_NAME, TYPE_FLOAT)
	var target: Dictionary = data["stats"]
	
	target[stat_id] = value


## Returns [code]true[/code] if [param species_id] has [param stat_id] assigned.
func species_has_stat(species_id: StringName, stat_id: StringName) -> bool:
	return _species.has(species_id) and _species[species_id]["stats"].has(stat_id)


## Removes the [param stat_id] from the [param species_id] if it had it assigned.
func erase_species_stat(species_id: StringName, stat_id: StringName) -> void:
	if _species.has(species_id) and _species[species_id]["stats"].has(stat_id):
		_species[species_id]["stats"].erase(stat_id)


## Sets the [param skill_id] to [param value] on [param species_id].
func set_species_skill_value(species_id: StringName, skill_id: StringName, value: int) -> void:
	if not _species.has(species_id):
		return
	var data: Dictionary = _species[species_id]
	if not data.has("skills"):
		data["skills"] = NFDictUtils.create_typed(TYPE_STRING_NAME, TYPE_INT)
	var target: Dictionary = data["skills"]
	target[skill_id] = value


## Returns the value of [param skill_id] assigned to the species with
## [param species_id] or 0 if the skill isn't assigned on the species.
func get_species_skill_value(species_id: StringName, skill_id: StringName) -> int:
	var e: Dictionary = NFDictUtils.EMPTY
	var skills_dict: Dictionary = _species.get(species_id, e).get("skills", e)
	var data: Variant = skills_dict.get(skill_id, 0)
	
	var type: int = typeof(data)
	
	if type == TYPE_INT or type == TYPE_FLOAT:
		return int(data)
	return 0


## Returns an object with the skills of the [param species_id].[br]
## The species will have inherited the attributes of the parent species
## using the [code]Species Genetic Dilution[/code] setting if
## [param inherit] is [code]true[/code].
func get_species_skills(species_id: StringName, inherit: bool = true) -> NFSpeciesStatCatalog:
	var new_set: NFSpeciesStatCatalog = NFSpeciesStatCatalog.new()
	var data_stats: Dictionary[StringName, int] = _species_skill_data(species_id, inherit)
	
	var properties: Array[StringName] = NFSkillSet.skills()
	
	for stat in data_stats.keys():
		if not properties.has(stat):
			continue
		new_set.set_entry(stat, data_stats[stat])
	
	return new_set


## Returns true if [param species_id] has a [param skill_id] assigned.
func species_has_skill(species_id: StringName, skill_id: StringName) -> bool:
	return _species.has(species_id) and _species[species_id]["skills"].has(skill_id)


## Erases the assigned [param skill_id] from the [param species_id].
func erase_species_skill(species_id: StringName, skill_id: StringName) -> void:
	if _species.has(species_id):
		_species[species_id]["skills"].erase(skill_id)


## Sets [param trait_id] to [param value] on the [param species_id].
func set_species_trait_value(species_id: StringName, trait_id: StringName, value: int) -> void:
	if not _species.has(species_id):
		return
	var data: Dictionary = _species[species_id]
	if not data.has("traits"):
		data["traits"] = NFDictUtils.create_typed(TYPE_STRING_NAME, TYPE_INT)
	var target: Dictionary = data["traits"]
	
	target[trait_id] = value


## Returns the value of [param trait_id] assigned to the species with
## [param species_id] or 0 if the trait isn't assigned on the species.
func get_species_trait_value(species_id: StringName, trait_id: StringName) -> int:
	var e: Dictionary = NFDictUtils.EMPTY
	var traits_dict: Dictionary = _species.get(species_id, e).get("traits", e)
	var data: Variant = traits_dict.get(trait_id, 0)
	
	var type: int = typeof(data)
	if type == TYPE_INT or type == TYPE_FLOAT:
		return int(data)
	return 0


## Returns an object with the traits of the [param species_id].[br]
## The species will have inherited the attributes of the parent species
## using the [code]Species Genetic Dilution[/code] setting if
## [param inherit] is [code]true[/code].
func get_species_traits(species_id: StringName, inherit: bool = true) -> NFSpeciesStatCatalog:
	var new_block: NFSpeciesStatCatalog = NFSpeciesStatCatalog.new()
	var data_stats: Dictionary[StringName, int] = _species_trait_data(species_id, inherit)
	
	var properties: Array[StringName] = NFTraitBlock.traits()
	
	for trait_id in data_stats.keys():
		if not properties.has(trait_id):
			continue
		new_block.set_entry(trait_id, data_stats[trait_id])
	
	return new_block


## Returns [code]true[/code] if [param species_id] has an assigned [param trait_id].
func species_has_trait(species_id: StringName, trait_id: StringName) -> bool:
	return _species.has(species_id) and _species[species_id]["traits"].has(trait_id)


## Erases the assigned [param trait_id] from the [param species_id].
func erase_species_trait(species_id: StringName, trait_id: StringName) -> void:
	if _species.has(species_id):
		_species[species_id]["traits"].erase(trait_id)


## Erases all the assigned stats of [param species_id].
func clear_species_stats(species_id: StringName) -> void:
	if _species.has(species_id):
		_species[species_id]["stats"].clear()


## Erases all the assigned skills of [param species_id].
func clear_species_skills(species_id: StringName) -> void:
	if _species.has(species_id):
		_species[species_id]["skills"].clear()


## Erases all the assigned traits of [param species_id].
func clear_species_traits(species_id: StringName) -> void:
	if _species.has(species_id):
		_species[species_id]["traits"].clear()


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
		
		var species_data: Variant = _species.get(current)
		if species_data == null:
			continue
		
		var dom: StringName = species_data["parent_dominant"]
		var sub: StringName = species_data["parent_recessive"]
		if not dom.is_empty():
			species_to_validate.append(dom)
		if not sub.is_empty():
			species_to_validate.append(sub)
	
	return false
