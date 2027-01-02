@tool
extends DiscourseGraphNode


signal use_code_editor_pressed(uuid: String, target: TextEdit)
signal select_character_pressed(uuid: String, target: LineEdit)
signal character_id_changed(uuid: String, from: String, to: String)
signal dialog_text_changed(uuid: String, from: String, to: String)
signal use_prev_speaker_toggled(uuid: String, toggled: bool)

var free_size: Vector2 = Vector2(350.0, 300.0)
var character_dialog: TextEdit
var use_code_editor_btn: Button
var old_size: Vector2 = Vector2.ZERO

var character_id_ln_edt: LineEdit
var keep_prev_toggle: CheckButton
var char_selector_btn: Button


func _post_init() -> void:
	set_node_id("Dialog")
	title = "Dialog"
	node_type = DialogueNodeType.DIALOG
	parent_mode = PortMode.INPUT
	parent_port = 0
	size = Vector2(350.0, 300.0)
	old_size = size
	custom_minimum_size = Vector2(250.0, 270.0)
	resizable = true
	
	var connection_node: Control = Control.new()
	var id_box: HBoxContainer = HBoxContainer.new()
	var dialog_box: VBoxContainer = VBoxContainer.new()
	var char_id_label: Label = Label.new()
	character_id_ln_edt = LineEdit.new()
	char_selector_btn = Button.new()
	var dialog_label: Label = Label.new()
	var dialog_settings: Label = Label.new()
	var settings_box: HBoxContainer = HBoxContainer.new()
	character_dialog = load("res://addons/nexus_forge/discourse/textedit_bracket_handler.gd").new()
	var highlighter: NFEditorDialogSyntaxHighlighter = NFEditorDialogSyntaxHighlighter.new()
	var flags_container: HBoxContainer = HBoxContainer.new()
	use_code_editor_btn = Button.new()
	keep_prev_toggle = CheckButton.new()
	
	keep_prev_toggle.text = "Keep prev." # Or use prev. I dunno
	keep_prev_toggle.tooltip_text = "Use ID of previous dialogue node"
	keep_prev_toggle.toggled.connect(_on_use_prev_id_toggled, CONNECT_DEFERRED)
	
	use_code_editor_btn.name = &"UseCodeEditorBtn"
	connection_node.name = &"Connection"
	id_box.name = &"IDContainer"
	dialog_box.name = &"DialogContainer"
	char_id_label.name = &"IDLabel"
	character_id_ln_edt.name = &"CharIDLnEdt"
	dialog_label.name = &"DialogLabel"
	character_dialog.name = &"DialogTxtEdt"
	char_selector_btn.name = &"SelectCharBtn"
	keep_prev_toggle.name = &"UsePrevCharIDChkBtn"
	
	character_id_ln_edt.set_meta(&"old_value", "")
	character_dialog.set_meta(&"old_value", "")
	
	char_selector_btn.custom_minimum_size = Vector2(32.0, 32.0)
	char_selector_btn.flat = true
	char_selector_btn.tooltip_text = "Browse Characters"
	char_selector_btn.pressed.connect(_on_select_character_btn_pressed)
	
	connection_node.custom_minimum_size = Vector2(0.0, 32.0)
	char_id_label.text = "Character"
	char_id_label.custom_minimum_size = Vector2(80.0, 0.0)
	character_id_ln_edt.caret_blink = true
	character_id_ln_edt.placeholder_text = "Character ID"
	character_id_ln_edt.custom_minimum_size = Vector2(0.0, 32.0)
	character_id_ln_edt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog_label.text = "Dialog"
	dialog_label.custom_minimum_size = Vector2(0.0, 24.0)
	dialog_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	highlighter.set_use_token("*", false)
	character_dialog.placeholder_text = "Character Dialog"
	character_dialog.size_flags_vertical = Control.SIZE_EXPAND_FILL
	character_dialog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character_dialog.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	character_dialog.caret_blink = true
	character_dialog.syntax_highlighter = highlighter
	
	flags_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog_settings.text = "Settings"
	dialog_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	use_code_editor_btn.custom_minimum_size = Vector2(32.0, 32.0)
	use_code_editor_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	use_code_editor_btn.tooltip_text = "Open Focus Editor"
	use_code_editor_btn.flat = true
	use_code_editor_btn.pressed.connect(_on_use_code_editor_pressed)
	
	settings_box.add_child(dialog_settings)
	settings_box.add_child(keep_prev_toggle)
	
	character_id_ln_edt.text_changed.connect(_on_text_changed)
	character_id_ln_edt.editing_toggled.connect(_on_character_id_edit_toggled)
	character_dialog.text_changed.connect(_on_text_changed)
	character_dialog.focus_exited.connect(_on_dialog_text_focus_exited)
	
	id_box.add_child(char_id_label)
	id_box.add_child(character_id_ln_edt)
	id_box.add_child(char_selector_btn)
	
	flags_container.add_child(dialog_label)
	flags_container.add_child(use_code_editor_btn)
	
	id_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	var connection_field: int = add_field(
			&"connection",
			connection_node,
			false,
			SlotConnectionType.DIALOG,
			SlotConnectionType.DIALOG)
	add_field(
			&"character_id",
			id_box,
			false,
			SlotConnectionType.SETTINGS_CHARACTER,
			-1)
	set_slot_color_left(1, COLORS["setting"])
	
	add_field(
			&"dialog_settings",
			settings_box,
			false,
			SlotConnectionType.SETTINGS_DIALOG,
			-1)
	set_slot_color_left(2, COLORS["setting"])
	
	var flgs_idx: int = add_field(&"flags", flags_container, false, SlotConnectionType.VAR_STRING, -1)
	
	add_field(&"dialog_text", character_dialog, true)
	
	set_slot_color_left(connection_field, COLORS["dialog"])
	set_slot_color_right(connection_field, COLORS["dialog"])
	
	set_slot_color_left(flgs_idx, COLORS.string)


