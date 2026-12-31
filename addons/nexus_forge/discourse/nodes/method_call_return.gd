@tool
extends DiscourseGraphNode


signal method_changed(node_uuid: String, old_state: Dictionary, new_state: Dictionary)

static var available_methods: Dictionary[String, Dictionary] = {}

var methods_node: OptionButton


static func _static_init() -> void:
	available_methods = get_user_methods()


func _post_init() -> void:
	set_node_id("CallWithReturn")
	title = "Call Method (Return)"
	graph_icon = get_theme_icon("MemberMethod", "EditorIcons")
	node_type = DialogueNodeType.CALLABLE_RETURN
	parent_mode = PortMode.OUTPUT
	parent_port = 0
	size = Vector2(240, 83)
	
	methods_node = OptionButton.new()
	methods_node.name = &"MethodsOptBtn"
	methods_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	methods_node.fit_to_longest_item = false
	methods_node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	methods_node.custom_minimum_size.y = 32
	
	var method_keys: Array = available_methods.keys()
	method_keys.sort_custom(NFArrayUtils.sort_custom_alphabetically_asc)
	
	for method:String in method_keys:
		methods_node.add_item(method.capitalize())
		methods_node.set_item_metadata(-1, method)
	
	add_field(
			&"methods",
			methods_node,
			false,
			-1,
			SlotConnectionType.VAR_ANY)
	
	
	set_slot_color_right(0, COLORS["method"])
	
	if available_methods.is_empty():
		methods_node.disabled = true
		methods_node.set_meta(&"old_value", "")
	else:
		var method: String = methods_node.get_item_metadata(0)
		methods_node.select(0)
		methods_node.set_meta(&"old_value", method)
		
		load_method(methods_node.get_item_metadata(0))
	
	methods_node.item_selected.connect(_on_method_selected)


func _ready() -> void:
	graph_icon = load("res://addons/nexus_forge/icons/callable_return_icon.svg")
	
	match get_output_port_type(0):
		SlotConnectionType.VAR_INT:
			set_slot_color_left(0, COLORS["integer"])
			set_output_connection_icon(
					&"methods",
					get_theme_icon("int", "EditorIcons"))
		SlotConnectionType.VAR_FLOAT:
			set_slot_color_left(0, COLORS["float"])
			set_output_connection_icon(
					&"methods",
					get_theme_icon("float", "EditorIcons"))
		SlotConnectionType.VAR_BOOL:
			set_slot_color_left(0, COLORS["bool"])
			set_output_connection_icon(
					&"methods",
					get_theme_icon("bool", "EditorIcons"))
		SlotConnectionType.VAR_STRING:
			set_slot_color_left(0, COLORS["string"])
			set_output_connection_icon(
					&"methods",
					get_theme_icon("String", "EditorIcons"))
		_:
			set_slot_color_left(0, COLORS["any"])
			set_output_connection_icon(
					&"methods",
					get_theme_icon("Variant", "EditorIcons"))
	
	for arg_port in range(get_child_count() - 1):
		var id: StringName = StringName("argument_" + str(arg_port + 1))
		
		match get_input_port_type(arg_port):
			SlotConnectionType.VAR_INT:
				set_slot_color_left(0, COLORS["integer"])
				set_input_connection_icon(
						id,
						get_theme_icon("int", "EditorIcons"))
			SlotConnectionType.VAR_FLOAT:
				set_slot_color_left(0, COLORS["float"])
				set_input_connection_icon(
						id,
						get_theme_icon("float", "EditorIcons"))
			SlotConnectionType.VAR_BOOL:
				set_slot_color_left(0, COLORS["bool"])
				set_input_connection_icon(
						id,
						get_theme_icon("bool", "EditorIcons"))
			SlotConnectionType.VAR_STRING:
				set_slot_color_left(0, COLORS["string"])
				set_input_connection_icon(
						id,
						get_theme_icon("String", "EditorIcons"))
			_:
				set_slot_color_left(0, COLORS["any"])
				set_input_connection_icon(
						id,
						get_theme_icon("Variant", "EditorIcons"))


