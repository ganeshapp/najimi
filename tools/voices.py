"""Offline recording workers. Speech models and takes stay out of the app."""

from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import hashlib, json, os, re, sys, subprocess, time, traceback

ADVANCED = ("ko3", "ko4", "ko5")
HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
WORK = ROOT / "artifacts"
CLIPS = WORK / "clips"
DART = Path(os.getenv("NAJIMI_DART", Path.home() / "development/flutter/bin/cache/dart-sdk/bin/dart"))
PKG = HERE / ".dart_tool/package_config.json"
for f in (CLIPS, WORK / "logs", WORK / "packs"):
    f.mkdir(exist_ok=True, parents=True)
EN = {
    "host": (1.0, -20.4),
    "soft": (0.92, -20.8),
    "aside": (1.07, -21.5),
    "ask": (0.96, -19.7),
    "mark": (0.89, -19.5),
    "cue": (1.03, -20.7),
}


def say(role, text):
    text = text.strip().replace("’", "'").replace("…", "...")
    if role in EN:
        lang = "en"
        voice = 9
        speed, level = EN[role]
        assert text and not re.search("[가-힣一-鿿]", text), text
    else:
        zh = bool(re.search("[一-鿿]", text))
        assert zh or re.search("[가-힣]", text), text
        assert not re.search("[a-zA-Z0-9]", text), text
        lang = "zh" if zh else "ko"
        voice = ({"f": 3, "m": 64, "g": 18, "h": 76} if zh else {"f": 0, "m": 5, "g": 3, "h": 7})[
            "f" if role == "slow" else role.lower()
        ]
        speed, level = (
            ((0.73 if zh else 0.70), -18.9)
            if role == "slow"
            else ((0.80 if zh else 0.75), -19.1) if role.isupper() else ((0.98 if zh else 0.96), -19.7)
        )
    key = hashlib.sha256(f"njm1|{voice}|{lang}|{speed:.2f}|{text}".encode()).hexdigest()[:24]
    return dict(key=key, text=text, voice=voice, lang=lang, speed=speed, level=level, actor=role)


def punct(t):
    return t if t[-1] in ".?!。？！" else t + ("。" if re.search("[一-鿿]", t) else ".")


def parts(t):
    return re.split(r"(?<=[.?!]) +(?=[A-Z])", t)


def path(track, n):
    return ROOT / "course" / track / f"{n:02}.txt"


def story(track, n):
    lines = [s.strip() for s in path(track, n).read_text().splitlines() if s.strip()]
    assert len(lines) == 25, (track, n, len(lines))

    def split(s, count):
        vs = [v.strip() for v in s.split("|")]
        assert len(vs) == count and all(vs), s
        return vs

    meta = split(lines[0], 5)
    acts = []
    for a in range(3):
        title, scene, pattern, note, check, solution, tip, cast = split(lines[1 + a * 7][2:], 8)
        cast = [s.strip() for s in cast.split(",")]
        assert len(cast) == 2 and cast[0] != cast[1], cast
        rows = []
        for i in range(6):
            fields = split(lines[2 + a * 7 + i], 8 if track == "zh1" else 6)
            ko, en, prompt, word, gloss, coach = fields[:6]
            py, wpy = fields[6:] if track == "zh1" else ("", "")
            rows.append(
                dict(
                    id=f"s{a*6+i+1:02}",
                    ko=ko,
                    en=en,
                    prompt=prompt,
                    word=word,
                    gloss=gloss,
                    coach=coach,
                    voice=cast[i % 2],
                    py=py,
                    wpy=wpy,
                )
            )
        acts.append(
            dict(
                title=title,
                scene=scene,
                pattern=pattern,
                note=note,
                check=check,
                solution=solution,
                tip=tip,
                rows=rows,
            )
        )
    builds = {}
    for s in lines[22:24]:
        sid, x, y, gloss = split(s[1:], 4)
        u, v = [g.strip() for g in gloss.split("/", 1)]
        builds[sid] = [(x, u), (y, v)]
    src, prompt, ko, py, en, coach = split(lines[24][1:], 6)
    bridge = dict(
        id="bridge",
        voice="f",
        ko=ko,
        en=en,
        prompt=prompt,
        py=py if py != "-" else "",
        coach=coach,
        src=int(src),
    )
    return meta, acts, builds, bridge


