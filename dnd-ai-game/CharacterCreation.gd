extends Control

signal character_created(data: Dictionary)

@onready var description_input: LineEdit = $CenterContainer/VBoxContainer/DescriptionInput
@onready var traits_input: LineEdit = $CenterContainer/VBoxContainer/TraitsInput
@onready var world_theme_input: LineEdit = $CenterContainer/VBoxContainer/WorldThemeInput
@onready var generate_button: Button = $CenterContainer/VBoxContainer/GenerateButton
@onready var manual_stats_toggle: CheckBox = $CenterContainer/VBoxContainer/ManualStatsToggle
@onready var attributes_container: GridContainer = $CenterContainer/VBoxContainer/AttributesContainer
@onready var str_spinbox: SpinBox = $CenterContainer/VBoxContainer/AttributesContainer/StrSpinBox
@onready var dex_spinbox: SpinBox = $CenterContainer/VBoxContainer/AttributesContainer/DexSpinBox
@onready var con_spinbox: SpinBox = $CenterContainer/VBoxContainer/AttributesContainer/ConSpinBox
@onready var int_spinbox: SpinBox = $CenterContainer/VBoxContainer/AttributesContainer/IntSpinBox
@onready var wis_spinbox: SpinBox = $CenterContainer/VBoxContainer/AttributesContainer/WisSpinBox
@onready var cha_spinbox: SpinBox = $CenterContainer/VBoxContainer/AttributesContainer/ChaSpinBox

func _ready() -> void:
	print("[CharacterCreation] _ready() called")
	generate_button.pressed.connect(_on_generate_pressed)
	manual_stats_toggle.toggled.connect(_on_manual_stats_toggled)
	print("[CharacterCreation] Signals connected")

func _on_manual_stats_toggled(is_toggled: bool) -> void:
	attributes_container.visible = is_toggled

func _on_generate_pressed() -> void:
	var description = description_input.text.strip_edges()
	var traits = traits_input.text.strip_edges()
	var world_theme = world_theme_input.text.strip_edges()
	
	if description.is_empty():
		print("Character description cannot be empty.")
		return
	
	if world_theme.is_empty():
		world_theme = "A fantasy world with magic and adventure"

	var final_attributes = {}
	if manual_stats_toggle.button_pressed:
		final_attributes = {
			"strength": str_spinbox.value,
			"dexterity": dex_spinbox.value,
			"constitution": con_spinbox.value,
			"intelligence": int_spinbox.value,
			"wisdom": wis_spinbox.value,
			"charisma": cha_spinbox.value
		}
	else:
		final_attributes = {
			"strength": 10, "dexterity": 10, "constitution": 10,
			"intelligence": 10, "wisdom": 10, "charisma": 10
		}


	var character_data = {
		"description": description,
		"traits": traits,
		"world_theme": world_theme,
		"attributes": final_attributes, 
		"abilities": [],
		"inventory": [],
		"manual_stats": manual_stats_toggle.button_pressed
	}
	
	character_created.emit(character_data)
	

	queue_free() 