func _get_issues() -> PackedStringArray:
	var issues: PackedStringArray = []
	if is_orphan():
		issues.append("WARNING: Node is orphan.")
	if available_methods.is_empty() and has_any_output(0):
		issues.append("WARNING: Method is connected but no Method is available.")
	var method: String = get_current_method()
	var skipped_previous: bool = false
	for arg_idx in range(0, get_child_count() - 1):
		var has_input: bool = has_any_input(arg_idx)
		if not has_input and not has_default_arg(method, arg_idx):
			issues.append("ERROR: Missing method argument " + str(arg_idx) + ".")
		if has_input:
			if skipped_previous:
				issues.append("ERROR: Passed an argument on index " + str(arg_idx) +" but previous indexes don't have a value.")
	return issues


func _get_node_data() -> Dictionary:
	var inputs: Array[Dictionary] = []
	
	for arg_idx in range(get_child_count() - 1):
		inputs.append(get_uuid_and_port_connected_to(
							PortMode.INPUT,
							arg_idx))
	var output_connections: Dictionary = {
		"caller": get_uuid_and_port_connected_to(PortMode.OUTPUT, 0)}
	var metadata: Dictionary = {
		"method": get_current_method(),
		"arguments": inputs}
	
	return _build_node_data(metadata, output_connections)


func _set_node_data(data: Dictionary) -> void:
	super(data)
	var method_data: Variant = data.get("metadata", NFDictUtils.EMPTY).get("method")
	if typeof(method_data) != TYPE_STRING:
		return
	set_method(method_data)


func _on_method_selected(idx: int) -> void:
	var id: String = methods_node.get_item_metadata(idx)
	var prev_id: String = methods_node.get_meta(&"old_value")
	
	if id == prev_id:
		return
	
	var old_inputs: Array[Dictionary] = []
	for arg_idx in range(get_child_count() - 1):
		old_inputs.append(
				get_uuid_and_port_connected_to(
							PortMode.INPUT,
							arg_idx))
	var original_state: Dictionary = {
		"output_connections": {
			"caller": get_uuid_and_port_connected_to(PortMode.OUTPUT, 0)},
		"metadata": {
			"arguments": old_inputs,
			"method": prev_id}}
	
	load_method(id)
	methods_node.set_meta(&"old_value", id)
	
	var new_inputs: Array[Dictionary] = []
	for arg_idx in range(get_child_count() - 1):
		new_inputs.append(
				get_uuid_and_port_connected_to(
							PortMode.INPUT,
							arg_idx))
	var new_state: Dictionary = {
		"output_connections": {
			"caller": get_uuid_and_port_connected_to(PortMode.OUTPUT, 0)},
		"metadata": {
			"arguments": new_inputs,
			"method": id}}
	
	method_changed.emit(
			get_node_uuid(),
			original_state,
			new_state)


func set_method(method_id: String) -> bool:
	for idx in range(methods_node.item_count):
		if methods_node.get_item_metadata(idx) == method_id:
			methods_node.select(idx)
			methods_node.set_meta(&"old_value", method_id)
			load_method(method_id)
			return true
	return false


func reload_methods(reload_api: bool = true) -> void:
	if reload_api:
		available_methods = get_user_methods()
	
	if available_methods.is_empty():
		if has_any_output(0):
			disconnect_port(PortMode.OUTPUT, 0)
		methods_node.clear()
		clear_input_args()
		methods_node.disabled = true
		methods_node.set_meta(&"old_value", "")
		return
	
	if methods_node.disabled:
		methods_node.disabled = false
	
	var selected_method: String = methods_node.get_selected_metadata() if methods_node.selected != -1 else ""
	var all_methods: Array = available_methods.keys()
	var new_select: int = -1
	
	all_methods.sort_custom(NFArrayUtils.sort_custom_alphabetically_asc)
	
	if selected_method != "":
		new_select = all_methods.find(selected_method)
	
	methods_node.clear()
	
	for method in all_methods:
		methods_node.add_item(method)
		methods_node.set_item_metadata(-1, method)
	
	if new_select != -1:
		methods_node.select(new_select)
		load_method(selected_method)
	elif new_select == -1:
		methods_node.select(0)
		methods_node.set_meta(&"old_value", methods_node.get_item_metadata(0))
		load_method(methods_node.get_item_metadata(0))
		node_updated.emit()


