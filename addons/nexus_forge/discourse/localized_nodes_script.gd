@tool
extends Tree


signal dialog_selected(node_uuid: String)
signal dialog_item_edited(node_uuid: String, desired_id: String)
signal node_delocalization_requested(node: DiscourseGraphNode)

enum ButtonID {
	DELETE,
	RENAME}

const SELECTED_COLOR: Color = Color.SKY_BLUE

var _dialog_tree: TreeItem
var _options_tree: TreeItem
var _text_tree: TreeItem

var all_nodes: Dictionary[String, TreeItem] = {}

var active_dialog: TreeItem = null:
	set(new_dialog):
		if active_dialog != null:
			active_dialog.clear_custom_color(0)
		active_dialog = new_dialog
		if new_dialog != null:
			new_dialog.set_custom_color(0, SELECTED_COLOR)


# Called when the node enters the scene tree for the first time.
func ready_plugin() -> void:
	var root: TreeItem = create_item()
	
	root.collapsed = true
	hide_root = true
	allow_reselect = true
	
	_dialog_tree = root.create_child()
	_options_tree = root.create_child()
	_text_tree = root.create_child()
	
	_dialog_tree.set_text(0, "Dialog")
	_options_tree.set_text(0, "Options")
	_text_tree.set_text(0, "Text")
	
	_dialog_tree.set_selectable(0, false)
	_options_tree.set_selectable(0, false)
	_text_tree.set_selectable(0, false)
	
	item_edited.connect(_on_node_edited)
	button_clicked.connect(_on_button_clicked)
	item_activated.connect(_on_item_activated)
	item_collapsed.connect(_on_item_collapsed, CONNECT_DEFERRED)


func _gui_input(event: InputEvent) -> void:
	if not has_focus():
		return
	
	if event is InputEventKey:
		if event.echo or not event.pressed:
			return
		
		if event.keycode == KEY_F2:
			var selected: TreeItem = get_selected()
			if selected != null and selected.get_parent() != get_root():
				edit_selected(true)
				accept_event()


func _on_item_collapsed(item: TreeItem) -> void:
	if item.collapsed:
		return
	var selected: TreeItem = get_selected()
	if selected == null:
		return
	
	if _is_descendant(selected, item) and _is_tree_hierarchy_uncollapsed(selected):
		set_selected(selected, 0)
		queue_redraw()


func _is_tree_hierarchy_uncollapsed(item: TreeItem) -> bool:
	if item == null:
		return false
	
	var parent: TreeItem = item.get_parent()
	while parent != null:
		if parent.collapsed:
			return false
		parent = parent.get_parent()
	
	return true


func _is_descendant(target: TreeItem, ancestor: TreeItem) -> bool:
	var parent: TreeItem = target.get_parent()
	while parent != null:
		if parent == ancestor:
			return true
		parent = parent.get_parent()
	return false


func _on_button_clicked(item: TreeItem, _column: int, id: int, _mouse_button_index: int) -> void:
	if id == ButtonID.DELETE:
		node_delocalization_requested.emit(item.get_metadata(0)["node"])
	elif id == ButtonID.RENAME:
		item.select(0)
		edit_selected(true)


func _on_item_activated() -> void:
	var selected: TreeItem = get_selected()
	if selected == null or not selected.is_selectable(0):
		return
	active_dialog = selected
	dialog_selected.emit(
			selected.get_metadata(0)["node"].get_node_uuid())


func _on_node_edited() -> void:
	var edited: TreeItem = get_edited()
	
	edited.set_text(0, edited.get_text(0).strip_edges())
	
	if edited.get_text(0) == edited.get_metadata(0)["name"]:
		return
	
	dialog_item_edited.emit(edited.get_metadata(0)["uuid"], edited.get_text(0))


func clear_nodes() -> void:
	for node in all_nodes.values():
		node.free()
	all_nodes.clear()
	
	active_dialog = null


func create_dialog_node(node_name: String, node: DiscourseGraphNode) -> void:
	if all_nodes.has(node.get_node_uuid()):
		return
	create_node_on(_dialog_tree, node_name, node, "DialogNode")


func rename_dialog_node(uuid: String, new_name: String) -> void:
	for node in _dialog_tree.get_children():
		if node.get_metadata(0)["uuid"] == uuid:
			node.set_text(0, new_name)
			node.get_metadata(0)["name"] = new_name
			break


func create_options_node(node_name: String, node: DiscourseGraphNode) -> void:
	if all_nodes.has(node.get_node_uuid()):
		return
	create_node_on(_options_tree, node_name, node, "OptionsNode")


func rename_options_node(uuid: String, new_name: String) -> void:
	for node in _options_tree.get_children():
		if node.get_metadata(0)["uuid"] == uuid:
			node.set_text(0, new_name)
			node.get_metadata(0)["name"] = new_name
			break


func create_localized_text_node(node_name: String, node: DiscourseGraphNode) -> void:
	if all_nodes.has(node.get_node_uuid()):
		return
	create_node_on(_text_tree, node_name, node, "TextNode")


func rename_text_node(uuid: String, new_name: String) -> void:
	for node in _text_tree.get_children():
		if node.get_metadata(0)["uuid"] == uuid:
			node.set_text(0, new_name)
			node.get_metadata(0)["name"] = new_name
			break


func remove_node(uuid: String) -> void:
	if not all_nodes.has(uuid):
		return
	var target: TreeItem = all_nodes[uuid]
	if active_dialog == target:
		active_dialog = null
		dialog_selected.emit("")
	all_nodes.erase(uuid)
	target.free()


func get_active_node_uuid() -> String:
	if is_instance_valid(active_dialog):
		return active_dialog.get_metadata(0)["node"].get_node_uuid()
	return ""


func get_active_node() -> DiscourseGraphNode:
	if is_instance_valid(active_dialog):
		return active_dialog.get_metadata(0)["node"]
	return null


func create_node_on(tree: TreeItem, node_name: String, node: DiscourseGraphNode, default_name: String) -> void:
	var new_node: TreeItem = tree.create_child()
	new_node.set_text(0, node_name)
	new_node.add_button(
			0,
			get_theme_icon("Edit", "EditorIcons"),
			ButtonID.RENAME,
			false,
			"Rename Node")
	new_node.add_button(
			0,
			get_theme_icon("Remove", "EditorIcons"),
			ButtonID.DELETE,
			node.node_type == DiscourseGraphNode.DialogueNodeType.LOCALIZED_TEXT,
			"Delocalize Node")
	new_node.set_metadata(0, {"name": node_name, "node": node, "uuid": node.get_node_uuid()})
	all_nodes[node.get_node_uuid()] = new_node


func select_node(uuid: String) -> void:
	if uuid.is_empty():
		return
	
	for top_tree:TreeItem in [_dialog_tree, _options_tree, _text_tree]:
		for language_node in top_tree.get_children():
			if language_node.get_metadata(0)["node"].get_node_uuid() == uuid:
				language_node.select(0)
				return


func set_node_name(node_uuid: String, new_name: String) -> void:
	if not all_nodes.has(node_uuid):
		return
	var target: TreeItem = all_nodes[node_uuid]
	
	target.set_text(0, new_name)
	target.get_metadata(0)["name"] = new_name


func is_node_localized(node_uuid: String) -> bool:
	return all_nodes.has(node_uuid)
