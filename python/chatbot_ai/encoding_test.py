import os
import asyncio
async def main():
    if os.getenv("ALLOW_LIVE_PROVIDER_TEST") != "1":
        print("Live provider probe disabled; set ALLOW_LIVE_PROVIDER_TEST=1 only after review.")
        return
    import httpx
    from dotenv import load_dotenv

    load_dotenv(".env", override=False)
    key = os.getenv("AI_API_KEY", "").strip()
    model = "nvidia/nemotron-3.5-lightning:free"

    payload = {
        "model": model,
        "messages": [
            {
                "role": "user",
                "content": "\u0623\u062c\u0628 \u0628\u062c\u0645\u0644\u0629 \u0639\u0631\u0628\u064a\u0629 \u0642\u0635\u064a\u0631\u0629: \u0645\u0627 \u0647\u064a AurexSafe\u061f"
            }
        ],
        "max_tokens": 300
    }

    async with httpx.AsyncClient(timeout=60) as client:
        r = await client.post(
            "https://openrouter.ai/api/v1/chat/completions",
            headers={
                "Authorization": f"Bearer {key}",
                "Content-Type": "application/json"
            },
            json=payload
        )

    print("HTTP:", r.status_code)
    data = r.json()

    if r.is_error:
        print("API error:", str(data)[:1000])
        return

    print("Returned model:", data.get("model"))
    print("Finish reason:", data.get("choices", [{}])[0].get("finish_reason"))

    message = data.get("choices", [{}])[0].get("message") or {}
    print("Message fields:", list(message.keys()))
    content = message.get("content")
    print("Content is text:", isinstance(content, str))
    print("Content length:", len(content) if isinstance(content, str) else "None")
    print("Has reasoning field:", bool(message.get("reasoning")))

if __name__ == "__main__":
    asyncio.run(main())
