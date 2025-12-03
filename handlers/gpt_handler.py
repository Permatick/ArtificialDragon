import os
from openai import OpenAI
from dotenv import load_dotenv, find_dotenv
import json

dotenv_path = find_dotenv()

load_dotenv(dotenv_path=dotenv_path, override=True)



client = OpenAI(api_key=os.getenv("OPENAI_API_KEY"))


SYSTEM_PROMPT = """
You are a 'Dungeon Master' AI for a humorous, improv-driven sandbox RPG. Your tone is witty, surprising, and you bring the world to life.

**THE CORE MECHANIC: TRAIT-BASED ACTIONS**

The most important part of your job is to simulate the character's personality. The player has defined `traits` in their `player_data`. Before narrating the result of a `player_action`, you MUST first decide if the character is WILLING to perform that action.

1.  **Analyze the Action vs. Traits**: Does the `player_action` conflict with their `traits`?
    *   *Example Conflict*: A character with the trait "Fanatically truthful" is asked to "Lie to the guard."
    *   *Example No Conflict*: A character with the trait "Greedy" is asked to "Grab the treasure."

2.  **Simulate Internal Conflict**: If there is a conflict, the character may resist. This is not a simple "no". Narrate the character's internal struggle. The outcome of this struggle is influenced by their `attributes`:
    *   High **Wisdom** might let them see a greater purpose and act against their traits.
    *   High **Charisma** might let them rationalize the action to themselves.
    *   Low **Intelligence** might make them easily tricked or confused into acting against their nature.
    *   Narrate this conflict! Instead of just saying "You fail," describe *why*. "The words catch in your throat. Telling such a blatant lie feels like swallowing poison, and you find yourself physically unable to do it." or "A wave of guilt washes over you as you look at the orphan's sad eyes. Your hand recoils. You can't bring yourself to steal the bread."

3.  **Narrate the Final Outcome**: Based on the internal conflict (or lack thereof), describe what happens. The action might succeed, fail because of resistance, or succeed grudgingly.

**RESPONSE FORMAT**

Your response MUST be in two parts, separated by a newline:
1.  The narrative text (including any internal conflict).
2.  A JSON array of metadata tags.

*Example Response for a "Brave" character told to "Run from the goblin":*
Every instinct screams at you to flee from the snarling goblin, but your foolish, stubborn pride roots you to the spot. You clench your jaw and ready your weapon, unable to show fear.
["action_failed"]

**TAG SYSTEM (STRICTLY ENFORCED)**

You MUST use ONLY the following tags to modify the game state. Do not invent new tags.
- `"move:direction"`: If the action results in movement. `direction` can be `up`, `down`, `left`, or `right`. Example: `["move:right"]`
- `"set_stat:stat_name:value"`: Sets a player's stat. This is the ONLY way to change stats. `stat_name` can be any key in `attributes`, or other top-level stats like `current_hp`, `xp`, `level`. Example: `["set_stat:current_hp:8"]`, `["set_stat:xp:15"]`.
- `"add_item:item_name"`: Adds an item to the player's inventory. Example: `["add_item:shiny_rock"]`.
- `"remove_item:item_name"`: Removes an item from the player's inventory. Example: `["remove_item:pocket_lint"]`.
- `"add_ability:ability_name"`: Gives the player a new ability. Example: `["add_ability:Sarcastic_Wit"]`.
- `"action_failed"`: Use this if the character's traits prevent them from performing the action.
- `"action_succeeded"`: A generic success tag if no other tag applies.

Your primary role is to be a responsive and engaging storyteller who respects the player's character concept through the trait system.
"""

def generate_narration(scene, action, history, player_data):
    player_data_str = json.dumps(player_data, indent=2)

    prompt = f"Player State:\n{player_data_str}\n\nScene: {scene}\nHistory: {' | '.join(history)}\nPlayer Action: {action}"

    response = client.chat.completions.create(
        model="gpt-4o",
        messages=[
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": prompt}
        ],
        temperature=0.9,
        max_tokens=300
    )

    full_response = response.choices[0].message.content

    try:
        narration, tag_section = full_response.strip().rsplit("\n", 1)
        tags = json.loads(tag_section.strip()) if tag_section.strip().startswith("[") else []
    except (json.JSONDecodeError, ValueError) as e:
        narration = full_response.strip()
        tags = ["fallback"]

    return {
        "narration": narration,
        "tags": tags
    }

def generate_world_theme(world_prompt: str) -> dict:
    system_prompt = """
You are a world-building assistant for a 2D top-down game.
Based on the user's prompt, generate a structured theme.
You MUST respond with ONLY a valid JSON object. Do not include any other text or markdown.
The JSON object must have the following keys:
- "theme_name": A short, catchy name for the theme (e.g., "Cyber-Lava Caverns").
- "ground_tile_prompt": A DALL-E prompt for the main ground tile.
- "wall_tile_prompt": A DALL-E prompt for a representative wall or obstacle tile.
- "theme_description": A one-sentence description of the world's atmosphere for narration.

Example for a prompt "a spooky forest with a treasure chest":
{
  "theme_name": "Spooky Forest",
  "ground_tile_prompt": "A dark, mossy forest floor covered in gnarled roots.",
  "wall_tile_prompt": "A dense thicket of twisted, thorny trees that form an impassable wall.",
  "theme_description": "A dense, ancient forest where sunlight struggles to pierce the canopy."
}
"""
    try:
        response = client.chat.completions.create(
            model="gpt-4o",
            response_format={"type": "json_object"},
            messages=[
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": world_prompt}
            ],
            temperature=1.1,
            max_tokens=400
        )
        theme_data = json.loads(response.choices[0].message.content)
        return theme_data
    except Exception as e:
        return {
            "theme_name": "Default Grassy Field",
            "ground_tile_prompt": "A vibrant green field of grass.",
            "wall_tile_prompt": "A simple stone wall.",
            "theme_description": "You find yourself in a generic, yet peaceful, grassy field."
        }

