"""Builds hub/ (the AI Skills Hub submission) from the skill in skills/beats-prompter.

The hub scans SKILL.md for storage locations (URLs, drive paths, shares), does not accept scripts or archives,
and limits a submission to 10 attachments and 120 KB in total. So hub/SKILL.md is the repository SKILL.md with
those references reworded, and the attachments are the documents and JSON files only.

Usage: python tools/build-hub.py
"""
import os
import re
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKILL = os.path.join(ROOT, "skills", "beats-prompter")
HUB = os.path.join(ROOT, "hub")
ATT = os.path.join(HUB, "attachments")

ALLOWED = {".md", ".txt", ".csv", ".json", ".yaml", ".yml", ".xml", ".html", ".png", ".jpg", ".jpeg", ".gif"}
LIMIT = 120 * 1024

GET_THE_KIT = """## Get the kit

This skill is instructions plus a small open-source tool. The tool (PowerShell scripts, the prompter page and the voice matcher) lives in the `beats-prompter` repository on GitHub, owned by GuillaumeCodes, because a skills hub does not host scripts. Clone that repository and work in its `skills/beats-prompter` folder; every `kit` path below is relative to that folder.

The attached files (`talk-format.md`, `customizing.md`, `voice-following.md`, `troubleshooting.md`, `talk.schema.json`, `config.example.json`, `talk.example.json`, `README.md`) are the same documents that ship in the repository. `README.md` has the exact clone command.

"""

REPLACEMENTS = [
    ('-Action Import -Deck "C:\\path\\my-talk.pptx"', '-Action Import -Deck "my-talk.pptx"'),
    ("write `talk.json` and `prompter\\talk.js`", "write `talk.json` and the generated prompter data file"),
    ("Never commit or share `config.json`, `talk.json`, `prompter\\talk.js`, `prompter\\obs.js` (it holds the OBS WebSocket password), `.state\\`, recordings or take logs.",
     "Never commit or share `config.json`, `talk.json`, the generated prompter data file, the OBS connection file (it holds the OBS WebSocket password), the kit's state folder, recordings or take logs."),
    ("stores a generated WebSocket password in `.state` and `prompter\\obs.js`", "stores a generated WebSocket password in local files that are git-ignored"),
    ("`kit\\config.example.json` to `kit\\config.json`", "`kit/config.example.json` to `kit/config.json`"),
]

ATTACHMENTS = [
    ("references/talk-format.md", "talk-format.md"),
    ("references/customizing.md", "customizing.md"),
    ("references/voice-following.md", "voice-following.md"),
    ("references/troubleshooting.md", "troubleshooting.md"),
    ("kit/talk.schema.json", "talk.schema.json"),
    ("kit/config.example.json", "config.example.json"),
    ("kit/examples/quarterly-review/talk.json", "talk.example.json"),
]

FLAGGED = [r"https?://", r"[A-Za-z]:\\", r"\\\\[A-Za-z]", r"%[A-Za-z]+%", r"\.state", r"obs\.js", r"talk\.js(?!on)", r"OneDrive|SharePoint"]


def main():
    body = open(os.path.join(SKILL, "SKILL.md"), encoding="utf-8").read().replace("\r\n", "\n")
    for old, new in REPLACEMENTS:
        assert old in body, "expected text not found: " + old
        body = body.replace(old, new)
    marker = "## When to use this skill"
    assert marker in body
    body = body.replace(marker, GET_THE_KIT + marker, 1)

    os.makedirs(ATT, exist_ok=True)
    for f in os.listdir(ATT):
        os.remove(os.path.join(ATT, f))
    with open(os.path.join(HUB, "SKILL.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write(body)
    for src, dst in ATTACHMENTS:
        shutil.copyfile(os.path.join(SKILL, *src.split("/")), os.path.join(ATT, dst))
    shutil.copyfile(os.path.join(ROOT, "README.md"), os.path.join(ATT, "README.md"))

    total = os.path.getsize(os.path.join(HUB, "SKILL.md"))
    files = sorted(os.listdir(ATT))
    for f in files:
        assert os.path.splitext(f)[1].lower() in ALLOWED, "not accepted by the hub: " + f
        total += os.path.getsize(os.path.join(ATT, f))
    assert len(files) <= 10, "more than 10 attachments"
    assert total <= LIMIT, "over the 120 KB limit"

    problems = []
    for i, line in enumerate(body.split("\n"), 1):
        for pat in FLAGGED:
            if re.search(pat, line, re.I):
                problems.append("SKILL.md line %d matches %s: %s" % (i, pat, line.strip()[:90]))
    print("attachments: %d, total %d bytes of %d" % (len(files), total, LIMIT))
    if problems:
        print("\n".join(problems))
        raise SystemExit("hub/SKILL.md still names storage locations")
    print("hub/SKILL.md names no URLs, drive paths or shares")


if __name__ == "__main__":
    main()