func load_method(method_id: String) -> void:
	if not available_methods.has(method_id):
		return
	
	# Since there is an equal named method, we will check all the arguments.
	var arg_idx: int = -1 # With the index
	var arg_count: int = get_child_count() - 1
	
	for new_argument:Dictionary in available_methods[method_id]["arguments"]:
		arg_idx += 1
		
		# If the new index is equal or larger as the child count, we add the argument.
		# Index 0 to child count 0, means we need to add a new child.
		if arg_count <= arg_idx:
			add_input_arg(new_argument["name"], new_argument["type"])
			arg_count += 1
			continue # And we continue
		
		# We grab the existing argument to repurpose it.
		var current_input_type: int = get_slot_type_left(arg_idx + 1)
		var new_data_type: int = new_argument["type"]
		
		var new_port_type: int = 0
		var new_type_color: String = ""
		var compatible: bool = false
		var new_icon: Texture2D = null
		match new_data_type:
			TYPE_INT:
				new_port_type = SlotConnectionType.VAR_INT
				new_type_color = "integer"
				new_icon = get_theme_icon("int", "EditorIcons")
			TYPE_FLOAT:
				new_port_type = SlotConnectionType.VAR_FLOAT
				new_type_color = "float"
				new_icon = get_theme_icon("float", "EditorIcons")
			TYPE_BOOL:
				new_port_type = SlotConnectionType.VAR_BOOL
				new_type_color = "bool"
				new_icon = get_theme_icon("bool", "EditorIcons")
			TYPE_STRING:
				new_port_type = SlotConnectionType.VAR_STRING
				new_type_color = "string"
				new_icon = get_theme_icon("String", "EditorIcons")
			_:
				new_port_type = SlotConnectionType.VAR_ANY
				new_type_color = "any"
				new_icon = get_theme_icon("Variant", "EditorIcons")
		
		if has_any_input(arg_idx):
			match current_input_type:
				SlotConnectionType.VAR_INT:
					compatible = new_data_type == TYPE_INT
				SlotConnectionType.VAR_FLOAT:
					compatible = new_data_type == TYPE_FLOAT
				SlotConnectionType.VAR_BOOL:
					compatible = new_data_type == TYPE_BOOL
				SlotConnectionType.VAR_STRING:
					compatible = new_data_type == TYPE_STRING
				SlotConnectionType.VAR_ANY: # The current port accepts anything
					# We grab the node that connects to the argument
					var input_target: DiscourseGraphNode = get_node_connected_to_port(PortMode.INPUT, arg_idx)
					# And grab the port type of that node
					var output_type: int = -1 if input_target == null else input_target.get_output_port_type(
							input_target.get_port_connected_to(PortMode.OUTPUT, self, arg_idx))
					
					# And it's compatible if the new port type matches the output
					# port of the node connected to this one or is an "any".
					compatible = output_type == new_port_type or output_type == SlotConnectionType.VAR_ANY
			
			if not compatible: # If it isn't compatible we disconnect it.
				disconnect_port(PortMode.INPUT, arg_idx)
		
		get_index_field(arg_idx + 1).text = new_argument["name"].capitalize()
		
		# If the types don't match we assign the type, change the color and icon.
		if current_input_type != new_port_type:
			var arg_id: StringName = StringName("argument_" + str(arg_idx + 1))
			set_slot_type_left(arg_idx + 1, new_port_type)
			# If error prints because graph nodes are fragile, add an
			# if condition here to only execute if the node is ready
			# on these 2 methods below
			set_input_connection_icon(arg_id, new_icon)
			set_slot_color_left(arg_idx + 1, COLORS[new_type_color])
	
	# Now we fix the output slot
	var new_output_type: int = -1
	var new_output_color: Color
	var icon: Texture2D = null
	match available_methods[method_id]["return_type"]:
		TYPE_INT:
			new_output_type = SlotConnectionType.VAR_INT
			new_output_color = COLORS["integer"]
			icon = get_theme_icon("int", "EditorIcons")
		TYPE_FLOAT:
			new_output_type = SlotConnectionType.VAR_FLOAT
			new_output_color = COLORS["float"]
			icon = get_theme_icon("float", "EditorIcons")
		TYPE_BOOL:
			new_output_type = SlotConnectionType.VAR_BOOL
			new_output_color = COLORS["bool"]
			icon = get_theme_icon("bool", "EditorIcons")
		TYPE_STRING:
			new_output_type = SlotConnectionType.VAR_STRING
			new_output_color = COLORS["string"]
			icon = get_theme_icon("String", "EditorIcons")
		_:
			new_output_type = SlotConnectionType.VAR_ANY
			new_output_color = COLORS["any"]
	
	if get_slot_type_right(0) != new_output_type:
		set_slot_type_right(0, new_output_type)
		set_slot_color_right(0, new_output_color)
		set_output_connection_icon(&"methods", icon)
	
	if has_any_output(0):
		var compatible: bool = true
		var target: DiscourseGraphNode = get_node_connected_to_port(PortMode.OUTPUT, 0)
		var slot_idx: int = target.get_slot_from_port(PortMode.INPUT, get_target_port_connected_to_self(PortMode.OUTPUT, 0))
		var input_type: int = target.get_slot_type_left(slot_idx)
		
		compatible = new_output_type == input_type or input_type == SlotConnectionType.VAR_ANY
		
		if not compatible:
			disconnect_port(PortMode.OUTPUT, 0)
	
	# We do the possible coroutine last, just in case that it isn't called as
	# such.
	var fields_to_remove: Array[StringName] = []
	for item in range(arg_idx + 2, get_child_count()):
		var field_id: StringName = StringName("argument_" + str(item))
		fields_to_remove.append(field_id)
	
	if not fields_to_remove.is_empty():
		remove_fields(fields_to_remove)
		update_node_size.call_deferred()


