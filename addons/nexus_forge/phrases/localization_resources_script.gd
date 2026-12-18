@tool
extends PanelContainer

signal code_editor_variables_requested(path: String)

const BRACKET_HANDLER = preload("res://addons/nexus_forge/discourse/textedit_bracket_handler.gd")
const PhrasesSyntaxHighlighter = preload("res://addons/nexus_forge/discourse/discourse_phrases_syntax_highlighter.gd")
const MAX_LINES: int = 3
const EXTRA_Y_PADDING: int = 8
const MAX_UNDO_STEPS: int = 50

var selected_key_index: int = -1
var selected_format: String = ""

var api_path: String = ""
var map: NFPhraseMap = null:
	set(m):
		map = m
		new_text_button.disabled = m == null
		language_opt_btn.disabled = m == null
		region_opt_btn.disabled = m == null

var save_required: bool = false:
	set(s):
		if map != null:
			_open_files[map.get_instance_id()]["unsaved"] = s
	get:
		if map != null:
			return _open_files[map.get_instance_id()]["unsaved"]
		return false
var text_editor: Window = null
var standard_regex: RegEx = null

var undo: UndoRedo
var _open_files: Dictionary[int, Dictionary] = {}

@onready var search_file_ln_edt: LineEdit = $MainContainer/FilesContainer/SearchContainer/SearchFileLnEdt
@onready var file_menu_button: MenuButton = $MainContainer/FilesContainer/SearchContainer/FileMenuButton
@onready var files_tree: Tree = $MainContainer/FilesContainer/FilesTree
@onready var language_opt_btn: OptionButton = $MainContainer/FilesContainer/LanguageContainer/LangContainer/LanguageOptBtn
@onready var region_opt_btn: OptionButton = $MainContainer/FilesContainer/LanguageContainer/RegionContainer/RegionOptBtn
@onready var search_text_ln_edt: LineEdit = $MainContainer/DataHSplit/TextContainer/HBoxContainer/SearchTextLnEdt
@onready var new_text_button: Button = $MainContainer/DataHSplit/TextContainer/HBoxContainer/NewTextButton
@onready var search_case_ln_edt: LineEdit = $MainContainer/DataHSplit/CaseContainer/HeaderContainer/SearchCaseLnEdt
@onready var argument_opt_btn: OptionButton = $MainContainer/DataHSplit/CaseContainer/HeaderContainer/ArgumentOptBtn
@onready var new_case_btn: Button = $MainContainer/DataHSplit/CaseContainer/HeaderContainer/NewCaseBtn
@onready var default_case_text: TextEdit = $MainContainer/DataHSplit/CaseContainer/CasesContainer/KeyScroll/CasesContainer/DefaultCaseContainer/DefaultCaseText
@onready var expand_default_btn: Button = $MainContainer/DataHSplit/CaseContainer/CasesContainer/KeyScroll/CasesContainer/DefaultCaseContainer/ExpandDefaultBtn


func ready_plugin() -> void:
	text_editor = load("res://addons/nexus_forge/discourse/discourse_text_editor.tscn").instantiate()
	add_child(text_editor)
	text_editor.signal_variables = true
	text_editor.text_code_edit.syntax_highlighter
	text_editor.variable_called.connect(_on_editor_variable_called)
	text_editor.ready_plugin()
	
	var highlighter: NFEditorDialogSyntaxHighlighter = text_editor.text_code_edit.syntax_highlighter
	
	highlighter.set_use_token("&", false)
	highlighter.set_use_token("?", false)
	highlighter.match_unused_under_any = true
	
	standard_regex = RegEx.new()
	standard_regex.compile("\\{(!\\s*[a-zA-Z_][a-zA-Z0-9_]*(?<parens>\\((?:[^()\"]+|\"(?:\\\\.|[^\"\\\\])*\"|(?&parens))*\\))?(?:\\s*\\|(?:[^}\"]|\"(?:\\\\.|[^\"\\\\])*\")+)?\\s*|\\$(?:[^}\"]|\"(?:\\\\.|[^\"\\\\])*\")+)\\}")
	
	files_tree.ready_plugin()
	language_opt_btn.get_popup().min_size = Vector2i.ZERO
	region_opt_btn.get_popup().min_size = Vector2i.ZERO
	
	language_opt_btn.get_popup().max_size = Vector2i(280, 260)
	region_opt_btn.get_popup().max_size = Vector2i(280, 260)
	
	var locale: PackedStringArray = OS.get_locale().split("_")
	locale.resize(2)
	
	file_menu_button.icon = get_theme_icon("GuiTabMenuHl", "EditorIcons")
	
	expand_default_btn.icon = get_theme_icon("DistractionFree", "EditorIcons")
	expand_default_btn.pressed.connect(_on_open_focus_editor_pressed.bind(default_case_text, false))
	
	var def_highlighter: SyntaxHighlighter = PhrasesSyntaxHighlighter.new()
	default_case_text.set_script(BRACKET_HANDLER)
	default_case_text.syntax_highlighter = def_highlighter
	default_case_text.enter_shifts_focus = true
	default_case_text.set_meta(&"old_value", "")
	
	expand_default_btn.disabled = true
	
	_update_choice_textbox_size(default_case_text)
	
	for lang_code in TranslationServer.get_all_languages():
		language_opt_btn.add_item(TranslationServer.get_language_name(lang_code))
		language_opt_btn.set_item_metadata(-1, lang_code)
	
	select_language(locale[0])
	
	region_opt_btn.add_item("- N/A -")
	region_opt_btn.set_item_metadata(0, "")
	
	for country_code in TranslationServer.get_all_countries():
		region_opt_btn.add_item(TranslationServer.get_country_name(country_code))
		region_opt_btn.set_item_metadata(-1, country_code)
	
	region_opt_btn.select(0)
	
	new_text_button.pressed.connect(_on_new_key_field_button_pressed)
	new_case_btn.pressed.connect(_on_new_case_button_pressed)
	argument_opt_btn.item_selected.connect(_on_format_item_selected)
	
	files_tree.map_resource_selected.connect(_on_map_resource_selected)
	search_file_ln_edt.text_changed.connect(_on_file_search_text_changed)
	
	file_menu_button.get_popup().id_pressed.connect(_on_menu_id_pressed)
	files_tree.map_close_pressed.connect(_on_map_close_pressed)
	
	language_opt_btn.item_selected.connect(_on_language_item_selected)
	region_opt_btn.item_selected.connect(_on_region_item_selected)
	
	default_case_text.resized.connect(_update_choice_textbox_size.bind(default_case_text))
	default_case_text.text_changed.connect(_on_text_field_changed.bind(default_case_text))
	default_case_text.focus_exited.connect(_on_case_result_focus_exited.bind(default_case_text))
	
	search_text_ln_edt.text_changed.connect(_on_key_search_text_changed)
	search_case_ln_edt.text_changed.connect(_on_case_search_text_changed)


func can_undo() -> bool:
	if is_instance_valid(undo):
		return undo.has_undo()
	return false


func can_redo() -> bool:
	if is_instance_valid(undo):
		return undo.has_redo()
	return false


