import requests
import json
import time
import threading

BASE_URL = "http://127.0.0.1:5000"

def test_multiplayer_session():
    create_data = {
        "action": "create_session",
        "session_id": "test_session_123",
        "host_player_id": "player_host_001"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/session", json=create_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    join_data = {
        "action": "join_session",
        "session_id": "test_session_123",
        "player_id": "player_guest_002"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/session", json=join_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    update_data = {
        "session_id": "test_session_123",
        "player_id": "player_host_001",
        "action": "update_player",
        "player_data": {
            "name": "Test Player",
            "level": 1,
            "hp": 100
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/player", json=update_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    state_data = {
        "session_id": "test_session_123",
        "action": "get_state"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/state", json=state_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    turn_data = {
        "session_id": "test_session_123",
        "player_id": "player_host_001",
        "action": "game_action",
        "action_data": {
            "type": "move",
            "direction": "right"
        }
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=turn_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    end_turn_data = {
        "session_id": "test_session_123",
        "player_id": "player_host_001",
        "action": "end_turn"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/turn", json=end_turn_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    leave_data = {
        "action": "leave_session",
        "session_id": "test_session_123",
        "player_id": "player_guest_002"
    }
    
    response = requests.post(f"{BASE_URL}/multiplayer/session", json=leave_data)
    if response.status_code == 200:
        result = response.json()
    else:
        return False
    
    return True

def test_server_health():
    try:
        response = requests.get(f"{BASE_URL}/health")
        if response.status_code == 200:
            return True
        else:
            return False
    except requests.exceptions.ConnectionError:
        return False

if __name__ == "__main__":
    if not test_server_health():
        exit(1)
    if test_multiplayer_session():
        exit(0)
    else:
        exit(1)