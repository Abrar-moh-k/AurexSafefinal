from pathlib import Path
import re

text = Path(".env").read_text(encoding="utf-8-sig")
match = re.search(r"(?m)^AI_API_KEY\s*=(.*)$", text)

if not match:
    print("AI_API_KEY: NOT FOUND")
else:
    raw = match.group(1)
    value = raw.strip().strip('"').strip("'")
    print("Raw value length:", len(raw))
    print("Trimmed value length:", len(value))
    print("Contains whitespace:", any(c.isspace() for c in value))
    print("Starts with sk-:", value.startswith("sk-"))
    print("Has surrounding quotes:", raw.strip().startswith(("'", '"')))