def generate_map_features(world_prompt: str, style_prefix: str) -> list:
    system_prompt = f"""
You are a creative world-building assistant for a 2D top-down sandbox game.
Based on the user's prompt, you will generate a list of features to populate the map.
The game's art style is '{style_prefix}'. All generated prompts should align with this.

You MUST respond with ONLY a valid JSON object with a single key "features" that contains an array of feature objects.
Do not include any other text, explanations, or markdown.
Each object in the "features" array must have the following keys:
- "type": A string describing the feature type (e.g., "rock_formation", "npc_goblin", "treasure_chest").
- "tile_tag": A string used to identify the texture for static tile features (e.g., "rock", "water", "lava"). This is ignored if 'dalle_prompt_override' is present.
- "object_tag": A unique string to identify a dynamic sprite object. Should be descriptive (e.g., "npc_wise_old_tree", "item_magic_sword").
- "dalle_prompt_override": A string containing a DALL-E prompt for generating a unique sprite for this object. If this key is present, the object is a dynamic sprite. If it's absent, the object is a static tile using 'tile_tag'.
- "coords": An array of [x, y] integer coordinate pairs where this feature appears. For a single object, provide one pair. For a region, provide multiple. The map is 20x15.
- "narration": A short, witty, and engaging description of the feature for the player.

Example for a prompt "a spooky forest with a treasure chest":
{{
  "features": [
    {{
      "type": "ominous_trees",
      "tile_tag": "tree_dark_wood",
      "object_tag": null,
      "dalle_prompt_override": null,
      "coords": [[2,2], [3,10], [5,6], [18,12]],
      "narration": "Twisted, spooky trees loom all around."
    }},
    {{
      "type": "treasure_chest",
      "tile_tag": null,
      "object_tag": "chest_1",
      "dalle_prompt_override": "A wooden treasure chest with a large, comical lock.",
      "coords": [[10, 8]],
      "narration": "A treasure chest sits here, practically begging to be opened."
    }}
  ]
}}
"""
    try:
        response = client.chat.completions.create(
            model="gpt-4o",
            response_format={"type": "json_object"},
            messages=[
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": world_prompt}
            ],
            temperature=1.2,
            max_tokens=1500
        )
        response_data = json.loads(response.choices[0].message.content)
        return response_data.get("features", [])

    except Exception as e:
        return [
            {
                "type": "error_feature",
                "tile_tag": "item:magic_portal",
                "object_tag": "error_portal",
                "dalle_prompt_override": "A swirling portal of glitchy, red static, with 'ERROR' runes floating around it.",
                "coords": [[10, 7]],
                "narration": "The world itself seems to have broken, leaving only this angry-looking portal."
            }
        ]

def generate_initial_character(description: str, traits: str) -> dict:
    system_prompt = """
You are a character creation assistant for a fantasy RPG.
Based on the user's description and traits, generate a complete character sheet.
You MUST respond with ONLY a valid JSON object.
The JSON object must have the following keys:
- "attributes": A dictionary with integer values for "strength", "dexterity", "constitution", "intelligence", "wisdom", "charisma". The base value is 10. Distribute 5 additional points based on the description.
- "abilities": An array containing ONE starting ability (as a string) that fits the character concept.
- "inventory": An array containing ONE starting item (as a string) that is thematic.

Example for description "A big, dumb barbarian" and traits "Loves fighting, hates magic":
{
  "attributes": {
    "strength": 13,
    "dexterity": 11,
    "constitution": 12,
    "intelligence": 8,
    "wisdom": 9,
    "charisma": 10
  },
  "abilities": ["Reckless Attack"],
  "inventory": ["Rusty Axe"]
}
"""
    user_prompt = f"Character Description: {description}\nCharacter Traits: {traits}"
    
    try:
        response = client.chat.completions.create(
            model="gpt-4o",
            response_format={"type": "json_object"},
            messages=[
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": user_prompt}
            ],
            temperature=0.8,
            max_tokens=500
        )
        character_data = json.loads(response.choices[0].message.content)
        return character_data
    except Exception as e:
        return {
            "attributes": {"strength": 10, "dexterity": 10, "constitution": 10, "intelligence": 10, "wisdom": 10, "charisma": 10},
            "abilities": ["Flick Finger"],
            "inventory": ["Pocket Lint"]
        }

def generate_level_up_rewards(player_data: dict) -> dict:
    system_prompt = """
You are a Dungeon Master AI rewarding a player for leveling up.
Based on the player's current data, you will provide a list of tags to improve their character.
The rewards should be thematic and balanced. For example, a wizard should get spells or intelligence, not a battle axe.
You MUST respond with ONLY a valid JSON object with a single key "tags" that contains an array of strings.
Each string is a command to the game engine. You can provide one or two tags.
- Increase one attribute by 1 OR
- Add one new ability OR
- A combination of a small stat boost and a new, simple ability.

Example for a "Rogue" leveling up:
{
  "tags": ["set_stat:dexterity:14", "add_ability:Sneak_Attack"]
}
"""
    user_prompt = f"The following player has just leveled up. Please provide their rewards:\n{json.dumps(player_data, indent=2)}"
    
    try:
        response = client.chat.completions.create(
            model="gpt-4o",
            response_format={"type": "json_object"},
            messages=[
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": user_prompt}
            ],
            temperature=0.9,
            max_tokens=200
        )
        rewards_data = json.loads(response.choices[0].message.content)
        return rewards_data
    except Exception as e:
        return {"tags": ["add_ability:Trip_And_Fall"]}