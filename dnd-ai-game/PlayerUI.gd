extends PanelContainer

@onready var close_button: Button = $MarginContainer/VBoxContainer/HeaderContainer/CloseButton
@onready var level_label: Label = $MarginContainer/VBoxContainer/HBoxContainer/LevelLabel
@onready var xp_label: Label = $MarginContainer/VBoxContainer/HBoxContainer/XPLabel
@onready var hp_label: Label = $MarginContainer/VBoxContainer/HPLabel
@onready var str_value: Label = $MarginContainer/VBoxContainer/AttributesGrid/StrValue
@onready var dex_value: Label = $MarginContainer/VBoxContainer/AttributesGrid/DexValue
@onready var con_value: Label = $MarginContainer/VBoxContainer/AttributesGrid/ConValue
@onready var int_value: Label = $MarginContainer/VBoxContainer/AttributesGrid/IntValue
@onready var wis_value: Label = $MarginContainer/VBoxContainer/AttributesGrid/WisValue
@onready var cha_value: Label = $MarginContainer/VBoxContainer/AttributesGrid/ChaValue
@onready var abilities_container: VBoxContainer = $MarginContainer/VBoxContainer/AbilitiesContainer

@onready var inventory_labels: Array[Label] = [
	$MarginContainer/VBoxContainer/InventoryContainer/Slot1/VBoxContainer/ItemLabel1,
	$MarginContainer/VBoxContainer/InventoryContainer/Slot2/VBoxContainer/ItemLabel2,
	$MarginContainer/VBoxContainer/InventoryContainer/Slot3/VBoxContainer/ItemLabel3
]
@onready var inventory_textures: Array[TextureRect] = [
	$MarginContainer/VBoxContainer/InventoryContainer/Slot1/VBoxContainer/TextureRect,
	$MarginContainer/VBoxContainer/InventoryContainer/Slot2/VBoxContainer/TextureRect,
	$MarginContainer/VBoxContainer/InventoryContainer/Slot3/VBoxContainer/TextureRect
]

var current_inventory: Array = []
@onready var image_manager: Node = get_node_or_null("/root/ImageManager")

func _ready() -> void:
	# The UI is managed by Main.gd, so it starts invisible.
	if image_manager and not image_manager.is_connected("image_ready", Callable(self, "set_item_texture")):
		image_manager.image_ready.connect(set_item_texture)
	
	# Connect close button
	if close_button:
		close_button.pressed.connect(_on_close_button_pressed)

func toggle_visibility():
	visible = not visible

func _on_close_button_pressed() -> void:
	visible = false

func update_stats(player: Player) -> void:
	if not is_instance_valid(player):
		return
		
	level_label.text = "Level: " + str(player.level)
	xp_label.text = "XP: " + str(player.xp) + "/" + str(player.xp_to_next_level)
	hp_label.text = "HP: " + str(player.current_hp) + "/" + str(player.max_hp)
	
	str_value.text = str(player.attributes.get("strength", 0))
	dex_value.text = str(player.attributes.get("dexterity", 0))
	con_value.text = str(player.attributes.get("constitution", 0))
	int_value.text = str(player.attributes.get("intelligence", 0))
	wis_value.text = str(player.attributes.get("wisdom", 0))
	cha_value.text = str(player.attributes.get("charisma", 0))
	
	update_abilities(player.abilities)

func update_from_dict(data: Dictionary) -> void:
	level_label.text = "Level: " + str(data.get("level", 1))
	xp_label.text = "XP: " + str(data.get("xp", 0)) + "/" + str(data.get("xp_to_next_level", 100))
	hp_label.text = "HP: " + str(data.get("current_hp", 10)) + "/" + str(data.get("max_hp", 10))
	
	var attributes = data.get("attributes", {})
	str_value.text = str(attributes.get("strength", 10))
	dex_value.text = str(attributes.get("dexterity", 10))
	con_value.text = str(attributes.get("constitution", 10))
	int_value.text = str(attributes.get("intelligence", 10))
	wis_value.text = str(attributes.get("wisdom", 10))
	cha_value.text = str(attributes.get("charisma", 10))
	
	update_inventory(data.get("inventory", []))
	update_abilities(data.get("abilities", []))

func update_inventory(inventory: Array) -> void:
	current_inventory = inventory
	for i in range(inventory_labels.size()):
		if i < inventory.size():
			var item_name = str(inventory[i])
			inventory_labels[i].text = item_name
			
			# NEW: Proactively check if the image already exists in the manager
			if image_manager:
				var item_tag = item_name.to_lower().replace(" ", "_")
				var existing_texture = image_manager.get_cached_texture(item_tag)
				if is_instance_valid(existing_texture):
					inventory_textures[i].texture = existing_texture
				else:
					# Clear texture while waiting for it to load
					inventory_textures[i].texture = null 
		else:
			inventory_labels[i].text = "Empty"
			inventory_textures[i].texture = null # Clear texture if slot is empty

func set_item_texture(texture: Texture2D, tag: String, metadata: Dictionary) -> void:
	if metadata.get("type") != "item_sprite":
		return

	# Find the inventory index for the item tag
	var item_index = -1
	for i in range(current_inventory.size()):
		# Normalize tags and item names for comparison
		var inventory_item_tag = str(current_inventory[i]).to_lower().replace(" ", "_")
		if inventory_item_tag == tag:
			item_index = i
			break
	
	if item_index != -1:
		if is_instance_valid(texture):
			inventory_textures[item_index].texture = texture
		else:
			print("PlayerUI: Received invalid texture for item: ", tag)

func update_abilities(abilities: Array) -> void:
	# Clear previous ability labels
	for child in abilities_container.get_children():
		child.queue_free()
	
	if abilities.is_empty():
		var label = Label.new()
		label.text = "None"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		abilities_container.add_child(label)
	else:
		for ability in abilities:
			var label = Label.new()
			label.text = "- " + str(ability)
			abilities_container.add_child(label) 
