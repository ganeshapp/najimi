"""Plan the Shanghai voice sessions. Importable from both studio Python environments."""

import json
from pathlib import Path
import hashlib
import re

WORK = Path(__file__).resolve().parents[1] / "artifacts" / "zh2"
CAST = {"f": "vivian", "h": "ryan", "g": "serena", "m": "aiden"}


def guide_pronunciation(t):
    # Approximate Shanghai names for the English narrator only. Keep subtitles unchanged.
    names = {
        "Yue": "Yway",
        "Xin": "Shin",
        "Lei": "Lay",
        "Hongqiao": "Hong Chow",
        "Xuhui": "Shü Hway",
        "Changning": "Chahng Ning",
        "Doudou": "Doe Doe",
        "Suzhou": "Soo Joe",
        "Jing'an": "Jing Ahn",
        "Changle": "Chahng Luh",
        "Xiao Zhang": "Shyao Jahng",
        "Xiao Gu": "Shyao Goo",
        "Dongchang": "Dong Chahng",
        "Zhongshan": "Jong Shahn",
        "Xiangyang": "Shyang Yang",
    }
    for a, b in names.items():
        t = re.sub(r"\b" + a + r"\b", b, t)
    return t


def role_for_word(track, actor):
    return "word-" + actor if track.startswith("zh") else "slow"


def spec(actor, text):
    role = actor.removeprefix("word-").lower()
    speaker = CAST[role]
    kind = "word" if actor.startswith("word-") else "study" if actor.isupper() else "dialogue"
    # Each deliberate take is based on the same approved native reading.
    key = hashlib.sha256(f"shanghai2|{speaker}|{text}".encode()).hexdigest()[:24]
    return key, speaker, kind


def say_zh(actor, text):
    take, speaker, kind = spec(actor, text)
    speed, level = {"dialogue": (0.95, -19.7), "study": (0.84, -19.1), "word": (0.8, -18.9)}[
        kind
    ]
    return dict(
        key=take + "-" + kind,
        text=text,
        spoken=text,
        voice=speaker,
        lang="zh",
        speed=speed,
        level=level,
        actor=actor,
    )


def count(text):
    return len(re.findall("[一-鿿]", text))


def jobs(track="zh1", numbers=range(1, 31)):
    from voices import story, punct, ROOT, reading_file
    from script import study
    assert track in ("zh1", "zh2")

    readings = json.loads((ROOT / "course" / reading_file(track)).read_text())
    items = {}

    def add(actor, text, py, sid):
        key, speaker, kind = spec(actor, text)
        job = items.setdefault(
            key, dict(key=key, speaker=speaker, text=text, py=py, lesson=n, targets=[], refs=[])
        )

        def normalize(t):
            return re.sub(r"[\W_]", "", t.lower())

        assert normalize(job["py"]) == normalize(py), (text, job["py"], py)
        if kind not in job["targets"]:
            job["targets"].append(kind)
        if f"{n:02}-{sid}" not in job["refs"]:
            job["refs"].append(f"{n:02}-{sid}")

    for n in numbers:
        _, acts, builds, bridge = story(track, n)
        sub = iter(readings[f"{n:02}"])
        for r in [r for a in acts for r in a["rows"]] + [bridge]:
            sid, role = r["id"], r["voice"]
            for actor in [role, role.upper()]:
                add(actor, r["ko"], r["py"], sid)
            if r is not bridge:
                add(role_for_word(track, role), punct(r["word"]), r["wpy"], "w" + sid[1:])
                for j, (t, _) in enumerate(builds.get(sid, []), 1):
                    add(role.upper(), t, next(sub), f"{sid}-part-{j}")
        assert next(sub, None) is None
        # Level 2 starts by recalling already familiar voices from Shanghai 1.
        # Include the original actors for every review, even in a single-unit run.
        if track == "zh2":
            for r in study(track, n):
                add(r["voice"], r["ko"], r["py"], r["id"])
    return list(items.values())


if __name__ == "__main__":
    WORK.mkdir(parents=True, exist_ok=True)
    rows = jobs()
    (WORK / "jobs.json").write_text(json.dumps(rows, ensure_ascii=False, indent=1))
    print(len(rows), "unique readings,", sum(len(r["targets"]) for r in rows), "studio clips")
