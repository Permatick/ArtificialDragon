from dotenv import load_dotenv, find_dotenv

dotenv_path = find_dotenv()
load_dotenv(dotenv_path=dotenv_path, override=True)

from flask import Flask, request, jsonify
from flask_cors import CORS
from flask_limiter import Limiter
from flask_limiter.util import get_remote_address
from handlers.gpt_handler import generate_narration, generate_map_features, generate_world_theme, generate_initial_character, generate_level_up_rewards
import boto3
import base64
from io import BytesIO
from botocore.exceptions import ClientError
import hashlib
import os
import openai
import time
import queue
from concurrent.futures import ThreadPoolExecutor
import random
import json
import re

client = openai.OpenAI()

app = Flask(__name__)
CORS(app)

limiter = Limiter(
    key_func=get_remote_address,
    default_limits=["10000 per day", "2000 per hour", "100 per minute"]
)
limiter.init_app(app)

def validate_json_input(data, required_fields=None, max_length=1000):
    if not data or not isinstance(data, dict):
        return False, "Invalid JSON data"
    
    if required_fields:
        for field in required_fields:
            if field not in data:
                return False, f"Missing required field: {field}"
    
    for key, value in data.items():
        if isinstance(value, str) and len(value) > max_length:
            return False, f"Field {key} exceeds maximum length of {max_length}"
    
    return True, "Valid"

def sanitize_string(text):
    if not isinstance(text, str):
        return str(text)
    
    text = re.sub(r'[<>"\']', '', text)
    text = text[:500]
    return text.strip()

executor = ThreadPoolExecutor(max_workers=12)
MAX_RETRIES = 7

global_asset_cache = {}
pending_asset_requests = {}

game_sessions = {}

CACHE_DIR = "asset_cache"
CACHE_INDEX_FILE = os.path.join(CACHE_DIR, "cache_index.json")
CACHE_MAX_SIZE = 1000
CACHE_MAX_AGE_DAYS = 30

MAX_CONCURRENT_IMAGES = 5
IMAGE_GENERATION_TIMEOUT = 30

def ensure_cache_directory():
    if not os.path.exists(CACHE_DIR):
        os.makedirs(CACHE_DIR)
        pass

def load_cache_from_s3():
    global global_asset_cache
    if not S3_BUCKET:
        return False
    
    try:
        response = s3.get_object(Bucket=S3_BUCKET, Key="cache_index.json")
        cache_data = json.loads(response['Body'].read().decode('utf-8'))
        global_asset_cache.update(cache_data)
        return True
    except Exception as e:
        return False

def save_cache_to_s3():
    if not S3_BUCKET:
        return False
    
    try:
        cache_json = json.dumps(global_asset_cache)
        s3.put_object(
            Bucket=S3_BUCKET,
            Key="cache_index.json",
            Body=cache_json,
            ContentType="application/json"
        )
        return True
    except Exception as e:
        return False

def load_cache_from_disk():
    global global_asset_cache
    ensure_cache_directory()
    
    if not load_cache_from_s3():
        if os.path.exists(CACHE_INDEX_FILE):
            try:
                with open(CACHE_INDEX_FILE, 'r') as f:
                    cache_data = json.load(f)
                    global_asset_cache = cache_data.get("assets", {})
            except Exception as e:
                global_asset_cache = {}
    else:
        global_asset_cache = {}

def save_cache_to_disk():
    global global_asset_cache
    ensure_cache_directory()
    
    try:
        cache_data = {
            "assets": global_asset_cache,
            "last_updated": time.time(),
            "cache_size": len(global_asset_cache)
        }
        with open(CACHE_INDEX_FILE, 'w') as f:
            json.dump(cache_data, f, indent=2)
        save_cache_to_s3()
    except Exception as e:
        pass

def cleanup_old_cache():
    global global_asset_cache
    current_time = time.time()
    max_age_seconds = CACHE_MAX_AGE_DAYS * 24 * 60 * 60
    
    old_tags = []
    for tag, asset_data in global_asset_cache.items():
        if current_time - asset_data.get("created_at", 0) > max_age_seconds:
            old_tags.append(tag)
    
    for tag in old_tags:
        del global_asset_cache[tag]
        image_file = os.path.join(CACHE_DIR, f"{tag}.png")
        if os.path.exists(image_file):
            os.remove(image_file)
    
    if len(global_asset_cache) > CACHE_MAX_SIZE:
        sorted_assets = sorted(global_asset_cache.items(), 
                             key=lambda x: x[1].get("created_at", 0), 
                             reverse=True)
        
        global_asset_cache = dict(sorted_assets[:CACHE_MAX_SIZE])
        
        for tag, _ in sorted_assets[CACHE_MAX_SIZE:]:
            image_file = os.path.join(CACHE_DIR, f"{tag}.png")
            if os.path.exists(image_file):
                os.remove(image_file)

