"""Moves question files into one folder per subject and lists the folders
in pubspec.yaml. Run from the app's root folder. Safe to run again."""
import json
from pathlib import Path

base = Path("assets/data/questions")

for path in sorted(base.glob("*.json")):
    if path.name == "index.json":
        continue
    try:
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        subject = data["subject"]
        assert isinstance(subject, str) and subject.replace("_", "").isalpha()
    except Exception:
        print("Left in place (no readable subject):", path.name)
        continue
    target = base / subject / path.name
    if target.exists():
        print("Left in place (already in the folder):", path.name)
        continue
    target.parent.mkdir(exist_ok=True)
    path.rename(target)
    print(path.name, "->", subject + "/")

pubspec = Path("pubspec.yaml")
text = pubspec.read_bytes().decode("utf-8")
newline = "\r\n" if "\r\n" in text else "\n"
lines = text.split(newline)
main = "- assets/data/questions/"
at = next(i for i, line in enumerate(lines) if line.strip() == main)
indent = lines[at][: lines[at].index("-")]
have = {line.strip() for line in lines}
new = [
    f"{indent}{main}{folder.name}/"
    for folder in sorted(base.iterdir())
    if folder.is_dir() and any(folder.glob("*.json"))
    and f"{main}{folder.name}/" not in have
]
lines[at + 1 : at + 1] = new
pubspec.write_bytes(newline.join(lines).encode("utf-8"))
print(f"Added {len(new)} folder(s) to pubspec.yaml")