func do_undo() -> void:
	var action_name: String = undo.get_current_action_name()
	undo.undo()
	NFPluginGameHandler._log_msg(
		"",
		"Undo: " + action_name,
		NFPluginGameHandler._LogLevel.EDITOR)
	_on_file_edited()


func do_redo() -> void:
	var action_name: String = undo.get_action_name(undo.get_current_action() + 1)
	undo.redo()
	NFPluginGameHandler._log_msg(
		"",
		"Redo: " + action_name,
		NFPluginGameHandler._LogLevel.EDITOR)
	_on_file_edited()


func _on_case_line_text_changed(_text: String = "") -> void:
	_on_file_edited()


func _on_key_line_text_changed(_text: String = "") -> void:
	_on_file_edited()


func _on_erase_case_button_pressed(item: HBoxContainer) -> void:
	var phrase_line: LineEdit = %EntriesContainer.get_child(selected_key_index).get_child(1)
	var phrase_key: String = phrase_line.get_meta(&"old_value")
	var format: String = argument_opt_btn.get_item_text(argument_opt_btn.selected)
	var case_id: String = item.get_child(1).get_meta(&"old_value")
	var case_result: String = item.get_child(2).text
	
	undo.create_action("Erase Case Entry")
	undo.add_do_method(_do_erase_case_entry.bind(phrase_key, format, case_id))
	undo.add_undo_method(_do_add_case_entry.bind(phrase_key, format, case_id, case_result))
	undo.commit_action()


func _on_erase_key_button_pressed(key_node: HBoxContainer) -> void:
	if selected_key_index == key_node.get_index():
		selected_key_index = -1
		selected_format = ""
		clear_cases()
		default_case_text.clear()
		default_case_text.editable = false
		_update_choice_textbox_size(default_case_text)
		argument_opt_btn.clear()
		argument_opt_btn.disabled = true
		new_case_btn.disabled = true
	
	var phrase_id: String = key_node.get_child(1).get_meta(&"old_value")
	var phrase_key: StringName = StringName(phrase_id)
	var data: Dictionary = map._phrases.get(phrase_key, {}).duplicate(true)
	var current_text: String = key_node.get_child(2).text
	
	undo.create_action("Erase Phrase Entry")
	undo.add_do_method(_do_erase_phrase_entry.bind(phrase_id))
	undo.add_undo_method(_do_add_phrase_entry.bind(phrase_id, current_text, data))
	undo.commit_action()


func _on_format_item_selected(idx: int) -> void:
	if selected_format != "":
		save_current_phrase_key()
	
	if selected_key_index < 0:
		return
	
	search_case_ln_edt.text = ""
	search_case_ln_edt.set_meta(&"current_search", "")
	clear_cases()
	
	var phrase_key: StringName = StringName(%EntriesContainer.get_child(selected_key_index).get_child(1).get_meta(&"old_value"))
	var format_argument: String = argument_opt_btn.get_item_text(idx)
	var default_case: String = map.get_case_default(phrase_key, format_argument)
	var valid_formats: Array[String] = []
	var format_color: Color = Color("d0afff")
	
	default_case_text.syntax_highlighter.clear_tokens()
	
	for format in map.get_formats(phrase_key):
		var phrase_match: String = "{" + format + "}"
		default_case_text.syntax_highlighter.add_token(phrase_match, format_color)
		valid_formats.append(phrase_match)
	
	default_case_text.syntax_highlighter.compile_highlighter()
	
	default_case_text.text = default_case
	default_case_text.set_meta(&"old_value", default_case)
	
	_update_choice_textbox_size(default_case_text)
	
	for case in map._phrases[phrase_key]["formats"][format_argument]["cases"]:
		create_case_entry(
				case,
				map.get_case(phrase_key, format_argument, case),
				valid_formats)
	
	selected_format = format_argument


func _on_map_resource_selected(new_map: int) -> void:
	if not _open_files.has(new_map) or _open_files[new_map]["resource"] == map:
		return
	if map != null:
		save_current_resource()
	load_map(_open_files[new_map]["resource"])
	map = _open_files[new_map]["resource"]


func _on_map_close_pressed(closing_map: int, requires_save: bool) -> void:
	if requires_save:
		var unsaved_dialog: AcceptDialog = load("res://addons/nexus_forge/dialogs/unsaved_dialog_script.gd").new()
		unsaved_dialog.dialog_text = "File has unsaved changes\nDo you want to save before closing?"
		unsaved_dialog.title = "Save changes..."
		
		EditorInterface.popup_dialog_centered(unsaved_dialog)
		var result: int = await unsaved_dialog.dialog_finished
		unsaved_dialog.queue_free()
		
		# 0 = save, 1 = don't save, 2 = cancel
		if result == 0: # Save
			var closing_resource: Resource = _open_files[closing_map]["resource"]
			if map == closing_resource:
				save_current_resource()
			ResourceSaver.save(closing_resource)
		elif result == 2: # Cancel
			return
	
	if map == _open_files[closing_map]["resource"]:
		clear_cases()
		selected_format = ""
		expand_default_btn.disabled = true
		selected_key_index = -1
		default_case_text.clear()
		default_case_text.editable = false
		_update_choice_textbox_size(default_case_text)
		argument_opt_btn.clear()
		argument_opt_btn.disabled = true
		new_case_btn.disabled = true
		clear_keys()
		map = null
		undo = null
	
	_open_files[closing_map]["undo"].clear_history()
	_open_files[closing_map]["undo"].free()
	_open_files[closing_map]["undo"] = null
	_open_files.erase(closing_map)
	files_tree.remove_map(closing_map)


func _on_edit_cases_pressed(container: HBoxContainer) -> void:
	var erase_btn: Button = container.get_child(0)
	var text_key: LineEdit = container.get_child(1)
	var text_line: TextEdit = container.get_child(2)
	var expand_button: Button = container.get_child(3)
	var edit_button: Button = container.get_child(4)
	
	if 0 <= selected_key_index:
		var prev_selected: HBoxContainer = %EntriesContainer.get_child(selected_key_index)
		if not selected_format.is_empty():
			save_current_phrase_key()
		
		prev_selected.get_child(0).disabled = false
		prev_selected.get_child(1).editable = true
		prev_selected.get_child(2).editable = true
		prev_selected.get_child(3).disabled = false
		var prev_edt_btn: Button = prev_selected.get_child(4)
		prev_edt_btn.icon = get_theme_icon("Edit", "EditorIcons")
		prev_edt_btn.tooltip_text = "Edit Cases"
		
		clear_cases()
		selected_format = ""
		
		expand_default_btn.disabled = true
		if container.get_index() == selected_key_index:
			selected_key_index = -1
			default_case_text.clear()
			default_case_text.editable = false
			_update_choice_textbox_size(default_case_text)
			argument_opt_btn.clear()
			argument_opt_btn.disabled = true
			new_case_btn.disabled = true
			return
	
	selected_format = ""
	clear_cases()
	erase_btn.disabled = true
	text_key.editable = false
	text_line.editable = false
	expand_button.disabled = true
	expand_default_btn.disabled = false
	edit_button.icon = get_theme_icon("Unlock", "EditorIcons")
	edit_button.tooltip_text = "Unlock"
	selected_key_index = container.get_index()
	
	var phrase_key: StringName = container.get_child(1).get_meta(&"old_value")
	var format_color: Color = Color("d0afff")
	
	if not map.has_entry(phrase_key) or map.get_entry(phrase_key) != text_line.text:
		map.set_entry(phrase_key, text_line.text)
	
	argument_opt_btn.clear()
	
	var existing_formats: Array[String] = map.get_formats(phrase_key)
	var bracketed_formats: Array[String] = []
	default_case_text.syntax_highlighter.clear_tokens()
	
	for existing_key in existing_formats:
		var brack_form: String = "{" + existing_key + "}"
		bracketed_formats.append(brack_form)
		default_case_text.syntax_highlighter.add_token(brack_form, format_color)
		argument_opt_btn.add_item(existing_key)
	
	default_case_text.syntax_highlighter.compile_highlighter()
	
	default_case_text.editable = 0 < argument_opt_btn.item_count
	argument_opt_btn.disabled = not default_case_text.editable
	new_case_btn.disabled = argument_opt_btn.disabled
	
	if argument_opt_btn.item_count == 0:
		return
	
	var argument_format: String = argument_opt_btn.get_item_text(0)
	var default_case: String = map.get_case_default(phrase_key, argument_format)
	argument_opt_btn.select(0)
	default_case_text.text = default_case
	default_case_text.set_meta(&"old_value", default_case)
	_update_choice_textbox_size(default_case_text)
	for custom_case in map._phrases[phrase_key]["formats"][argument_format]["cases"]:
		create_case_entry(
				custom_case,
				map.get_case(phrase_key, argument_format, custom_case),
				bracketed_formats)
	selected_format = argument_format