def generate_image_with_retries(result_queue, styled_prompt, tag):
    retries = 0
    backoff_time = 1.0

    while retries < MAX_RETRIES:
        try:
            response = client.images.generate(
                model="dall-e-2",
                prompt=styled_prompt,
                n=1,
                size="512x512",
                response_format="b64_json"
            )
            image_b64 = response.data[0].b64_json
            result = {
                "image_b64": image_b64,
                "status": "created",
                "prompt": styled_prompt,
                "tag": tag
            }
            result_queue.put(result)
            return

        except openai.RateLimitError as e:
            retries += 1
            time.sleep(backoff_time)
            backoff_time *= 2
        
        except Exception as e:
            retries += 1
            time.sleep(backoff_time)
            backoff_time *= 2
    
    error_result = {"error": "DALL-E image generation failed after multiple retries", "details": "Max retries exceeded", "tag": tag}
    result_queue.put(error_result)

s3 = boto3.client(
    "s3",
    aws_access_key_id=os.getenv("AWS_ACCESS_KEY_ID"),
    aws_secret_access_key=os.getenv("AWS_SECRET_ACCESS_KEY"),
    region_name=os.getenv("AWS_REGION"),
)
S3_BUCKET = os.getenv("S3_BUCKET_NAME")

TILE_STYLE_PREFIX = "seamless repeating 2D top-down game texture, pixel-art style, consistent color palette, no visible seams, "
OBJECT_STYLE_PREFIX = "single centered 2D top-down game sprite, alpha transparent background (no white), no border, cropped to subject, no duplicates, no text, bold outline, vibrant cohesive colors, "

def _assign_feature_coordinates(features: list, width: int, height: int) -> list:

    walkway_y = height // 2
    walkway_x = width // 2

    reserved = set()
    for x in range(width):
        reserved.add((x, walkway_y))
    for y in range(height):
        reserved.add((walkway_x, y))

    occupied = set(reserved)

    def _random_open_cell():
        attempts = 0
        while attempts < 50:
            cx = random.randint(0, width - 1)
            cy = random.randint(0, height - 1)
            if (cx, cy) not in occupied:
                return cx, cy
            attempts += 1
        for cy in range(height):
            for cx in range(width):
                if (cx, cy) not in occupied:
                    return cx, cy
        return 0, 0

    processed = []
    for feat in features:
        coords = feat.get("coords", []) or []
        valid_coords = []
        for pair in coords:
            if not isinstance(pair, list) or len(pair) != 2:
                continue
            x, y = pair
            x = max(0, min(width - 1, int(x)))
            y = max(0, min(height - 1, int(y)))
            if (x, y) in occupied:
                continue
            valid_coords.append([x, y])
            occupied.add((x, y))
        if not valid_coords:
            x, y = _random_open_cell()
            occupied.add((x, y))
            valid_coords.append([x, y])
        feat["coords"] = valid_coords
        processed.append(feat)
    return processed

@app.route('/health', methods=['GET'])
def health_check():
    return jsonify({"status": "ok"}), 200

@app.route('/cache-status', methods=['GET'])
def cache_status():
    current_time = time.time()
    asset_ages = {}
    
    for tag, asset_data in global_asset_cache.items():
        age_days = (current_time - asset_data.get("created_at", 0)) / (24 * 60 * 60)
        asset_ages[tag] = round(age_days, 2)
    
    return jsonify({
        "cache_size": len(global_asset_cache),
        "cached_assets": list(global_asset_cache.keys()),
        "asset_ages_days": asset_ages,
        "pending_requests": len(pending_asset_requests),
        "cache_directory": CACHE_DIR,
        "max_cache_size": CACHE_MAX_SIZE,
        "max_age_days": CACHE_MAX_AGE_DAYS
    }), 200

@app.route('/clear-cache', methods=['POST'])
def clear_cache():
    global global_asset_cache, pending_asset_requests
    global_asset_cache.clear()
    pending_asset_requests.clear()
    return jsonify({"message": "Cache cleared successfully"}), 200

