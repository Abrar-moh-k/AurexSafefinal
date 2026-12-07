"""Optional live authentication probe; disabled during imports and by default."""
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
    key = os.getenv("AI_API_KEY", "").strip()
    if not key:
        print("ERROR: AI_API_KEY is missing")
        return 1
    req = urllib.request.Request("https://openrouter.ai/api/v1/key", headers={"Authorization": "Bearer " + key}, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=20) as response:
            data = json.loads(response.read().decode("utf-8"))
            print("HTTP Status:", response.status)
            print("Key info returned:", bool(data.get("data")))
    except urllib.error.HTTPError as error:
        print("HTTP Status:", error.code)
        print("Provider returned an HTTP error; inspect privately.")
        return 1
    except Exception as error:
        print("Error:", type(error).__name__)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
