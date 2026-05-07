extends Control
@export var animation: AnimationPlayer
@export var loading_screen: PackedScene
@export var save_label: Label
@export var buttons: VBoxContainer
@export var sound: PolyphonicMenuAudio

const TWEEN_DURATION: float = 1
const BUTTON_QUANTITY: int = 4
const INVENTORY_MENU_SCENE: PackedScene = preload("res://SampleProject/extra_scenes/inventory_menu.tscn")

var cur_button: int = 0
var tween: Tween
var instructions_open: bool = false
var options_open: bool = false
var _title_options_layer: CanvasLayer
var _title_inv_instance: Node

@onready var instructions_overlay: Control = $"InstructionsOverlay"

enum COMMANDS {
	NEW_GAME,
	CONTINUE,
	INSTRUCTIONS,
	OPTIONS,
	SOUND_SELECT
}

func _ready() -> void:
	InvOptions.ensure_ui_arrow_navigation_keys()
	var ins_title: Label = instructions_overlay.get_node("MarginContainer/ParchmentPanel/VBox/Title")
	var ins_body: Label = instructions_overlay.get_node("MarginContainer/ParchmentPanel/VBox/ScrollContainer/Body")
	var ins_close: Button = instructions_overlay.get_node("MarginContainer/ParchmentPanel/VBox/CloseButton")
	ins_title.text = tr("INSTRUCTIONS_TITLE")
	ins_body.text = tr("TITLE_SCREEN_INSTRUCTIONS_BODY")
	ins_close.text = tr("INSTRUCTIONS_CLOSE")
	ins_close.pressed.connect(_close_instructions)
	buttons.get_child(0).pressed.connect(_on_main_menu_pressed.bind(COMMANDS.NEW_GAME))
	buttons.get_child(1).pressed.connect(_on_main_menu_pressed.bind(COMMANDS.CONTINUE))
	buttons.get_child(2).pressed.connect(_on_main_menu_pressed.bind(COMMANDS.INSTRUCTIONS))
	buttons.get_child(3).pressed.connect(_on_main_menu_pressed.bind(COMMANDS.OPTIONS))
	highlightFocusedButton(0)

func _on_main_menu_pressed(cmd: COMMANDS) -> void:
	if instructions_open or options_open:
		return
	cur_button = cmd
	if cmd == COMMANDS.INSTRUCTIONS:
		_open_instructions()
	elif cmd == COMMANDS.OPTIONS:
		_open_options()
	else:
		animation.play("disappear")

func _process(delta: float) -> void:
	if instructions_open:
		if Input.is_action_just_pressed("ui_cancel"):
			_close_instructions()
			get_viewport().set_input_as_handled()
		return
	if options_open:
		return
	if not animation.is_playing():
		if Input.is_action_just_pressed("ui_accept"):
			if cur_button == COMMANDS.INSTRUCTIONS:
				_open_instructions()
			elif cur_button == COMMANDS.OPTIONS:
				_open_options()
			else:
				animation.play("disappear")
		elif Input.is_action_just_pressed("ui_up"):
			var prev_button: int = cur_button
			cur_button = posmod(cur_button-1, BUTTON_QUANTITY)
			sound.play_sound_effect_from_library("cursor")
			highlightFocusedButton(prev_button)
		elif Input.is_action_just_pressed("ui_down"):
			var prev_button: int = cur_button
			cur_button = posmod(cur_button+1, BUTTON_QUANTITY)
			sound.play_sound_effect_from_library("cursor")
			highlightFocusedButton(prev_button)

func selectOption():
	if tween != null:
		tween.kill()

	match cur_button:
		COMMANDS.NEW_GAME:
			Global.apply_title_pregame_settings_on_next_game = true
			get_tree().change_scene_to_packed(loading_screen)
			Global.load_data = false
		COMMANDS.CONTINUE:
			Global.apply_title_pregame_settings_on_next_game = false
			Global.title_pregame_settings_cache.clear()
			Global.title_pregame_joy_swaps.clear()
			Global.title_pregame_key_swaps.clear()
			get_tree().change_scene_to_packed(loading_screen)
			Global.load_data = true
		COMMANDS.INSTRUCTIONS:
			pass
		COMMANDS.OPTIONS:
			pass

func _open_instructions() -> void:
	instructions_open = true
	instructions_overlay.visible = true
	sound.play_sound_effect_from_library("select")

func _close_instructions() -> void:
	instructions_open = false
	instructions_overlay.visible = false
	sound.play_sound_effect_from_library("cursor")

func _open_options() -> void:
	if _title_inv_instance != null:
		return
	options_open = true
	sound.play_sound_effect_from_library("select")
	_title_inv_instance = INVENTORY_MENU_SCENE.instantiate()
	_title_inv_instance.set_meta(&"title_screen_options_only", true)
	var inv_options: InvOptions = _title_inv_instance.get_node("MenuStateMachine/Options")
	inv_options.title_screen_overlay = true
	inv_options.title_options_closed.connect(_close_options, CONNECT_ONE_SHOT)
	_title_options_layer = CanvasLayer.new()
	_title_options_layer.layer = 100
	add_child(_title_options_layer)
	_title_options_layer.add_child(_title_inv_instance)
	get_tree().paused = true
	var msm: MenuStateMachine = _title_inv_instance.get_node("MenuStateMachine")
	msm.current_state.exit()
	var ostate: InvOptions = msm.states["options"]
	ostate.enter()
	msm.current_state = ostate
	inv_options.triggerSettings()

func _close_options() -> void:
	if _title_inv_instance == null:
		return
	var inv_options: InvOptions = _title_inv_instance.get_node("MenuStateMachine/Options")
	Global.title_pregame_settings_cache = inv_options.settings.duplicate(true)
	Global.title_pregame_joy_swaps.assign(inv_options.joypad_binding_swaps)
	Global.title_pregame_key_swaps.assign(inv_options.keyboard_binding_swaps)
	_title_inv_instance.queue_free()
	_title_inv_instance = null
	if is_instance_valid(_title_options_layer):
		_title_options_layer.queue_free()
	_title_options_layer = null
	get_tree().paused = false
	options_open = false
	sound.play_sound_effect_from_library("cursor")

func highlightFocusedButton(previous_button: int) -> void:
	if tween != null:
		tween.kill()
	buttons.get_child(previous_button).modulate = Color.WHITE
	tween = get_tree().create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(buttons.get_child(cur_button), "modulate", Color.DARK_RED, TWEEN_DURATION).from(Color.RED)
	tween.tween_property(buttons.get_child(cur_button), "modulate", Color.RED, TWEEN_DURATION).from(Color.DARK_RED)
	tween.finished.connect(highlightFocusedButton.bind(cur_button-1))
