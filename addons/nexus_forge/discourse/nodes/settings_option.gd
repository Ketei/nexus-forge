@tool
extends DiscourseGraphNode


func _post_init() -> void:
	set_node_id("ChoiceSettings")
	title = "Choice"
	graph_icon = preload("res://addons/nexus_forge/icons/gear_icon.png")
	node_type = DialogueNodeType.SETTINGS_OPTION
	parent_mode = PortMode.OUTPUT
	parent_port = 0
	size = Vector2(180, 170)
	
	var text_override: Label = Label.new()
	var option_available: Label = Label.new()
	var option_unblocked: Label = Label.new()
	var option_hint: Label = Label.new()
	var metadata_label: Label = Label.new()
	
	text_override.text = "Text"
	text_override.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	option_available.text = "Show"
	option_available.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	option_unblocked.text = "Unlocked"
	option_unblocked.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	option_hint.text = "Locked Hint"
	option_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	metadata_label.text = "Metadata"
	option_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	add_field(
			&"connection_and_text_override",
			text_override,
			false,
			SlotConnectionType.VAR_STRING,
			SlotConnectionType.SETTINGS_OPTION)
	
	add_field(
			&"available",
			option_available,
			false,
			SlotConnectionType.VAR_BOOL,
			-1)
	
	add_field(
			&"unblocked",
			option_unblocked,
			false,
			SlotConnectionType.VAR_BOOL,
			-1)
	
	add_field(
			&"hint",
			option_hint,
			false,
			SlotConnectionType.VAR_STRING,
			-1)
	
	add_field(
			&"metadata",
			metadata_label,
			false,
			SlotConnectionType.METADATA)


func _ready() -> void:
	set_input_connection_icon(&"connection_and_text_override", get_theme_icon("String", "EditorIcons"))
	set_input_connection_icon(&"available", get_theme_icon("bool", "EditorIcons"))
	set_input_connection_icon(&"unblocked", get_theme_icon("bool", "EditorIcons"))
	set_input_connection_icon(&"hint", get_theme_icon("String", "EditorIcons"))
	set_input_connection_icon(&"metadata", load("res://addons/nexus_forge/icons/metadata_icon.svg"))
	
	set_slot_color_left(0, COLORS["string"])
	set_slot_color_left(1, COLORS["bool"])
	set_slot_color_left(2, COLORS["bool"])
	set_slot_color_left(3, COLORS["string"])
	set_slot_color_left(4, COLORS["metadata"])
	
	set_slot_color_right(0, COLORS["setting"])


func _get_node_data() -> Dictionary:
	var output_connections: Dictionary = {
		"option_node": get_uuid_and_port_connected_to(PortMode.OUTPUT, 0)}
	var input_connections: Dictionary = {
		"text_override": get_uuid_and_port_connected_to(PortMode.INPUT, 0),
		"option_available": get_uuid_and_port_connected_to(PortMode.INPUT, 1),
		"option_unlocked": get_uuid_and_port_connected_to(PortMode.INPUT, 2),
		"locked_hint": get_uuid_and_port_connected_to(PortMode.INPUT, 3),
		"metadata": get_uuid_and_port_connected_to(PortMode.INPUT, 4)}
	
	return _build_node_data({}, output_connections, input_connections)