@app.route('/generate', methods=['POST'])
@limiter.limit("10 per minute")
def generate():
    data = request.get_json()
    
    is_valid, error_msg = validate_json_input(data, ["player_action", "scene"], max_length=2000)
    if not is_valid:
        return jsonify({"error": error_msg}), 400

    action = sanitize_string(data.get("player_action", "")).lower()
    simple_moves = {
        "move right": "right",
        "move left": "left",
        "move up": "up",
        "move down": "down"
    }

    if action in simple_moves:
        direction = simple_moves[action]
        return jsonify({
            "narration": f"You move {direction}.",
            "tags": [f"move:{direction}"]
        })

    try:
        scene = sanitize_string(data.get("scene", ""))
        player_action = sanitize_string(data.get("player_action", ""))
        history = data.get("history", [])
        player_data = data.get("player_data", {})
        
        if not isinstance(history, list):
            history = []
        
        if not isinstance(player_data, dict):
            player_data = {}
        
        response = generate_narration(scene, player_action, history, player_data)
        return jsonify(response)
    except Exception as e:
        return jsonify({"error": "Internal server error"}), 500

@app.route('/generate-image', methods=['POST'])
@limiter.limit("120 per minute")
def generate_image():
    data = request.get_json()
    
    is_valid, error_msg = validate_json_input(data, ["prompt"], max_length=500)
    if not is_valid:
        return jsonify({"error": error_msg}), 400
    
    prompt = sanitize_string(data.get("prompt", ""))
    style_type = sanitize_string(data.get("style_type", "object"))
    tag = sanitize_string(data.get("tag", "unknown_tag"))

    if not prompt:
        return jsonify({"error": "Missing prompt"}), 400

    if tag in global_asset_cache:
        cached_asset = global_asset_cache[tag]
        return jsonify({
            "image_b64": cached_asset["image_b64"],
            "status": "cached",
            "prompt": cached_asset["prompt"],
            "tag": tag,
            "cached_at": cached_asset["created_at"]
        })

    if tag in pending_asset_requests:
        pass

    active_style_prefix = OBJECT_STYLE_PREFIX if style_type == "object" else TILE_STYLE_PREFIX
    
    styled_prompt = active_style_prefix + prompt

    try:
        result_queue = queue.Queue()

        executor.submit(generate_image_with_retries, result_queue, styled_prompt, tag)

        result = result_queue.get(timeout=IMAGE_GENERATION_TIMEOUT)

        if "error" in result:
             return jsonify(result), 500
        else:
            if "image_b64" in result:
                global_asset_cache[tag] = {
                    "image_b64": result["image_b64"],
                    "prompt": styled_prompt,
                    "style_type": style_type,
                    "created_at": time.time()
                }
                
                save_cache_to_disk()
                
                if len(global_asset_cache) % 10 == 0:
                    cleanup_old_cache()
            
            return jsonify(result)

    except queue.Empty:
        return jsonify({"error": "Image generation timed out", "tag": tag}), 504
    except Exception as e:
        return jsonify({"error": "DALL-E image generation failed", "details": str(e)}), 500

@app.route('/generate-map-definition', methods=['GET', 'POST'])
def generate_map_definition():
    prompt = "A default fantasy world with grassy fields and stone caves."
    if request.method == 'POST':
        data = request.get_json()
        prompt = data.get("prompt", prompt)

    theme_data = generate_world_theme(prompt)

    ground_tag = "ground_" + theme_data["theme_name"].lower().replace(" ", "_")
    wall_tag = "wall_" + theme_data["theme_name"].lower().replace(" ", "_")

    theme_tileset_data = {
        ground_tag: f"DALLE_PROMPT:{theme_data['ground_tile_prompt']}",
        wall_tag: f"DALLE_PROMPT:{theme_data['wall_tile_prompt']}"
    }
    
    features = generate_map_features(prompt, OBJECT_STYLE_PREFIX)

    for feature in features:
        if not feature.get("dalle_prompt_override"):
            tile_tag = feature.get("tile_tag")
            if tile_tag and tile_tag not in theme_tileset_data:
                tile_prompt = f"DALLE_PROMPT:{tile_tag.replace('_', ' ')}."
                theme_tileset_data[tile_tag] = tile_prompt

    optimized_features = _assign_feature_coordinates(features, 20, 15)

    map_definition = {
        "width": 20,
        "height": 15,
        "theme_name": theme_data["theme_name"], 
        "theme_default_tile": ground_tag,
        "theme_tileset": theme_tileset_data,
        "features": optimized_features,
        "initial_narration": theme_data["theme_description"]
    }
    
    return jsonify(map_definition)

