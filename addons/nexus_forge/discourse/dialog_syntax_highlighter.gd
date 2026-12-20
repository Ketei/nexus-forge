@tool
class_name NFEditorDialogSyntaxHighlighter
extends SyntaxHighlighter


static var _method_name_regex: RegEx = null

static var _token_colors: Dictionary[String, Color] = {}

var _use_tokens: Dictionary[String, bool] = {}

## Determines the fallback behavior for tokens that have been disabled
## via [method NFEditorDialogSyntaxHighlighter.set_use_token].
## If [code]true[/code], matched tokens that are currently disabled
## will fall back to being highlighted as generic [code]*[/code] tokens
## If [code]false[/code], disabled tokens are skipped entirely by
## the highlighter and will retain the default font color.
var match_unused_under_any: bool = false


static func _static_init() -> void:
	_method_name_regex = RegEx.new()
	_method_name_regex.compile("^[a-zA-Z_][a-zA-Z0-9_]*$")
	
	_token_colors = {
			"!": Color("57b3fa"), # Methods
			"$": Color("41ffb1"), # Variables
			"&": Color("ffeda1"), # Format Strings
			"?": Color("ff7085"), # Random Picks
			"*": Color("d0afff")} # Everything Else


func _init() -> void:
	for token in _token_colors.keys():
		_use_tokens[token] = true


func _get_line_syntax_highlighting(line: int) -> Dictionary:
	var color_map: Dictionary = {}
	var text_edit: TextEdit = get_text_edit()
	
	if text_edit == null:
		return color_map
	
	var text: String = text_edit.get_line(line)
	var default_col: Color = text_edit.get_theme_color(&"font_color")
	var length: int = text.length()
	var i: int = 0
	
	while i < length:
		if text[i] != "{":
			i += 1
			continue
	
		var block_end: int = _find_matching_brace(text, i)
		if block_end == -1:
			i += 1
			continue
	
		var outer_token: String = _resolve_outer_token(text, i + 1, block_end)
		var outer_color: Color = default_col
		var has_outer_color: bool = false
	
		if _is_token_active(outer_token, text, i + 1, block_end):
			var effective_token: String = _effective_token(outer_token)
			outer_color = _token_colors.get(effective_token, _token_colors["*"])
			has_outer_color = true
			color_map[i] = {"color": outer_color}
	
		if has_outer_color:
			if outer_token == "!" or outer_token == "?":
				_apply_inner_token_colors(text, i + 1, block_end, outer_color, color_map)
			if not color_map.has(block_end + 1):
				color_map[block_end + 1] = {"color": default_col}
	
		i = block_end + 1
	
	return color_map


func _find_matching_brace(text: String, open_index: int) -> int:
	var depth: int = 0
	var in_string: bool = false
	var i: int = open_index
	
	while i < text.length():
		var ch: String = text[i]
		if ch == "\\":
			i += 2
			continue
		if ch == "\"":
			in_string = not in_string
		elif not in_string:
			if ch == "{":
				depth += 1
			elif ch == "}":
				depth -= 1
				if depth == 0:
					return i
		i += 1
	
	return -1


func _resolve_outer_token(text: String, start: int, end: int) -> String:
	var i: int = start
	while i < end and _is_whitespace(text[i]):
		i += 1
	if i >= end:
		return ""
	var ch: String = text[i]
	if ch == "!" or ch == "$" or ch == "&" or ch == "?":
		return ch
	return ""


func _effective_token(token: String) -> String:
	if _use_tokens.get(token, false):
		return token
	if match_unused_under_any:
		return "*"
	return ""


func _is_token_active(token: String, text: String, start: int, end: int) -> bool:
	var effective: String = _effective_token(token)
	if effective == "":
		return false
	if effective == "*":
		return _use_tokens.get("*", true)
	var body: String = text.substr(start, end - start).strip_edges()
	return body.length() > 1


func _apply_inner_token_colors(text: String, start: int, end: int, outer_color: Color, color_map: Dictionary) -> void:
	var i: int = start
	var in_string: bool = false
	
	while i < end:
		var ch: String = text[i]
		# Changed: skip escaped characters both inside and outside quotes
		if ch == "\\":
			i += 2
			continue
		if ch == "\"":
			in_string = not in_string
			i += 1
			continue
	
		if not in_string and (ch == "$" or ch == "!"):
			var token_color: Color = _token_colors.get(ch, outer_color)
			var token_enabled: bool = _use_tokens.get(ch, false)
	
			if ch == "$":
				var var_end: int = _scan_variable_end(text, i + 1, end)
				if var_end > i + 1 and token_enabled:
					color_map[i] = {"color": token_color}
					color_map[var_end] = {"color": outer_color}
					i = var_end
					continue
			elif ch == "!":
				var name_end: int = _scan_identifier_end(text, i + 1, end)
				var method_name: String = text.substr(i + 1, name_end - (i + 1))
				if _is_valid_method_name(method_name) and token_enabled:
					color_map[i] = {"color": token_color}
					color_map[name_end] = {"color": outer_color}
					i = name_end
					continue
	
		i += 1


func _scan_variable_end(text: String, start: int, end: int) -> int:
	var i: int = start
	while i < end:
		var ch: String = text[i]
		if ch == "|" or ch == "," or ch == ")" or ch == "(" or ch == "}" or _is_whitespace(ch):
			break
		i += 1
	return i


func _scan_identifier_end(text: String, start: int, end: int) -> int:
	var i: int = start
	while i < end:
		var ch: String = text[i]
		if not _is_ident_char(ch):
			break
		i += 1
	return i


func _is_valid_method_name(name: String) -> bool:
	if name.is_empty():
		return false
	return _method_name_regex.search(name) != null


func _is_ident_char(ch: String) -> bool:
	var code: int = ch.unicode_at(0)
	var is_upper: bool = code >= 65 and code <= 90
	var is_lower: bool = code >= 97 and code <= 122
	var is_digit: bool = code >= 48 and code <= 57
	return is_upper or is_lower or is_digit or ch == "_"


func _is_whitespace(ch: String) -> bool:
	return ch == " " or ch == "\t" or ch == "\n" or ch == "\r"


## Sets if the highlighter should use any of the defined tokens.[br]
## Currently available: [code]![/code], [code]$[/code], [code]&[/code],
## [code]?[/code] and [code]*[/code].[br] 
## Token [code]*[/code] represents anything contained within curly brackets.
func set_use_token(token: String, use: bool) -> void:
	if _use_tokens.has(token):
		_use_tokens[token] = use