func _ready() -> void:
	graph_icon = preload("res://addons/nexus_forge/icons/speech_bubble.svg")
	set_slot_custom_icon_left(0, flow_icon)
	set_slot_custom_icon_right(0, flow_icon)
	set_input_connection_icon(&"character_id", preload("res://addons/nexus_forge/icons/gear_icon.png"))
	set_input_connection_icon(&"dialog_settings", preload("res://addons/nexus_forge/icons/gear_icon.png"))
	set_input_connection_icon(&"flags", get_theme_icon("String", "EditorIcons"))
	use_code_editor_btn.icon = get_theme_icon("DistractionFree", "EditorIcons")
	get_field(&"character_id").get_child(2).icon = get_theme_icon("Search", "EditorIcons")


func _on_input_connected(input_port: int, from_node: DiscourseGraphNode, _from_port: int) -> void:
	match input_port:
		0:
			if from_node.node_type == DialogueNodeType.DIALOG and character_id_ln_edt.text.strip_edges().is_empty():
				var from_character_id: String = from_node.get_character_id().strip_edges()
				if not from_character_id.is_empty():
					character_id_ln_edt.text = from_character_id
		3:
			free_size = size
			character_dialog.editable = false
			use_code_editor_btn.disabled = true
			get_child(4).visible = false
			custom_minimum_size.y = 160.0
			resizable = false
			set_deferred(&"size", Vector2(size.x, 0))


func _on_input_disconnected(input_port: int, _from_node: DiscourseGraphNode, _from_port: int) -> void:
	match input_port:
		3:
			get_field(&"dialog_text").editable = true
			use_code_editor_btn.disabled = false
			get_child(4).visible = true
			custom_minimum_size.y = 270.0
			resizable = true
			set_deferred(&"size", free_size)