@app.route('/generate-character-state', methods=['POST'])
def generate_character_state():
    data = request.get_json()
    description = data.get("description")
    traits = data.get("traits")
    if not description:
        return jsonify({"error": "Missing character description"}), 400
    
    try:
        response = generate_initial_character(description, traits)
        return jsonify(response)
    except Exception as e:
        return jsonify({"error": str(e)}), 500

@app.route('/generate-level-up', methods=['POST'])
def generate_level_up():
    data = request.get_json()
    player_data = data.get("player_data")
    if not player_data:
        return jsonify({"error": "Missing player_data"}), 400
        
    try:
        response = generate_level_up_rewards(player_data)
        return jsonify(response)
    except Exception as e:
        return jsonify({"error": str(e)}), 500

@app.route('/multiplayer/session', methods=['POST'])
def multiplayer_session():
    data = request.get_json()
    action = data.get("action")
    session_id = data.get("session_id")
    player_id = data.get("player_id")
    
    if not action or not session_id:
        return jsonify({"error": "Missing required fields"}), 400
    
    if action == "create_session":
        host_player_id = data.get("host_player_id")
        if not host_player_id:
            return jsonify({"error": "Missing host_player_id"}), 400
        
        game_sessions[session_id] = {
            "host": host_player_id,
            "players": {host_player_id: {"ready": False, "data": {}}},
            "current_turn": "",
            "turn_order": [host_player_id],
            "game_state": {"phase": "waiting", "map_data": None},
            "created_at": time.time()
        }
        return jsonify({"status": "created", "session_id": session_id})
    
    elif action == "join_session":
        if not player_id:
            return jsonify({"error": "Missing player_id"}), 400
        
        if session_id not in game_sessions:
            return jsonify({"error": "Session not found"}), 404
        
        session = game_sessions[session_id]
        if player_id in session["players"]:
            return jsonify({"error": "Player already in session"}), 400
        
        session["players"][player_id] = {"ready": False, "data": {}}
        session["turn_order"].append(player_id)
        
        return jsonify({
            "status": "joined", 
            "session_id": session_id,
            "players": session["players"],
            "turn_order": session["turn_order"]
        })
    
    elif action == "leave_session":
        if not player_id:
            return jsonify({"error": "Missing player_id"}), 400
        
        if session_id not in game_sessions:
            return jsonify({"error": "Session not found"}), 404
        
        session = game_sessions[session_id]
        if player_id not in session["players"]:
            return jsonify({"error": "Player not in session"}), 400
        
        del session["players"][player_id]
        if player_id in session["turn_order"]:
            session["turn_order"].remove(player_id)
        
        if session["host"] == player_id:
            if session["turn_order"]:
                session["host"] = session["turn_order"][0]
            else:
                del game_sessions[session_id]
                return jsonify({"status": "session_closed"})
        
        return jsonify({"status": "left", "session_id": session_id})
    
    else:
        return jsonify({"error": "Invalid action"}), 400

@app.route('/multiplayer/player', methods=['POST'])
def multiplayer_player():
    data = request.get_json()
    session_id = data.get("session_id")
    player_id = data.get("player_id")
    player_data = data.get("player_data")
    action = data.get("action")
    
    if not all([session_id, player_id, action]):
        return jsonify({"error": "Missing required fields"}), 400
    
    if session_id not in game_sessions:
        return jsonify({"error": "Session not found"}), 404
    
    session = game_sessions[session_id]
    if player_id not in session["players"]:
        return jsonify({"error": "Player not in session"}), 400
    
    if action == "update_player":
        if not player_data:
            return jsonify({"error": "Missing player_data"}), 400
        
        session["players"][player_id]["data"] = player_data
        return jsonify({"status": "updated"})
    
    else:
        return jsonify({"error": "Invalid action"}), 400