func _on_new_key_field_button_pressed() -> void:
	var new_id: String = get_valid_id("NEW_PHRASE")
	
	undo.create_action("Add Phrase Entry")
	undo.add_do_method(_do_add_phrase_entry.bind(new_id, ""))
	undo.add_undo_method(_do_erase_phrase_entry.bind(new_id))
	undo.commit_action()
	
	_on_file_edited()


func _on_file_edited(_arg = null) -> void:
	if save_required:
		return
	save_required = true
	files_tree.set_save_required(map.get_instance_id(), true)


func _on_new_case_button_pressed() -> void:
	var new_case_id: String = get_valid_case_id("new case")
	var phrase_line: LineEdit = %EntriesContainer.get_child(selected_key_index).get_child(1)
	var phrase_key: String = phrase_line.get_meta(&"old_value")
	var format: String = argument_opt_btn.get_item_text(argument_opt_btn.selected)
	
	undo.create_action("Add Case Entry")
	undo.add_do_method(_do_add_case_entry.bind(phrase_key, format, new_case_id, ""))
	undo.add_undo_method(_do_erase_case_entry.bind(phrase_key, format, new_case_id))
	undo.commit_action()
	
	_on_file_edited()


func _on_menu_id_pressed(id: int) -> void:
	var map_dialog: FileDialog = load("res://addons/nexus_forge/classes/resource_file_dialog.gd").get_file_browser()
	
	if id == 0: # New Map
		map_dialog.file_mode = map_dialog.FILE_MODE_SAVE_FILE
		map_dialog.title = "New map"
		
	elif id == 1: # Open Map
		map_dialog.file_mode = map_dialog.FILE_MODE_OPEN_FILE
		map_dialog.title = "Open map"
	
	EditorInterface.popup_dialog_centered(map_dialog)
	var result: Array = await map_dialog.dialog_finished # (success: bool, resource_path: String)
	map_dialog.queue_free()
	
	if not result[0]:
		return
	
	if id == 0: # New file
		var lang: String = language_opt_btn.get_selected_metadata().to_lower()
		var reg: String = region_opt_btn.get_selected_metadata().to_upper()
		var locale_code: String = lang if reg.is_empty() else lang + "_" + reg
		
		if 0 <= selected_key_index:
			save_current_resource()
		var new_map: NFPhraseMap = NFPhraseMap.new()
		var new_undo: UndoRedo = UndoRedo.new()
		new_undo.max_steps = MAX_UNDO_STEPS
		new_map.locale = locale_code
		
		if ResourceLoader.has_cached(result[1]):
			new_map.take_over_path(result[1])
		new_map.resource_path = result[1]
		ResourceSaver.save(new_map, result[1])
		files_tree.add_map(new_map, true, false)
		_open_files[new_map.get_instance_id()] = {
			"resource": new_map,
			"undo": new_undo,
			"unsaved": false}
		load_map(new_map)
		map = new_map
	elif id == 1:
		var res_pre: Resource = load(result[1])
		if res_pre is NFPhraseMap:
			if res_pre == map:
				return
			
			if 0 <= selected_key_index:
				save_current_resource()
			var new_id: int = res_pre.get_instance_id()
			if _open_files.has(new_id):
				files_tree.select_map(new_id, false)
			else:
				var new_undo: UndoRedo = UndoRedo.new()
				new_undo.max_steps = MAX_UNDO_STEPS
				_open_files[new_id] = {
					"resource": res_pre,
					"undo": new_undo,
					"unsaved": false}
				files_tree.add_map(res_pre, true, false)
			load_map(res_pre)
			map = res_pre


func _on_key_search_text_changed(text: String) -> void:
	var clean_text: String = text.strip_edges()
	
	if clean_text == search_text_ln_edt.get_meta(&"current_search", ""):
		return
	
	var mode: int = 1 if clean_text.begins_with("key:") else 2 if clean_text.begins_with("text:") else 0
	
	if mode != 0:
		clean_text = clean_text.trim_prefix("key:" if mode == 1 else "text:")
	
	if clean_text.is_empty():
		for node in %EntriesContainer.get_children():
			node.visible = true
	else:
		for node in %EntriesContainer.get_children():
			if mode == 0: # Both
				node.visible = node.get_child(1).text.containsn(clean_text) or node.get_child(2).text.containsn(clean_text)
			elif mode == 1: # Key Only
				node.visible = node.get_child(1).text.containsn(clean_text)
			elif mode == 2: # Text only
				node.visible = node.get_child(2).text.containsn(clean_text)
			
	
	search_text_ln_edt.set_meta(&"current_search", clean_text)


func _on_file_search_text_changed(text: String) -> void:
	files_tree.search_for(text.strip_edges())


func _on_case_search_text_changed(text: String) -> void:
	var clean_text: String = text.strip_edges()
	
	if clean_text == search_case_ln_edt.get_meta(&"current_search", ""):
		return
	
	var mode: int = 1 if clean_text.begins_with("case:") else 2 if clean_text.begins_with("result:") else 0
	
	if mode != 0:
		clean_text = clean_text.trim_prefix("case:" if mode == 1 else "result:")
	
	
	if clean_text.is_empty():
		for case_index in range(1, %CasesContainer.get_child_count()):
			%CasesContainer.get_child(case_index).visible = true
	else:
		for case_index in range(1, %CasesContainer.get_child_count()):
			var case_node: HBoxContainer = %CasesContainer.get_child(case_index)
			if mode == 0: # Both
				case_node.visible = case_node.get_child(0).text.containsn(clean_text) or case_node.get_child(1).text.containsn(clean_text)
			elif mode == 1: # Case
				case_node.visible = case_node.get_child(0).text.containsn(clean_text)
			elif mode == 2: # Format
				case_node.visible = case_node.get_child(1).text.containsn(clean_text)
	
	search_case_ln_edt.set_meta(&"current_search", clean_text)


