"""Recover unchanged English cues from the first edition, one lesson at a time."""

import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import zipfile
from mandarin import WORK
from voices import CLIPS, render
from script import compose
from pace_mandarin import save


def restore(c, requests):
    lid = c["id"]
    url = f"https://github.com/ganeshapp/najimi-assets/releases/download/najimi-v1/{lid}-r1.zip"
    assert c["revision"] == 1 and url == c["url"]
    with tempfile.TemporaryDirectory(dir=WORK) as td:
        archive = Path(td) / "zh.zip"
        subprocess.run(
            [
                "curl",
                "--disable",
                "-fsSL",
                "--proto",
                "=https",
                "--proto-redir",
                "=https",
                "--max-time",
                "125",
                "--retry",
                "3",
                url,
                "-o",
                str(archive),
            ],
            check=True,
        )
        assert hashlib.sha256(archive.read_bytes()).hexdigest() == c["sha256"]
        with zipfile.ZipFile(archive) as z:
            assert z.getinfo("lesson.m4a").file_size == c["files"]["lesson.m4a"]
            with z.open("lesson.m4a") as src:
                track = Path(td) / "lesson.m4a"
                track.write_bytes(src.read())
        # 24 kHz is sufficient for a speech-only guide. Extract the cue with
        # a small quiet guard at each end. Never take a Mandarin model or gap.
        decoded = subprocess.check_output(
            [
                "ffmpeg",
                "-nostdin",
                "-v",
                "error",
                "-xerror",
                "-i",
                str(track),
                "-ac",
                "1",
                "-ar",
                "24000",
                "-f",
                "s16le",
                "-",
            ]
        )
        count = 0
        for start, end, mode, ref, text in json.loads(c["cues"]):
            if mode not in ("guide", "prompt") or text not in requests:
                continue
            for dest in requests.pop(text):
                save(dest, decoded[(start - 25) * 48 : (end + 25) * 48])
                count += 1
        return count


def main():
    old = json.loads((WORK / "v1.json").read_text())
    units = [c for c in old if c["track"] == "zh1"]
    assert len(units) == 30
    guides = {
        e["key"]: e for c in units for e in compose("zh1", c["number"], 15) if e["lang"] == "en"
    }
    requests = {}
    for k, e in guides.items():
        dest = CLIPS / (k + ".wav")
        if not dest.exists() and e["text"] == e["spoken"]:
            requests.setdefault(e["text"], []).append(dest)
    for unit in units:
        if any(
            r[4] in requests and r[2] in ("guide", "prompt") for r in json.loads(unit["cues"])
        ):
            print(
                unit["id"],
                restore(unit, requests),
                "restored",
                len(requests),
                "remaining",
                flush=True,
            )
    todo = [e for k, e in guides.items() if not (CLIPS / (k + ".wav")).exists()]
    print("New English guide cues", len(todo), flush=True)
    if todo:
        render(todo, "zh2-english-corrections")
    print("Verified", len(guides), "guide clips", flush=True)


if __name__ == "__main__":
    main()