def inventory(track, n):
    m, acts, chains, b = story(track, n)
    yield say("host", m[2])
    yield say("soft", m[3])
    yield say("soft", m[4])
    for a in acts:
        for key, voice in [("scene", "host"), ("check", "ask"), ("solution", "soft"), ("tip", "aside")]:
            yield say(voice, a[key])
        for k, s in enumerate(parts(a["note"])):
            yield say("soft" if k == 0 else "host", s)
        for i, r in enumerate(a["rows"]):
            for role, t in [
                (r["voice"], r["ko"]),
                (r["voice"].upper(), r["ko"]),
                ("slow", punct(r["word"])),
                ("mark", punct(r["gloss"])),
                ("host", r["en"]),
                ("ask", r["prompt"]),
                ("soft" if i % 2 == 0 else "aside", r["coach"]),
            ]:
                yield say(role, t)
            for ko, en in chains.get(r["id"], []):
                yield say(r["voice"].upper(), ko)
                yield say("mark", punct(en))
    for role, t in [
        ("ask", b["prompt"]),
        ("f", b["ko"]),
        ("F", b["ko"]),
        ("host", b["en"]),
        ("soft", b["coach"]),
    ]:
        yield say(role, t)


def render(items, name):
    items = list({e["key"]: e for e in items if not (CLIPS / (e["key"] + ".wav")).exists()}.values())
    if not items:
        return
    count = min(int(os.getenv("NAJIMI_WORKERS", "4")), len(items))
    groups = [[] for _ in range(count)]
    for lang in ["en", "ko", "zh"]:
        cost = [0] * count

        def effort(e):
            return (len(e["text"]) + 4) / e["speed"]

        for e in sorted((e for e in items if e["lang"] == lang), key=effort, reverse=True):
            i = cost.index(min(cost))
            groups[i].append(e)
            cost[i] += effort(e)
    print("Recording", name, len(items), time.strftime("%H:%M:%S"), flush=True)

    def worker(i):
        tasks = WORK / "logs" / f"{name}-{i}.json"
        tasks.write_text(json.dumps(groups[i], ensure_ascii=False))
        with tasks.with_suffix(".log").open("w") as log:
            subprocess.run(
                [str(DART), "--packages=" + str(PKG), str(HERE / "render.dart"), str(tasks)],
                cwd=ROOT,
                stdout=log,
                stderr=subprocess.STDOUT,
                check=True,
            )

    with ThreadPoolExecutor(max_workers=count) as pool:
        list(pool.map(worker, range(count)))
    assert all((CLIPS / (e["key"] + ".wav")).is_file() for e in items)
    print("Recorded", name, time.strftime("%H:%M:%S"), flush=True)


if __name__ == "__main__":
    args = sys.argv[1:] or [f"{track}-{n:02}" for track in ADVANCED for n in range(1, 31)]
    from script import compose

    errors = []
    for key in args:
        t, n = key.split("-")
        try:
            for _ in range(120):
                if path(t, int(n)).exists():
                    break
                time.sleep(5)
            items = list(inventory(t, int(n)))
            # Bring back earlier takes even after local recording caches were cleared.
            if t in ADVANCED:
                items.extend(compose(t, int(n), 15))
            render(items, key)
            cues = WORK / "cues.json"
            if cues.exists():
                render(json.loads(cues.read_text()), "hints")
        except Exception:
            traceback.print_exc()
            errors.append(key)
    print("DONE, failed:", errors)