func get_current_method() -> String:
	if methods_node.selected == -1:
		return ""
	else:
		return methods_node.get_item_metadata(methods_node.selected)


func has_default_arg(method: String, argument_idx: int) -> bool:
	if method.is_empty() or not available_methods.has(method):
		return false
	return available_methods[method]["arguments"][argument_idx]["has_default"]


func add_input_arg(arg_text: String, arg_type: int) -> void:
	var slot_target: int = get_child_count()
	var arg: Label = Label.new()
	var slot_type: SlotConnectionType = SlotConnectionType.VAR_ANY
	var field_id: StringName = StringName("argument_" + str(slot_target))
	
	var input_icon: Texture2D = get_theme_icon("Variant", "EditorIcons")
	var input_color: Color = COLORS["any"]
	arg.custom_minimum_size.y = 24
	arg.text = arg_text.capitalize()
	arg.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	arg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	match arg_type:
		TYPE_INT:
			slot_type = SlotConnectionType.VAR_INT
			input_icon = get_theme_icon("int", "EditorIcons")
			input_color = COLORS["integer"]
		TYPE_FLOAT:
			slot_type = SlotConnectionType.VAR_FLOAT
			input_icon = get_theme_icon("float", "EditorIcons")
			input_color = COLORS["float"]
		TYPE_BOOL:
			slot_type = SlotConnectionType.VAR_BOOL
			input_icon = get_theme_icon("bool", "EditorIcons")
			input_color = COLORS["bool"]
		TYPE_STRING:
			slot_type = SlotConnectionType.VAR_STRING
			input_icon = get_theme_icon("String", "EditorIcons")
			input_color = COLORS["string"]
	
	add_field(
			field_id,
			arg,
			false,
			slot_type,
			-1)
	set_slot_color_left(slot_target, input_color)
	set_input_connection_icon(field_id, input_icon)


func clear_input_args() -> void:
	var field_ids: Array[StringName] = []
	for item in range(get_child_count() - 1, 0, -1):
		var field_id: StringName = StringName("argument_" + str(item))
		field_ids.append(field_id)
	remove_fields(field_ids, -1)
	update_node_size.call_deferred()


func update_node_size() -> void:
	size.y = 0 


static func get_user_methods() -> Dictionary[String, Dictionary]:
	var methods: Dictionary[String, Dictionary] = {}
	
	var api_script: Script = DiscourseAPI
	var api_methods: Array[Dictionary] = api_script.get_script_method_list()
		
	for method:Dictionary in api_methods:
		if method["return"]["type"] == TYPE_NIL:
			continue
		
		var default_count: int = method["default_args"].size()
		var default_index: int = method["args"].size() - default_count
		var args: Array[Dictionary] = []
		var arg_idx: int = -1
		for arg: Dictionary in method["args"]:
			arg_idx += 1
			args.append({
				"name": arg["name"],
				"type": arg["type"],
				"has_default": default_index <= arg_idx})
		methods[method["name"]] = {"return_type": method["return"]["type"], "arguments": args}
	
	return methods
