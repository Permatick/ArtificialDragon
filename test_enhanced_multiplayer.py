import requests
import json
import time
import threading

BASE_URL = "http://127.0.0.1:5000"

def test_enhanced_multiplayer():
    create_data = {
        "action": "create_session",
        "session_id": "enhanced_test_session",
        "host_player_id": "host_player_001"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/session", json=create_data)
    if response.status_code != 200:
        return False
    
    join_data = {
        "action": "join_session",
        "session_id": "enhanced_test_session",
        "player_id": "guest_player_002"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/session", json=join_data)
    if response.status_code != 200:
        return False
    
    grid_data = {
        "session_id": "enhanced_test_session",
        "player_id": "host_player_001",
        "action": "sync_grid",
        "action_data": {
            "grid_data": {
                "timestamp": time.time(),
                "chunk_coords": {"x": 0, "y": 0},
                "player_positions": {
                    "host_player_001": {"x": 5, "y": 5},
                    "guest_player_002": {"x": 3, "y": 3}
                },
                "interactions": {},
                "enemies": {},
                "tile_data": {},
                "dynamic_objects": []
            }
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=grid_data)
    if response.status_code != 200:
        return False
    
    position_data = {
        "session_id": "enhanced_test_session",
        "player_id": "host_player_001",
        "action": "player_position",
        "action_data": {
            "position": {"x": 6, "y": 6}
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=position_data)
    if response.status_code != 200:
        return False
    
    chunk_data = {
        "session_id": "enhanced_test_session",
        "player_id": "host_player_001",
        "action": "chunk_transition",
        "action_data": {
            "from_chunk": {"x": 0, "y": 0},
            "to_chunk": {"x": 1, "y": 0}
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=chunk_data)
    if response.status_code != 200:
        return False
    
    interaction_data = {
        "session_id": "enhanced_test_session",
        "player_id": "host_player_001",
        "action": "interaction",
        "action_data": {
            "object_id": "chest_001",
            "interaction_type": "open",
            "result": {
                "new_state": "opened",
                "visual_data": {"sprite_variant": "opened"},
                "effects": ["reveal_contents"]
            }
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=interaction_data)
    if response.status_code != 200:
        return False
    
    enemy_spawn_data = {
        "session_id": "enhanced_test_session",
        "player_id": "host_player_001",
        "action": "enemy_spawn",
        "action_data": {
            "enemy_id": "goblin_001",
            "position": {"x": 8, "y": 8},
            "data": {
                "type": "goblin",
                "name": "Goblin Warrior",
                "level": 2,
                "max_hp": 25,
                "current_hp": 25,
                "attack": 8,
                "defense": 3,
                "ai_type": "aggressive"
            }
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=enemy_spawn_data)
    if response.status_code != 200:
        return False
    
    enemy_attack_data = {
        "session_id": "enhanced_test_session",
        "player_id": "host_player_001",
        "action": "enemy_attack",
        "action_data": {
            "enemy_id": "goblin_001",
            "target_id": "guest_player_002",
            "damage": 5
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=enemy_attack_data)
    if response.status_code != 200:
        return False
    
    enemy_death_data = {
        "session_id": "enhanced_test_session",
        "player_id": "host_player_001",
        "action": "enemy_death",
        "action_data": {
            "enemy_id": "goblin_001",
            "killer_id": "host_player_001"
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=enemy_death_data)
    if response.status_code != 200:
        return False
    
    state_data = {
        "session_id": "enhanced_test_session",
        "action": "get_state"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/state", json=state_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    turn_data = {
        "session_id": "enhanced_test_session",
        "player_id": "host_player_001",
        "action": "end_turn"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=turn_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    return True

def test_server_health():
    try:
        response = requests.get(f"{BASE_URL}/health", timeout=5)
        if response.status_code == 200:
            return True
        else:
            return False
    except requests.exceptions.ConnectionError:
        return False
    except requests.exceptions.Timeout:
        return False

if __name__ == "__main__":
    if not test_server_health():
        exit(1)
    if test_enhanced_multiplayer():
        exit(0)
    else:
        exit(1)