from flask import Flask, request, jsonify
from flask_cors import CORS
import openai
import random
import os

openai.api_key = os.getenv("OPEN_API_KEY")
MODEL = "gpt-4o"

app = Flask(__name__)
CORS(app)


def generate_ai_response(user_action, character_context=None):
    system_prompt = (
        "You are an absurd, creative game show host. Narrate ridiculous, funny, or dramatic consequences to players' actions."
        " Use a cutout theater tone. Append JSON tags that describe the effects for the game engine."
        " Example tags: [\"fire\", \"item\", \"explosion\", \"damage:10\", \"funny\"]"
    )

    prompt = f"Player attempts: {user_action}\nContext: {character_context or 'None'}\nResponse:"

    try:
        response = openai.ChatCompletion.create(
            model=MODEL,
            messages=[
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": prompt}
            ],
            temperature=0.9,
            max_tokens=300,
        )

        full_response = response["choices"][0]["message"]["content"]

        narration, tag_section = full_response.strip().rsplit("\n", 1)
        tags = eval(tag_section.strip()) if tag_section.strip().startswith("[") else []
        tags = sanitize_tags(tags)
    except Exception as e:
        narration = "Something chaotic happened, but we can't describe it yet."
        tags = ["fallback"]

    return narration.strip(), tags


ALLOWED_TAGS = {"fire", "ice", "funny", "explosion", "item", "npc", "damage", "heal", "chaos", "curse"}

def sanitize_tags(raw_tags):
    clean_tags = []
    for tag in raw_tags:
        if ":" in tag:
            key, value = tag.split(":", 1)
            if key in ALLOWED_TAGS:
                try:
                    value = int(value)
                    clean_tags.append(f"{key}:{value}")
                except:
                    continue
        elif tag in ALLOWED_TAGS:
            clean_tags.append(tag)
    return clean_tags if clean_tags else ["fallback"]

@app.route("/generate-response", methods=["POST"])
def handle_request():
    data = request.get_json()
    user_action = data.get("action")
    context = data.get("context")

    if not user_action:
        return jsonify({"error": "Missing 'action' field.")}), 400

    narration, tags = generate_ai_response(user_action, context)
    return jsonify({"narration": narration, "tags": tags})

if __name__ == "__main__":
    app.run(port=5000)