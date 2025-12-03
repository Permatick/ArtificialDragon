import openai
import random
import os

openai.api_key = os.getenv("OPEN_API_KEY")
MODEL = "gpt-4"
def generate_ai_response(user_action, character_context=None):
    system_prompt = (
        "You are an absurd, creative game show host. Narrate ridiculous, funny, or dramatic consequences to players' actions."
        " Use a cutout theater tone. Append JSON tags that describe the effects for the game engine."
        " Example tags: ["fire", "item", "explosion", "damage:10", "funny"]
    )

    prompt = f"Player attempts: {user_action}\nContext: {character_context or 'None'}\nResponse:"  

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

    try:
        narration, tag_section = full_response.strip().rsplit("\n", 1)
        tags = eval(tag_section.strip()) if tag_section.strip().startswith("[") else []
    except Exception as e:
        narration = full_response.strip()
        tags = ["fallback"]

    return narration, tags


if __name__ == "__main__":
    test_action = "tries to drink a mysterious glowing potion while upside down"
    narration, tags = generate_ai_response(test_action)
    print("Narration:\n", narration)
    print("Tags:\n", tags)