func plugin_open_resource(resource: NFPhraseMap) -> void:
	if resource == map:
		return
	elif map != null:
		save_current_resource()
	
	if _open_files.has(resource.get_instance_id()):
		files_tree.select_map(resource.get_instance_id(), false)
	else:
		var new_undo: UndoRedo = UndoRedo.new()
		new_undo.max_steps = MAX_UNDO_STEPS
		_open_files[resource.get_instance_id()] = {
			"resource": resource,
			"undo": new_undo,
			"unsaved": false}
		files_tree.add_map(resource, true, false)
	
	load_map(resource)
	map = resource


func get_open_maps() -> Array[String]:
	var maps: Array[String] = []
	for id in _open_files:
		maps.append(_open_files[id]["resource"].resource_path)
	return maps


func open_map_files(files: Array[String]) -> void:
	for file in files:
		if not FileAccess.file_exists(file):
			continue
		var res_load: Resource = load(file)
		if res_load == null or res_load is not NFPhraseMap or _open_files.has(res_load.get_instance_id()):
			continue
		
		var new_undo: UndoRedo = UndoRedo.new()
		new_undo.max_steps = MAX_UNDO_STEPS
		_open_files[res_load.get_instance_id()] = {
			"resource": res_load,
			"undo": new_undo,
			"unsaved": false}
		files_tree.add_map(res_load, false)


func select_language(language_code: String) -> void:
	if language_code.is_empty():
		return
	
	for idx in range(language_opt_btn.item_count):
		if language_opt_btn.get_item_metadata(idx) == language_code:
			language_opt_btn.select(idx)
			language_opt_btn.set_meta(&"old_value", language_opt_btn.get_item_metadata(idx))
			return


func select_region(country_code: String) -> void:
	if country_code.is_empty():
		region_opt_btn.select(0)
		region_opt_btn.set_meta(&"old_value", "")
		return
	
	for idx in range(region_opt_btn.item_count):
		if region_opt_btn.get_item_metadata(idx) == country_code:
			region_opt_btn.select(idx)
			region_opt_btn.set_meta(&"old_value", region_opt_btn.get_item_metadata(idx))
			return


func load_map(new_map: NFPhraseMap) -> void:
	var locale_parts: PackedStringArray = new_map.locale.split("_", false, 1)
	var parts_size: int = locale_parts.size()
	var lang: String = locale_parts[0] if 0 < parts_size else language_opt_btn.get_selected_metadata()
	var reg: String = locale_parts[1] if parts_size == 2 else ""
	clear_keys()
	search_text_ln_edt.text = ""
	search_text_ln_edt.set_meta(&"current_search", "")
	select_language(lang)
	select_region(reg)
	clear_cases()
	search_case_ln_edt.text = ""
	search_case_ln_edt.set_meta(&"current_search", "")
	argument_opt_btn.clear()
	argument_opt_btn.disabled = true
	new_case_btn.disabled = true
	default_case_text.clear()
	default_case_text.editable = false
	expand_default_btn.disabled = true
	_update_choice_textbox_size(default_case_text)
	
	selected_key_index = -1
	selected_format = ""
	
	for key:StringName in new_map.entries():
		create_key_text_entry(key, new_map.get_entry(key))
	
	undo = _open_files[new_map.get_instance_id()]["undo"]


func save_current_phrase_key() -> void:
	if selected_key_index < 0:
		return
	
	var phrase_key: StringName = %EntriesContainer.get_child(selected_key_index).get_child(1).get_meta(&"old_value")
	
	var cases: Dictionary[String, String] = {}
	
	var desired: String = ""
	var modified: String = ""
	var iteration: int = 0
	
	for case_index in range(1, %CasesContainer.get_child_count()):
		var case_entry: HBoxContainer = %CasesContainer.get_child(case_index)
		desired = case_entry.get_child(1).text
		modified = desired
		iteration = 0
		while cases.has(modified):
			iteration += 1
			modified = desired + str(iteration)
		cases[modified] = case_entry.get_child(2).text
	
	map.clear_cases(phrase_key, selected_format)
	
	for case in cases:
		map.set_case(
				phrase_key,
				selected_format,
				case,
				cases[case])
	
	map.set_case_default(phrase_key, selected_format, default_case_text.text)


func clear_keys() -> void:
	for entry in %EntriesContainer.get_children():
		entry.queue_free()


func clear_cases() -> void:
	var default: HBoxContainer = %CasesContainer.get_child(0)
	
	for node in %CasesContainer.get_children():
		if node == default:
			continue
		%CasesContainer.remove_child(node)
		node.queue_free()


func erase_case(case_index: int) -> void:
	var case_count: int = %CasesContainer.get_child_count() - 1
	if case_count <= case_index or case_count <= 0:
		return
	
	var node: HBoxContainer = %CasesContainer.get_child(case_index + 1)
	var default_case: HBoxContainer = %CasesContainer.get_child(0)
	
	if case_count == 1:
		new_case_btn.focus_next = ^""
		node.queue_free()
		return
	
	if case_index == 0: # Removing the first item.
		var second: HBoxContainer = %CasesContainer.get_child(2)
		var def_expand_btn: Button = default_case.get_child(2)
		var second_case_ln: LineEdit = second.get_child(1)
		
		second_case_ln.focus_previous = def_expand_btn.get_path()
		def_expand_btn.focus_next = second_case_ln.get_path()
	elif case_count == case_index + 1: # It's the last item
		var case_text: LineEdit = %CasesContainer.get_child(-2).get_child(1)
		case_text.focus_next = ^""
	else: # It's between 2 items
		var expand_up: Button = %CasesContainer.get_child(case_index).get_child(-1)
		var line_down: LineEdit = %CasesContainer.get_child(case_index + 2).get_child(1)
		
		expand_up.focus_next = line_down.get_path()
		line_down.focus_previous = expand_up.get_path()
	
	%CasesContainer.remove_child(node)
	node.queue_free()


func erase_key(index: int) -> void:
	var item: HBoxContainer = %EntriesContainer.get_child(index)
	var new_child_count: int = %EntriesContainer.get_child_count() - 1
	
	if new_child_count <= 0:
		new_text_button.focus_next = ^""
		item.queue_free()
		return
	
	if index == 0: # It's the first item
		var target_ln: LineEdit = %EntriesContainer.get_child(1).get_child(1)
		new_text_button.focus_next = target_ln.get_path()
		target_ln.focus_previous = new_text_button.get_path()
	elif new_child_count == index: # It's the last item
		var target_btn: Button = %EntriesContainer.get_child(-2).get_child(-1)
		target_btn.focus_next = ^""
	else: # It's between 2 items
		var edit_btn_up: Button = %EntriesContainer.get_child(index - 1).get_child(-1)
		var line_down: LineEdit = %EntriesContainer.get_child(index + 1).get_child(1)
		edit_btn_up.focus_next = line_down.get_path()
		line_down.focus_previous = edit_btn_up.get_path()
	
	item.queue_free()


