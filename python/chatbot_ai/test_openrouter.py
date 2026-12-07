"""Optional live provider probe. Never run during test discovery or import.

It may send data and incur provider charges. Direct execution is disabled unless
ALLOW_LIVE_PROVIDER_TEST=1 is explicitly set after reviewing the configured URL.
"""
import json
import os
import urllib.error
import urllib.request
from pathlib import Path

def main() -> int:
    if os.getenv("ALLOW_LIVE_PROVIDER_TEST") != "1":
        print("Live provider probe disabled; set ALLOW_LIVE_PROVIDER_TEST=1 only after review.")
        return 2
    from dotenv import load_dotenv

    load_dotenv(Path(__file__).resolve().parent / ".env", override=False)
    base_url = os.getenv("AI_BASE_URL", "").rstrip("/")
    key = os.getenv("AI_API_KEY", "")
    model = os.getenv("AI_MODEL", "meta-llama/llama-3.2-3b-instruct:free")
    if not base_url or not key:
        print("ERROR: AI_BASE_URL or AI_API_KEY is missing")
        return 1

    payload = {"model": model, "messages": [{"role": "user", "content": "Reply with OK"}], "max_tokens": 20}
    request = urllib.request.Request(
        base_url + "/chat/completions", data=json.dumps(payload).encode("utf-8"),
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"}, method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=40) as response:
            print("HTTP Status:", response.status)
            print("Response:", response.read().decode("utf-8")[:2500])
    except urllib.error.HTTPError as error:
        print("HTTP Status:", error.code)
        print("Provider returned an HTTP error; inspect privately.")
        return 1
    except Exception as error:
        print("Request error:", type(error).__name__)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
