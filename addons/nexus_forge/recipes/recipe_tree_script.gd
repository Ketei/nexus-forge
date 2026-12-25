@tool
extends NFIDTree


signal recipe_selected(id: StringName)
signal recipe_id_changed(from: StringName, to: StringName)
signal recipe_erased(id: StringName, index: int)


var current_search: String = ""


func ready_plugin() -> void:
	create_item()
	
	item_selected.connect(_on_item_selected, CONNECT_DEFERRED)
	item_edited.connect(_on_item_edited)
	button_clicked.connect(_on_button_clicked)


func _gui_input(event: InputEvent) -> void:
	if not has_focus():
		return
	
	if event is InputEventKey:
		if event.echo or not event.pressed:
			return
		
		if event.keycode == KEY_F2 and get_selected() != null:
			edit_selected()
			accept_event()


func _on_button_clicked(item: TreeItem, _column: int, id: int, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_LEFT:
		return
	
	if id == 0:
		recipe_erased.emit(item.get_metadata(0), item.get_index())
		item.free()


func _on_item_edited() -> void:
	var edited: TreeItem = get_edited()
	var valid_id: String = get_unique_id(
			get_root(),
			edited.get_text(0),
			edited)
	
	if valid_id == String(edited.get_metadata(0)):
		return
	
	var old_id: StringName = edited.get_metadata(0)
	var new_id: StringName = StringName(valid_id)
	
	edited.set_text(0, valid_id)
	edited.set_metadata(0, new_id)
	
	recipe_id_changed.emit(old_id, new_id)


func _on_item_selected() -> void:
	recipe_selected.emit(
			get_selected().get_metadata(0))


func add_recipe(recipe_id: StringName, index: int = -1, select: bool = false, emit_selected: bool = true) -> void:
	var new_rcp: TreeItem = get_root().create_child()
	new_rcp.set_text(0, String(recipe_id))
	new_rcp.set_metadata(0, recipe_id)
	new_rcp.set_editable(0, true)
	new_rcp.add_button(
			0,
			get_theme_icon("Remove", "EditorIcons"),
			0,
			false,
			"Erase recipe")
	
	if index != -1:
		var root: TreeItem = get_root()
		var child_count: int = root.get_child_count()
		var actual_index: int = wrapi(
				clampi(index, -child_count, child_count - 1),
				0,
				child_count)
		if new_rcp.get_index() != actual_index:
			if actual_index == 0:
				new_rcp.move_before(root.get_first_child())
			else:
				new_rcp.move_after(root.get_child(actual_index - 1))
	
	if select:
		new_rcp.select(0)
		scroll_to_item.call_deferred(new_rcp)
		if emit_selected:
			recipe_selected.emit(recipe_id)


func get_selected_recipe() -> StringName:
	var selected: TreeItem = get_selected()
	if selected == null:
		return &""
	return selected.get_metadata(0)


func update_recipe_id(from: StringName, to: StringName) -> void:
	for item in get_root().get_children():
		if item.get_metadata(0) == from:
			item.set_text(0, String(to))
			item.set_metadata(0, to)
			break


func select_recipe(recipe_id: StringName, emit_selected: bool) -> bool:
	for item in get_root().get_children():
		if item.get_metadata(0) == recipe_id:
			set_block_signals(true)
			item.select(0)
			set_block_signals(false)
			scroll_to_item.call_deferred(item)
			if emit_selected:
				recipe_selected.emit(recipe_id)
			return true
	return false


func remove_recipe(recipe_id: StringName) -> bool:
	for recipe in get_root().get_children():
		if recipe.get_metadata(0) == recipe_id:
			recipe.free()
			return true
	return false


func clear_recipes() -> void:
	for item in get_root().get_children():
		item.free()


func recipes() -> Array[String]:
	var all_recipes: Array[String] = []
	for item in get_root().get_children():
		all_recipes.append(item.get_text(0))
	return all_recipes


func search_text(text: String) -> void:
	if text == current_search:
		return
	for item in get_root().get_children():
		item.visible = text.is_empty() or item.get_text(0).containsn(text)
	current_search = text
	