func save_current_resource() -> void:
	if selected_format != "":
		save_current_phrase_key()
	
	var lang: String = language_opt_btn.get_selected_metadata().to_lower()
	var reg: String = region_opt_btn.get_selected_metadata().to_upper()
	var locale_code: String = lang if reg.is_empty() else lang + "_" + reg
	
	map.locale = locale_code
	
	for key_node in %EntriesContainer.get_children():
		if key_node.is_queued_for_deletion():
			continue
		var entry_key: StringName = StringName(key_node.get_child(1).get_meta(&"old_value"))
		
		# Update the entry first.
		map.set_entry(
				entry_key,
				key_node.get_child(2).text)


func has_unsaved_files() -> bool:
	if map != null:
		var current_focus: Control = get_viewport().gui_get_focus_owner()
		
		if current_focus != null and current_focus is LineEdit and\
			current_focus.is_editing() and current_focus.has_meta(&"map_key_line"):
				if current_focus.get_meta(&"old_value") != current_focus.text:
					return true
	
	for id in _open_files:
		if _open_files[id]["unsaved"]:
			return true
	return false


func save_all() -> void:
	var current_focus: Control = get_viewport().gui_get_focus_owner()
	if current_focus != null and current_focus is LineEdit and\
			current_focus.is_editing() and current_focus.has_meta(&"map_key_line"):
		current_focus.unedit()
		current_focus.editing_toggled.emit(false)
	
	if save_required:
		save_current_resource()
	
	for id in _open_files:
		if _open_files[id]["unsaved"]:
			ResourceSaver.save(_open_files[id]["resource"])
			_open_files[id]["unsaved"] = false
	files_tree.set_save_required_all(false)


func filesystem_resource_removed(resource: Resource) -> void:
	if resource == null:
		return
	var id: int = resource.get_instance_id()
	if not _open_files.has(id):
		return
	
	_open_files[id]["undo"].clear_history()
	_open_files[id]["undo"].free()
	_open_files[id]["undo"] = null
	_open_files.erase(id)
	
	if map == resource:
		clear_cases()
		default_case_text.clear()
		default_case_text.editable = false
		_update_choice_textbox_size(default_case_text)
		argument_opt_btn.clear()
		argument_opt_btn.disabled = true
		clear_keys()
		map = null
		undo = null
	
	files_tree.remove_map(id)


func close_active_map() -> void:
	if map == null:
		return
	
	if save_required:
		var unsaved_dialog: AcceptDialog = load("res://addons/nexus_forge/dialogs/unsaved_dialog_script.gd").new()
		unsaved_dialog.dialog_text = "File has unsaved changes\nDo you want to save before closing?"
		unsaved_dialog.title = "Save changes..."
		
		EditorInterface.popup_dialog_centered(unsaved_dialog)
		var result: int = await unsaved_dialog.dialog_finished
		unsaved_dialog.queue_free()
		
		# 0 = save, 1 = don't save, 2 = cancel
		if result == 0: # Save
			save_current_resource()
			ResourceSaver.save(map)
		elif result == 2: # Cancel
			return
	
	var id: int = map.get_instance_id()
	
	clear_cases()
	selected_format = ""
	expand_default_btn.disabled = true
	selected_key_index = -1
	default_case_text.clear()
	default_case_text.editable = false
	_update_choice_textbox_size(default_case_text)
	argument_opt_btn.clear()
	argument_opt_btn.disabled = true
	new_case_btn.disabled = true
	clear_keys()
	
	files_tree.remove_map(id)
	_open_files[id]["undo"].clear_history()
	_open_files[id]["undo"].free()
	_open_files[id]["undo"] = null
	_open_files.erase(id)
	
	map = null
	undo = null


func create_case_entry(case: String, format: String, highlights: Array) -> void:
	var container: HBoxContainer = HBoxContainer.new()
	var case_line: LineEdit = LineEdit.new()
	var case_text: TextEdit = BRACKET_HANDLER.new()
	var erase_btn: Button = Button.new()
	var highlighter: SyntaxHighlighter = PhrasesSyntaxHighlighter.new()
	var expand_text: Button = Button.new()
	var format_color: Color = Color("d0afff")
	
	for token in highlights:
		if typeof(token) != TYPE_STRING:
			continue
		highlighter.add_token(token, format_color)
	
	highlighter.compile_highlighter()
	
	case_line.text = case
	case_line.text_changed.connect(_on_case_line_text_changed)
	case_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	case_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	case_line.size_flags_stretch_ratio = 1.0
	case_line.custom_minimum_size = Vector2(115.0, 33.0)
	case_line.set_meta(&"old_value", case)
	case_line.set_meta(&"map_key_line", case_line)
	
	case_text.syntax_highlighter = highlighter
	case_text.caret_blink = true
	case_text.placeholder_text = "Case format"
	case_text.custom_minimum_size.y = 33.0
	case_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	case_text.size_flags_stretch_ratio = 2.0
	case_text.text = format
	case_text.enter_shifts_focus = true
	case_text.set_meta(&"old_value", format)
	
	erase_btn.tooltip_text = "Erase case"
	erase_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	erase_btn.flat = true
	erase_btn.icon = get_theme_icon("Remove", "EditorIcons")
	erase_btn.custom_minimum_size = Vector2(33.0, 33.0)
	erase_btn.pressed.connect(_on_erase_case_button_pressed.bind(container))
	
	expand_text.tooltip_text = "Open Editor"
	expand_text.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expand_text.flat = true
	expand_text.custom_minimum_size = Vector2(33.0, 33.0)
	expand_text.icon = get_theme_icon("DistractionFree", "EditorIcons")
	expand_text.pressed.connect(_on_open_focus_editor_pressed.bind(case_text, false))
	
	container.add_child(erase_btn)
	container.add_child(case_line)
	container.add_child(case_text)
	container.add_child(expand_text)
	
	%CasesContainer.add_child(container)
	
	if %CasesContainer.get_child_count() <= 2: # It's the first item added
		expand_default_btn.focus_next = case_line.get_path()
		case_line.focus_previous = expand_default_btn.get_path()
	else: # We've added more before
		var prev_case: HBoxContainer = %CasesContainer.get_child(-2)
		case_line.focus_previous = prev_case.get_child(3).get_path()
		prev_case.get_child(3).focus_next = case_line.get_path()
	
	case_line.focus_next = case_text.get_path()
	case_text.focus_previous = case_line.get_path()
	case_text.focus_next = expand_text.get_path()
	expand_text.focus_previous = case_text.get_path()
	
	case_line.text_submitted.connect(_on_case_key_text_submitted.bind(case_line))
	case_line.editing_toggled.connect(_on_case_edit_toggled.bind(case_line))
	
	case_text.resized.connect(_update_choice_textbox_size.bind(case_text))
	case_text.text_changed.connect(_on_text_field_changed.bind(case_text))
	case_text.focus_exited.connect(_on_case_result_focus_exited.bind(case_text))