@app.route('/multiplayer/turn', methods=['POST'])
def multiplayer_turn():
    data = request.get_json()
    session_id = data.get("session_id")
    player_id = data.get("player_id")
    action = data.get("action")
    action_data = data.get("action_data", {})
    
    if not all([session_id, player_id, action]):
        return jsonify({"error": "Missing required fields"}), 400
    
    if session_id not in game_sessions:
        return jsonify({"error": "Session not found"}), 404
    
    session = game_sessions[session_id]
    if player_id not in session["players"]:
        return jsonify({"error": "Player not in session"}), 400
    
    if session["current_turn"] and session["current_turn"] != player_id:
        return jsonify({"error": "Not your turn"}), 400
    
    if action == "end_turn":
        if session["turn_order"]:
            current_index = session["turn_order"].index(player_id) if player_id in session["turn_order"] else 0
            next_index = (current_index + 1) % len(session["turn_order"])
            session["current_turn"] = session["turn_order"][next_index]
        
        return jsonify({
            "status": "turn_ended",
            "current_turn": session["current_turn"],
            "turn_order": session["turn_order"]
        })
    
    elif action == "game_action":
        return jsonify({
            "status": "action_processed",
            "action": action,
            "action_data": action_data
        })
    
    elif action == "sync_grid":
        if "grid_data" in action_data:
            session["game_state"]["grid_data"] = action_data["grid_data"]
            session["game_state"]["last_sync"] = time.time()
        
        return jsonify({
            "status": "grid_synced",
            "grid_updates": []
        })
    
    elif action == "player_position":
        if "position" in action_data:
            if "player_positions" not in session["game_state"]:
                session["game_state"]["player_positions"] = {}
            session["game_state"]["player_positions"][player_id] = action_data["position"]
        
        return jsonify({
            "status": "position_updated",
            "player_id": player_id,
            "position": action_data.get("position", {})
        })
    
    elif action == "chunk_transition":
        if "to_chunk" in action_data:
            if "player_chunks" not in session["game_state"]:
                session["game_state"]["player_chunks"] = {}
            session["game_state"]["player_chunks"][player_id] = action_data["to_chunk"]
        
        return jsonify({
            "status": "chunk_transitioned",
            "player_id": player_id,
            "chunk": action_data.get("to_chunk", {})
        })
    
    elif action == "interaction":
        if "interaction_states" not in session["game_state"]:
            session["game_state"]["interaction_states"] = {}
        
        object_id = action_data.get("object_id")
        if object_id:
            session["game_state"]["interaction_states"][object_id] = action_data.get("result", {})
        
        return jsonify({
            "status": "interaction_processed",
            "object_id": object_id,
            "result": action_data.get("result", {})
        })
    
    elif action == "enemy_spawn":
        if "enemy_states" not in session["game_state"]:
            session["game_state"]["enemy_states"] = {}
        
        enemy_id = action_data.get("enemy_id")
        if enemy_id:
            session["game_state"]["enemy_states"][enemy_id] = action_data.get("data", {})
        
        return jsonify({
            "status": "enemy_spawned",
            "enemy_id": enemy_id,
            "data": action_data.get("data", {})
        })
    
    elif action == "enemy_attack":
        return jsonify({
            "status": "enemy_attack_processed",
            "enemy_id": action_data.get("enemy_id"),
            "target_id": action_data.get("target_id"),
            "damage": action_data.get("damage", 0)
        })
    
    elif action == "enemy_death":
        enemy_id = action_data.get("enemy_id")
        if enemy_id and "enemy_states" in session["game_state"]:
            session["game_state"]["enemy_states"].pop(enemy_id, None)
        
        return jsonify({
            "status": "enemy_died",
            "enemy_id": enemy_id,
            "killer_id": action_data.get("killer_id")
        })
    
    else:
        return jsonify({"error": "Invalid action"}), 400

@app.route('/multiplayer/state', methods=['POST'])
def multiplayer_state():
    data = request.get_json()
    session_id = data.get("session_id")
    action = data.get("action")
    
    if not session_id or not action:
        return jsonify({"error": "Missing required fields"}), 400
    
    if session_id not in game_sessions:
        return jsonify({"error": "Session not found"}), 404
    
    session = game_sessions[session_id]
    
    if action == "get_state":
        return jsonify({
            "session_id": session_id,
            "players": session["players"],
            "current_turn": session["current_turn"],
            "turn_order": session["turn_order"],
            "game_state": session["game_state"]
        })
    
    else:
        return jsonify({"error": "Invalid action"}), 400

if __name__ == '__main__':
    load_cache_from_disk()
    cleanup_old_cache()
    
    app.run(port=5000)
