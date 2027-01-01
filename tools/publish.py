"""Upload only the reviewed Najimi audio ZIPs. No checkout or catalogue edits."""

import argparse
import hashlib
import json
import subprocess
import time
from pack import PACKS, TAGS, archive_name, read, validate_archive, revision
from voices import SECOND


TAG = TAGS["zh1"]
TITLE = "Najimi · Shanghai · Mandarin Level 1 · Second edition"

REPO = "ganeshapp/najimi-assets"
GH = ["gh", "--repo", REPO]
NOTES = """Shanghai · Mandarin Level 1

Thirty half-hour lessons with new Mandarin dialogue, more space between speakers and revised pronunciation cues. The audio and captions belong together. Use Najimi 1.3 or later to install these packs. Earlier versions still have [their original recordings](https://github.com/ganeshapp/najimi-assets/releases/tag/najimi-v1).

Each of the 30 lessons is a separate ZIP. Download in [Najimi](https://github.com/ganeshapp/najimi/releases/latest) or import a ZIP from a lesson’s menu. You can practise the conversation and take a quick review using the same recording.

[Lesson guide for all eight courses](https://github.com/ganeshapp/najimi-assets)

Made by [gapp](https://www.gapp.in)."""


def release(
    current=None, *, wait_for_assets=False, wait_for_public=False, wait_for_draft=False
):
    base = "repos/" + REPO + "/releases"
    for delay in (0, 2, 4, 8, 16):
        time.sleep(delay)
        target = base + ("/" + str(current["id"]) if current else "?per_page=100")
        data = json.loads(
            subprocess.check_output(["gh", "api", target, "-H", "Cache-Control: no-cache"])
        )
        entry = data if current else next((r for r in data if r["tag_name"] == TAG), None)
        if not entry:
            if wait_for_draft:
                continue
            return None
        assert entry["tag_name"] == TAG
        if wait_for_public and entry["draft"]:
            continue
        if len(entry["assets"]) < wait_for_assets:
            continue
        return entry
    raise RuntimeError("GitHub has not returned the expected release state")


def check(local, item, draft):
    assert item["state"] == "uploaded" and item["size"] == local["downloadBytes"]
    assert item["digest"] == "sha256:" + local["sha256"], item["name"]
    if not draft:
        assert item["browser_download_url"] == local["url"]


def anonymous(p):
    data = subprocess.check_output(
        [
            "/usr/bin/curl",
            "--disable",
            "-fsSL",
            "--proto",
            "=https",
            "--proto-redir",
            "=https",
            "--connect-timeout",
            "20",
            "--max-time",
            "180",
            "--retry",
            "3",
            "--user-agent",
            "Najimi-archive-check",
            p["url"],
        ]
    )
    assert len(data) == p["downloadBytes"] and hashlib.sha256(data).hexdigest() == p["sha256"]
    print("Anonymous download verified", p["id"], len(data), flush=True)


def main(action, tracks):
    names = [f"{t}-{n:02}" for t in tracks for n in range(1, 31)]
    packs = [
        read(PACKS / (key + ".json"))["pack"]
        for key in names
        if (PACKS / (key + ".json")).exists()
        and (action != "upload" or (PACKS / archive_name(key)).is_file())
    ]
    assert packs and all(p["revision"] == revision(p["id"].split("-")[0]) and TAG in p["url"] for p in packs)
    assert action == "upload" or [p["id"] for p in packs] == names
    expected = {archive_name(p["id"]): p for p in packs}
    if action in ("upload", "publish"):
        for name, p in expected.items():
            validate_archive(p, PACKS / name)
    r = release()
    if r is None and action == "upload":
        subprocess.run(
            GH
            + [
                "release",
                "create",
                TAG,
                "--title",
                TITLE,
                "--draft",
                "--notes",
                NOTES,
            ],
            check=True,
        )
        r = release(wait_for_draft=True)
    assert r, "Missing Najimi release"
    existing = {a["name"]: a for a in r["assets"]}
    assert existing.keys() <= expected.keys()
    for name, p in expected.items():
        if name in existing:
            check(p, existing[name], r["draft"])
        else:
            assert action == "upload" and r["draft"], name
            print("Uploading", name, flush=True)
            subprocess.run(GH + ["release", "upload", TAG, str(PACKS / name)], check=True)
    r = release(r, wait_for_assets=len(expected))
    assert len(r["assets"]) == len(expected)
    for item in r["assets"]:
        check(expected[item["name"]], item, r["draft"])
    print(len(expected), "GitHub archive digests verified", flush=True)
    if action == "publish" and r["draft"]:
        subprocess.run(GH + ["release", "edit", TAG, "--draft=false"], check=True)
        r = release(r, wait_for_public=True)
    if action in ("publish", "verify"):
        assert not r["draft"]
        for item in r["assets"]:
            check(expected[item["name"]], item, False)
        for p in packs:
            if p["course"]["number"] not in (1, 6, 19, 30):
                continue
            anonymous(p)
        print(r["html_url"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=("upload", "publish", "verify"))
    parser.add_argument("--second", action="store_true")
    args = parser.parse_args()
    if args.second:
        TAG = TAGS["zh2"]
        TITLE = "Najimi · Level 2 in Tokyo, Shanghai and Madrid"
        NOTES = """Ninety new half-hour lessons for [Najimi 1.6 and later](https://github.com/ganeshapp/najimi/releases/latest). Each course continues a story from Level 1.

- **Japanese · Room at the table** follows the friends from the Kōenji exhibition.
- **Mandarin · A map of our own** starts at the bakery in Changning.
- **Spanish · Radio Delicias** brings a familiar group of neighbours to the microphone.

Download one ZIP at a time from a lesson in the app. To transfer a file yourself, choose **Import a lesson ZIP** in the same lesson’s menu. The [lesson guide](https://github.com/ganeshapp/najimi-assets) lists the story and file size of each one.

Made by [gapp](https://www.gapp.in)."""
    main(args.action, SECOND if args.second else ("zh1",))