func create_key_text_entry(key: String, text_entry: String) -> void:
	var container: HBoxContainer = HBoxContainer.new()
	var erase_button: Button = Button.new()
	var key_line: LineEdit = LineEdit.new()
	var expand_button: Button = Button.new()
	var edit_button: Button = Button.new()
	var text_editor: TextEdit = BRACKET_HANDLER.new()
	var highligher: NFEditorDialogSyntaxHighlighter = NFEditorDialogSyntaxHighlighter.new()
	var entries: VBoxContainer = %EntriesContainer
	
	highligher.set_use_token("&", false)
	highligher.set_use_token("?", false)
	highligher.match_unused_under_any = true
	
	text_editor.syntax_highlighter = highligher
	text_editor.enter_shifts_focus = true
	
	key_line.caret_blink = true
	key_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key_line.custom_minimum_size = Vector2(115.0, 33.0)
	key_line.placeholder_text = "Key"
	key_line.text = key
	key_line.set_meta(&"old_value", key)
	key_line.set_meta(&"map_key_line", key_line)
	key_line.size_flags_stretch_ratio = 1.0
	
	erase_button.icon = get_theme_icon("Remove", "EditorIcons")
	erase_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	erase_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	erase_button.tooltip_text = "Erase key"
	erase_button.flat = true
	erase_button.custom_minimum_size = Vector2(33.0, 33.0)
	
	text_editor.text = text_entry
	text_editor.caret_blink = true
	text_editor.custom_minimum_size.y = 33.0
	text_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_editor.placeholder_text = "Phrase Text"
	text_editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_editor.size_flags_stretch_ratio = 2.0
	text_editor.set_meta(&"old_value", text_entry)
	
	edit_button.custom_minimum_size = Vector2(33.0, 33.0)
	edit_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit_button.flat = true
	edit_button.icon = get_theme_icon("Edit", "EditorIcons")
	edit_button.tooltip_text = "Edit Cases"
	
	expand_button.custom_minimum_size = Vector2(33.0, 33.0)
	expand_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expand_button.flat = true
	expand_button.icon = get_theme_icon("DistractionFree", "EditorIcons")
	expand_button.tooltip_text = "Open Editor"
	
	container.add_child(erase_button)
	container.add_child(key_line)
	container.add_child(text_editor)
	container.add_child(expand_button)
	container.add_child(edit_button)
	
	entries.add_child(container)
	
	if 0 < entries.get_child_count() - 1:
		var edit_btn: Button = entries.get_child(-2).get_child(-1)
		edit_btn.focus_next = key_line.get_path()
		key_line.focus_previous = edit_btn.get_path()
	else:
		new_text_button.focus_next = key_line.get_path()
		key_line.focus_previous = new_text_button.get_path()
	
	key_line.focus_next = text_editor.get_path()
	key_line.focus_neighbor_right = text_editor.get_path()
	
	text_editor.focus_previous = key_line.get_path()
	text_editor.focus_neighbor_left = key_line.get_path()
	text_editor.focus_next = expand_button.get_path()
	
	expand_button.focus_next = edit_button.get_path()
	expand_button.focus_previous = text_editor.get_path()
	
	edit_button.focus_previous = expand_button.get_path()
	
	key_line.text_changed.connect(_on_key_line_text_changed)
	key_line.text_submitted.connect(_on_case_key_text_submitted.bind(key_line))
	key_line.editing_toggled.connect(_on_phrase_key_edit_toggled.bind(key_line))
	
	text_editor.text_changed.connect(_on_text_field_changed.bind(text_editor))
	text_editor.resized.connect(_update_choice_textbox_size.bind(text_editor))
	text_editor.focus_exited.connect(_on_phrase_text_focus_exited.bind(text_editor))
	
	erase_button.pressed.connect(_on_erase_key_button_pressed.bind(container))
	expand_button.pressed.connect(_on_open_focus_editor_pressed.bind(text_editor, true))
	edit_button.pressed.connect(_on_edit_cases_pressed.bind(container))


func set_text_code_editor_variable_paths(paths: Array[Dictionary]) -> void:
	if not text_editor.visible:
		return
	
	text_editor.display_completion_options_variables(paths)


func _on_language_item_selected(idx: int) -> void:
	var old_language: String = language_opt_btn.get_meta(&"old_value")
	var new_lang: String = language_opt_btn.get_item_metadata(idx)
	
	if new_lang == old_language:
		return
	
	_on_file_edited()
	language_opt_btn.set_meta(&"old_value", new_lang)
	undo.create_action("Set Language")
	undo.add_do_method(select_language.bind(new_lang))
	undo.add_undo_method(select_language.bind(old_language))
	undo.commit_action(false)


func _on_region_item_selected(idx: int) -> void:
	var old_region: String = region_opt_btn.get_meta(&"old_value")
	var new_region: String = region_opt_btn.get_item_metadata(idx)
	
	if new_region == old_region:
		return
	
	_on_file_edited()
	region_opt_btn.set_meta(&"old_value", new_region)
	undo.create_action("Set Region")
	undo.add_do_method(select_region.bind(new_region))
	undo.add_undo_method(select_region.bind(old_region))
	undo.commit_action(false)


func _on_case_key_text_submitted(_text: String, field: LineEdit) -> void:
	var next_node: Control = field.find_next_valid_focus()
	if next_node != null:
		next_node.grab_focus()


func _update_choice_textbox_size(box: TextEdit) -> void:
	if box.size.x <= 0 or not box.is_visible_in_tree():
		return
	
	box.scroll_fit_content_height = true
	var total_visual_lines: int = 0
	for i in range(box.get_line_count()):
		total_visual_lines += 1 + box.get_line_wrap_count(i)
	if total_visual_lines <= MAX_LINES:
		box.custom_minimum_size.y = 0
		box.queue_redraw.call_deferred()
		return
	box.scroll_fit_content_height = false
	
	var new_height: float = MAX_LINES * box.get_line_height() + EXTRA_Y_PADDING
	if new_height != box.custom_minimum_size.y:
		box.custom_minimum_size.y = new_height
		box.queue_redraw.call_deferred()


func _on_text_field_changed(field: TextEdit) -> void:
	_update_choice_textbox_size(field)
	_on_file_edited()


func _on_open_focus_editor_pressed(target: TextEdit, is_key: bool) -> void:
	if text_editor.visible:
		return
	
	if is_key:
		var methods: Dictionary[String, Variant] = {}
		var standard_formats: Dictionary[String, Variant] = {}
		
		for method in get_api_user_methods():
			methods[method] = null
		
		for rgx_match in standard_regex.search_all(target.text):
			var text: String = rgx_match.get_string(1)
			var token: String = text[0]
			
			if token == "!" or token == "$":
				continue
			else:
				standard_formats[text] = null
		
		text_editor.variables.clear()
		text_editor.methods.assign(methods.keys())
		text_editor.plain_formats.assign(standard_formats.keys())
		text_editor.signal_variables = true
	else:
		var methods: Dictionary[String, Variant] = {}
		var variables: Dictionary[String, Variant] = {}
		var standard_formats: Dictionary[String, Variant] = {}
		
		for rgx_match in standard_regex.search_all(%EntriesContainer.get_child(selected_key_index).get_child(2).text):
			var text: String = rgx_match.get_string(1)
			var token: String = text[0]
			
			if token == "!":
				methods[text.substr(1)] = null
			elif token == "$":
				variables[text.substr(1)] = null
			else:
				standard_formats[text] = null
		
		text_editor.methods.assign(methods.keys())
		text_editor.plain_formats.assign(standard_formats.keys())
		text_editor.variables.assign(variables.keys())
		
		text_editor.signal_variables = false
	
	text_editor.set_code_text(target.text)
	text_editor.popup_centered()
	text_editor.grab_code_focus()
	
	var result: Array = await text_editor.action_finished
	
	if result[0]:
		if target.text != result[1]:
			target.text = result[1]
			_update_choice_textbox_size(target)