func _get_node_data() -> Dictionary:
	var input_connections: Dictionary = {
		"character_settings": get_uuid_and_port_connected_to(PortMode.INPUT, 1),
		"dialog_settings": get_uuid_and_port_connected_to(PortMode.INPUT, 2),
		"dialog_text_source": get_uuid_and_port_connected_to(PortMode.INPUT, 3)}
	var output_connections: Dictionary = {
		"next_node": get_uuid_and_port_connected_to(PortMode.OUTPUT, 0)}
	
	var metadata: Dictionary = {
		"keep_prev_id": keep_prev_toggle.button_pressed,
		"character_id": character_id_ln_edt.get_meta(&"old_value", "") if keep_prev_toggle.button_pressed else character_id_ln_edt.text,
		"size": size,
		"dialog_text": character_dialog.text.strip_edges()}
	
	return _build_node_data(metadata, output_connections, input_connections)


func _set_node_data(data: Dictionary) -> void:
	super(data)
	
	var metadata: Dictionary = data.get("metadata", NFDictUtils.EMPTY)
	
	if metadata.is_empty():
		return
	
	var character_data: Variant = metadata.get("character_id")
	var dialog_data: Variant = metadata.get("dialog_text")
	var use_prev: bool = NFValidationUtils.get_if_type(
			metadata.get("keep_prev_id"),
			TYPE_BOOL,
			false)
	
	if character_data is String:
		set_character_id(character_data)
	
	if dialog_data is String:
		set_dialog_text(dialog_data)
	
	
	if use_prev is bool:
		set_keep_prev_character_id(use_prev)


func _on_character_id_edit_toggled(is_toggled: bool) -> void:
	if is_toggled:
		return
	
	var old_value: String = character_id_ln_edt.get_meta(&"old_value", "")
	var new_value: String = character_id_ln_edt.text
	
	if new_value == old_value:
		return
	character_id_ln_edt.set_meta(&"old_value", new_value)
	
	character_id_changed.emit(
			get_node_uuid(),
			old_value,
			new_value)


func _on_use_prev_id_toggled(toggled_on: bool) -> void:
	if toggled_on:
		character_id_ln_edt.text = "(Using Previous)"
		character_id_ln_edt.editable = false
		char_selector_btn.disabled = true
	else:
		character_id_ln_edt.text = character_id_ln_edt.get_meta(&"old_value", "")
		character_id_ln_edt.editable = true
		char_selector_btn.disabled = false
	
	use_prev_speaker_toggled.emit(_uuid, toggled_on)


func _on_dialog_text_focus_exited() -> void:
	var old_value: String = character_dialog.get_meta(&"old_value", "")
	var new_value: String = character_dialog.text
	
	if new_value == old_value:
		return
	
	character_dialog.set_meta(&"old_value", new_value)
	
	dialog_text_changed.emit(
			get_node_uuid(),
			old_value,
			new_value)


func _on_text_changed(_text: String = "") -> void:
	node_updated.emit()


func _on_use_code_editor_pressed() -> void:
	var field: TextEdit = get_field(&"dialog_text")
	use_code_editor_pressed.emit(get_node_uuid(), field)


func _on_select_character_btn_pressed() -> void:
	select_character_pressed.emit(get_node_uuid(), character_id_ln_edt)


func set_dialog_text(text: String) -> void:
	character_dialog.text = text
	character_dialog.set_meta(&"old_value", text)


func set_character_id(id: String) -> void:
	if not keep_prev_toggle.button_pressed:
		character_id_ln_edt.text = id
	character_id_ln_edt.set_meta(&"old_value", id)


func set_keep_prev_character_id(keep: bool) -> void:
	keep_prev_toggle.set_pressed_no_signal(keep)
	if keep:
		character_id_ln_edt.text = "(Using Previous)"
		character_id_ln_edt.editable = false
	else:
		character_id_ln_edt.text = character_id_ln_edt.get_meta(&"old_value", "")
		character_id_ln_edt.editable = true


func get_character_id() -> String:
	return character_id_ln_edt.text


func get_dialog_text() -> String:
	return get_field(&"dialog_text").text.strip_edges()