func _on_editor_variable_called(path: String) -> void:
	code_editor_variables_requested.emit(path.strip_edges().simplify_path())


func get_api_user_methods() -> Array[String]:
	if api_path.is_empty() or not FileAccess.file_exists(api_path):
		var all_classes: Array[Dictionary] = ProjectSettings.get_global_class_list()
		for class_entry in all_classes:
			if class_entry["class"] == "NFPhraseAPI":
				api_path = class_entry["path"]
				break
	
	var methods: Array[String] = []
	if api_path.is_empty() or not FileAccess.file_exists(api_path):
		NFPluginGameHandler._log_msg(
				"phrase maps - editor",
				"Unable to locate NFPhraseAPI class file",
				NFPluginGameHandler._LogLevel.ERROR)
		return methods
	
	var api_script: Script = load(api_path)
	
	for method:Dictionary in api_script.get_script_method_list():
		if method["return"]["type"] == TYPE_NIL:
			continue
		
		methods.append(method["name"])
	
	return methods


func get_valid_id(desired: String, ignore_node: LineEdit = null) -> String:
	var all_ids: Dictionary[String, Variant] = {}
	
	for node in %EntriesContainer.get_children():
		if node.is_queued_for_deletion():
			continue
		var line: LineEdit = node.get_child(1)
		if line == ignore_node:
			continue
		var key: String = line.text
		all_ids[key] = null
	
	if not all_ids.has(desired):
		return desired
	
	var modified: String = desired.strip_edges()
	var base: String = modified
	var trailing_data: Dictionary = NFStringUtils.get_trailing_integer(modified)
	var iteration: int = trailing_data["integer"]
	if trailing_data["has_integer"]:
		base = base.trim_suffix(str(iteration))
	
	while all_ids.has(modified):
		iteration += 1
		modified = base + str(iteration)
	
	return modified


func get_valid_case_id(desired: String, ignore_node: LineEdit = null) -> String:
	var all_ids: Dictionary[String, Variant] = {}
	
	for node_idx in range(1, %CasesContainer.get_child_count()):
		var node: HBoxContainer = %CasesContainer.get_child(node_idx)
		if node.is_queued_for_deletion():
			continue
		var item: LineEdit = node.get_child(1)
		if item == ignore_node:
			continue
		
		var key: String = item.text
		all_ids[key] = null
	
	if not all_ids.has(desired):
		return desired
	
	var modified: String = desired.strip_edges()
	var base: String = modified
	var trailing_data: Dictionary = NFStringUtils.get_trailing_integer(modified)
	var iteration: int = trailing_data["integer"]
	if trailing_data["has_integer"]:
		base = base.trim_suffix(str(iteration))
	
	while all_ids.has(modified):
		iteration += 1
		modified = base + str(iteration)
	
	return modified


func _on_phrase_key_edit_toggled(is_toggled: bool, line: LineEdit) -> void:
	if is_toggled:
		return
	
	var old_key: String = line.get_meta(&"old_value")
	var new_key: String = get_valid_id(line.text, line)
	
	if new_key == old_key:
		if line.text != new_key:
			line.text = new_key
		return
	
	undo.create_action("Rename Phrase Key")
	undo.add_do_method(_do_update_prase_key.bind(old_key, new_key))
	undo.add_undo_method(_do_update_prase_key.bind(new_key, old_key))
	undo.commit_action()


func _on_phrase_text_focus_exited(field: TextEdit) -> void:
	if not field.editable:
		return
	
	var old_value: String = field.get_meta(&"old_value")
	var new_value: String = field.text
	
	if new_value == old_value:
		return
	
	var phrase_key_line: LineEdit = field.get_parent().get_child(1)
	var phrase_key: StringName = StringName(phrase_key_line.get_meta(&"old_value"))
	var old_data: Dictionary = map._phrases.get(phrase_key, {}).duplicate(true)
	
	undo.create_action("Edit Phrase Text")
	undo.add_do_method(_do_update_phrase_text.bind(phrase_key, new_value))
	undo.add_undo_method(_do_update_phrase_text.bind(phrase_key, old_value, old_data))
	undo.commit_action()


func _on_case_edit_toggled(is_toggled: bool, line: LineEdit) -> void:
	if is_toggled:
		return
	
	var old_value: String = line.get_meta(&"old_value")
	var new_value: String = get_valid_case_id(line.text, line)
	if new_value == old_value:
		if line.text != new_value:
			line.text = new_value
		return
	
	var phrase_line: LineEdit = %EntriesContainer.get_child(selected_key_index).get_child(1)
	var phrase_key: StringName = StringName(phrase_line.get_meta(&"old_value"))
	var format: String = argument_opt_btn.get_item_text(argument_opt_btn.selected)
	
	undo.create_action("Rename Case Key")
	undo.add_do_method(_do_update_case_key.bind(phrase_key, format, old_value, new_value))
	undo.add_undo_method(_do_update_case_key.bind(phrase_key, format, new_value, old_value))
	undo.commit_action()


func _on_case_result_focus_exited(field: TextEdit) -> void:
	if undo == null:
		return
	
	var is_default: bool = field == default_case_text
	var old_value: String = field.get_meta(&"old_value")
	var new_value: String = field.text
	
	if new_value == old_value:
		return
	
	var phrase_line: LineEdit = %EntriesContainer.get_child(selected_key_index).get_child(1)
	var phrase_key: StringName = StringName(phrase_line.get_meta(&"old_value"))
	var format: String = argument_opt_btn.get_item_text(argument_opt_btn.selected)
	
	if is_default:
		undo.create_action("Edit Default Case")
		undo.add_do_method(_do_update_case_default_result.bind(phrase_key, format, new_value))
		undo.add_undo_method(_do_update_case_default_result.bind(phrase_key, format, old_value))
		undo.commit_action()
	else:
		var case_line: LineEdit = field.get_parent().get_child(1)
		var case_text: String = case_line.get_meta(&"old_value")
		undo.create_action("Edit Case Result")
		undo.add_do_method(_do_update_case_result.bind(phrase_key, format, case_text, new_value))
		undo.add_undo_method(_do_update_case_result.bind(phrase_key, format, case_text, old_value))
		undo.commit_action()


func _do_update_prase_key(from: String, to: String) -> void:
	var target_line: LineEdit = null
	
	if map._phrases.has(from):
		map._phrases[to] = map._phrases[from]
		map._phrases.erase(from)
	
	for item in %EntriesContainer.get_children():
		if item.is_queued_for_deletion():
			continue
		var line: LineEdit = item.get_child(1)
		
		if line.get_meta(&"old_value") == from:
			target_line = line
			break
	
	if target_line == null:
		return
	
	target_line.text = to
	target_line.set_meta(&"old_value", to)


func _do_update_phrase_text(on_key: String, to: String, data: Dictionary = {}) -> void:
	var idx: int = -1
	var erase_btn: Button = null
	var text_key: LineEdit = null
	var target_line: TextEdit = null
	var expand_button: Button = null
	var edit_button: Button = null
	var phrase_key: StringName = StringName(on_key)
	
	if data.is_empty():
		map.set_entry(phrase_key, to)
	else:
		map._phrases[phrase_key] = data.duplicate(true)
	
	for item in %EntriesContainer.get_children():
		if item.is_queued_for_deletion():
			continue
		var line: LineEdit = item.get_child(1)
		
		if line.get_meta(&"old_value") == on_key:
			idx = item.get_index()
			erase_btn = item.get_child(0)
			text_key = item.get_child(1)
			target_line = item.get_child(2)
			expand_button = item.get_child(3)
			edit_button = item.get_child(4)
			break
	
	if idx < 0:
		return
	
	if 0 <= selected_key_index and selected_key_index == idx:
		edit_button.icon = get_theme_icon("Edit", "EditorIcons")
		edit_button.tooltip_text = "Edit Cases"
		clear_cases()
		selected_format = ""
		expand_default_btn.disabled = true
		selected_key_index = -1
		default_case_text.clear()
		default_case_text.editable = false
		_update_choice_textbox_size(default_case_text)
		argument_opt_btn.clear()
		argument_opt_btn.disabled = true
		new_case_btn.disabled = true
		
		erase_btn.disabled = false
		text_key.editable = true
		target_line.editable = true
		expand_button.disabled = false
		edit_button.disabled = false
	
	target_line.text = to
	target_line.set_meta(&"old_value", to)


func _do_update_case_key(from_phrase: String, on_format: String, from_case: String, to_case: String) -> void:
	var phrase_key: StringName = StringName(from_phrase)
	var case_result: String = map.get_case(phrase_key, on_format, from_case)
	map.set_case(phrase_key, on_format, to_case, case_result)
	map.remove_case(phrase_key, on_format, from_case)
	
	if selected_key_index < 0:
		return
	
	for item in %EntriesContainer.get_children():
		if item.is_queued_for_deletion():
			continue
		var line: LineEdit = item.get_child(1)
		if line.get_meta(&"old_value") == from_phrase:
			if item.get_index() == selected_key_index:
				for case_idx in range(1, %CasesContainer.get_child_count()):
					var case_line: LineEdit = %CasesContainer.get_child(case_idx).get_child(1)
					if case_line.get_meta(&"old_value") == from_case:
						case_line.text = to_case
						case_line.set_meta(&"old_value", to_case)
						return
			else:
				return


func _do_update_case_result(from_phrase: String, on_format: String, on_case: String, to_result: String) -> void:
	var phrase_key: StringName = StringName(from_phrase)
	map.set_case(phrase_key, on_format, on_case, to_result)
	
	if selected_key_index < 0:
		return
	
	for item in %EntriesContainer.get_children():
		if item.is_queued_for_deletion():
			continue
		var line: LineEdit = item.get_child(1)
		if line.get_meta(&"old_value") == from_phrase:
			if item.get_index() == selected_key_index:
				for case_idx in range(1, %CasesContainer.get_child_count()):
					var case_container: HBoxContainer = %CasesContainer.get_child(case_idx)
					var case_line: LineEdit = case_container.get_child(1)
					if case_line.get_meta(&"old_value") == on_case:
						var case_value: TextEdit = case_container.get_child(2)
						case_value.text = to_result
						case_value.set_meta(&"old_value", to_result)
						return
			else:
				return


func _do_update_case_default_result(from_phrase: String, on_format: String, to: String) -> void:
	map.set_case_default(from_phrase, on_format, to)
	
	if selected_key_index < 0:
		return
	
	for item in %EntriesContainer.get_children():
		if item.is_queued_for_deletion():
			continue
		var line: LineEdit = item.get_child(1)
		if line.get_meta(&"old_value") == from_phrase:
			if item.get_index() == selected_key_index:
				default_case_text.text = to
				default_case_text.set_meta(&"old_value", to)
			break


func _do_add_phrase_entry(key: String, text: String, data: Dictionary = {}) -> void:
	if data.is_empty():
		map.set_entry(StringName(key), text)
	else:
		map._phrases[StringName(key)] = data
	create_key_text_entry(key, text)


func _do_erase_phrase_entry(key: String) -> void:
	var target_index: int = -1
	
	map.erase_entry(StringName(key))
	
	for item in %EntriesContainer.get_children():
		if item.is_queued_for_deletion():
			continue
		var line: LineEdit = item.get_child(1)
		if line.get_meta(&"old_value") == key:
			target_index = item.get_index()
			break
	
	if target_index < 0:
		return
	
	if selected_key_index == target_index:
		selected_key_index = -1
		selected_format = ""
		clear_cases()
		default_case_text.clear()
		default_case_text.editable = false
		_update_choice_textbox_size(default_case_text)
		argument_opt_btn.clear()
		argument_opt_btn.disabled = true
		new_case_btn.disabled = true
	
	erase_key(target_index)


func _do_add_case_entry(phrase_key: String, format: String, case_key: String, case_result: String) -> void:
	map.set_case(StringName(phrase_key), format, case_key, case_result)
	
	if selected_key_index < 0:
		return
	
	var current_phrase_line: LineEdit = %EntriesContainer.get_child(selected_key_index).get_child(1)
	if current_phrase_line.get_meta(&"old_value") != phrase_key:
		return
	
	if argument_opt_btn.selected < 0 or argument_opt_btn.get_item_text(argument_opt_btn.selected) != format:
		return
	
	var all_formats: Array[String] = []
	
	for item in map.get_formats(StringName(phrase_key)):
		var phrase_match: String = "{" + item + "}"
		all_formats.append(phrase_match)
	
	create_case_entry(case_key, case_result, all_formats)


func _do_erase_case_entry(phrase_key: String, format: String, case_key: String) -> void:
	map.remove_case(StringName(phrase_key), format, case_key)
	
	if selected_key_index < 0:
		return
	
	var current_phrase_line: LineEdit = %EntriesContainer.get_child(selected_key_index).get_child(1)
	if current_phrase_line.get_meta(&"old_value") != phrase_key:
		return
	
	if argument_opt_btn.selected < 0 or argument_opt_btn.get_item_text(argument_opt_btn.selected) != format:
		return
	
	var target_index: int = -1
	for case_idx in range(1, %CasesContainer.get_child_count()):
		var case_node: HBoxContainer = %CasesContainer.get_child(case_idx)
		if case_node.is_queued_for_deletion():
			continue
		var case_line: LineEdit = case_node.get_child(1)
		if case_line.get_meta(&"old_value") == case_key:
			target_index = case_idx
			break
	
	if 0 < target_index:
		erase_case(target_index - 1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for id in _open_files:
			_open_files[id]["undo"].clear_history()
			_open_files[id]["undo"].free()
			_open_files[id]["undo"] = null
			undo = null
