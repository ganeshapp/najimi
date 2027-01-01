"""Offline recording workers. Speech models and takes stay out of the app."""

from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import hashlib, json, os, re, sys, subprocess, time, traceback

from mandarin import role_for_word, say_zh, guide_pronunciation

ADVANCED = ("ko3", "ko4", "ko5")
CURRENT = ("es1", "ja1")
BEGINNER = ("zh1", *CURRENT)
SECOND = ("zh2", "es2", "ja2")
READINGS = ("zh1", "ja1", "zh2", "ja2")


def reading_file(track):
    assert track in READINGS
    return "parts.json" if track == "zh1" else f"{track}-parts.json"


def previous_track(track):
    if track in BEGINNER:
        raise ValueError(f"No preceding course for {track}")
    return "v3" if track == "ko2" else f"{track[:2]}{int(track[2:])-1}"



HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
WORK = ROOT / "artifacts"
CLIPS = WORK / "clips"
DART = Path(
    os.getenv("NAJIMI_DART", Path.home() / "development/flutter/bin/cache/dart-sdk/bin/dart")
)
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


# Keep kanji on the cards. Give the model kana for ambiguous readings
# where the lesson is teaching a particular counter or time expression.
def pronunciation(text):
    if text == "鳥。":
        return "とり。"
    for written, spoken in (
        ("三〇二号室", "さんまるにごうしつ"),
        ("四階", "よんかい"),
        ("八百円", "はっぴゃくえん"),
        ("千五百円", "せんごひゃくえん"),
        ("十一時", "じゅういちじ"),
        ("何号室", "なんごうしつ"),
        ("何名様", "なんめいさま"),
        ("何曜日", "なんようび"),
        ("何枚", "なんまい"),
        ("一台", "いちだい"),
        ("一本", "いっぽん"),
        ("二本", "にほん"),
        ("三人", "さんにん"),
        ("一回", "いっかい"),
        ("辛い", "からい"),
        ("描い", "かい"),
        ("描き", "かき"),
        ("描く", "かく"),
        ("端で", "はしで"),
        ("入ります", "はいります"),
        ("展示会を開き", "展示会をひらき"),
        ("降って", "ふって"),
        ("空いて", "あいて"),
        ("降ります", "おります"),
        ("降りた", "おりた"),
        ("降りました", "ふりました"),
        ("降りそう", "ふりそう"),
        ("三十分", "さんじゅっぷん"),
        ("開きます", "あきます"),
        ("開く前", "あく前"),
        ("何時", "なんじ"),
        ("明日", "あした"),
        ("阿佐ヶ谷", "あさがや"),
        ("角", "かど"),
        ("何階", "なんがい"),
        ("三階", "さんがい"),
        ("十分", "じゅっぷん"),
        ("何分", "なんぷん"),
        ("七時", "しちじ"),
        ("四時", "よじ"),
        ("九時", "くじ"),
    ):
        text = text.replace(written, spoken)
    return text


def japanese_two(text):
    # Apply the longest matching counter, name or phrase first.
    readings = json.loads((ROOT / "course/ja2-readings.json").read_text())
    for word, kana in readings.items():
        text = text.replace(word, kana)
    return pronunciation(text)


def say(role, text, track=None):
    text = text.strip().replace("’", "'").replace("…", "...")
    if role in EN:
        lang = "en"
        voice = 9
        speed, level = EN[role]
        assert text and not re.search("[가-힣一-鿿ぁ-ヿ]", text), text
    elif (track or "").startswith("zh"):
        assert re.search("[一-鿿]", text) and not re.search("[a-zA-Z0-9]", text), text
        return say_zh(role, text)
    elif track in (*CURRENT, "es2", "ja2"):
        lang = track[:2]
        if lang == "es":
            assert re.search("[a-zA-ZáéíóúüñÁÉÍÓÚÜÑ]", text) and not re.search(
                "[0-9가-힣一-鿿ぁ-ヿ]", text
            ), text
        else:
            assert re.search("[一-鿿ぁ-ヿ]", text) and not re.search(
                "[가-힣a-zA-Z0-9]", text
            ), text
        voice = {"f": 0, "m": 5, "g": 3, "h": 7}["f" if role == "slow" else role.lower()]
        speed, level = (
            (0.70, -18.9)
            if role == "slow"
            else (0.77, -19.1) if role.isupper() else (0.94, -19.7)
        )
    else:
        assert re.search("[가-힣]", text) and not re.search("[a-zA-Z0-9一-鿿]", text), text
        lang = "ko"
        voice = {"f": 0, "m": 5, "g": 3, "h": 7}["f" if role == "slow" else role.lower()]
        speed, level = (
            (0.70, -18.9)
            if role == "slow"
            else (0.75, -19.1) if role.isupper() else (0.96, -19.7)
        )
    spoken = pronunciation(text) if lang == "ja" else text
    if track == "ja2" and lang == "ja":
        spoken = japanese_two(text)
    if track == "es2" and lang == "es":
        spoken = re.sub(r"\bB\b", "be", text)
        spoken = re.sub(r"\bD\b", "de", spoken)
    if lang == "en" and (track or "").startswith("zh"):
        spoken = guide_pronunciation(text)
    key = hashlib.sha256(f"njm1|{voice}|{lang}|{speed:.2f}|{spoken}".encode()).hexdigest()[:24]
    return dict(
        key=key,
        text=text,
        spoken=spoken,
        voice=voice,
        lang=lang,
        speed=speed,
        level=level,
        actor=role,
    )


def punct(t):
    return t if t[-1] in ".?!。？！" else t + ("。" if re.search("[一-鿿ぁ-ヿ]", t) else ".")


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
            fields = split(lines[2 + a * 7 + i], 8 if track in READINGS else 6)
            ko, en, prompt, word, gloss, coach = fields[:6]
            py, wpy = fields[6:] if track in READINGS else ("", "")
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
    yield say("host", m[2], track)
    yield say("soft", m[3], track)
    yield say("soft", m[4], track)
    for a in acts:
        for key, voice in [
            ("scene", "host"),
            ("check", "ask"),
            ("solution", "soft"),
            ("tip", "aside"),
        ]:
            yield say(voice, a[key], track)
        for k, s in enumerate(parts(a["note"])):
            yield say("soft" if k == 0 else "host", s, track)
        for i, r in enumerate(a["rows"]):
            for role, t in [
                (r["voice"], r["ko"]),
                (r["voice"].upper(), r["ko"]),
                (role_for_word(track, r["voice"]), punct(r["word"])),
                ("mark", punct(r["gloss"])),
                ("host", r["en"]),
                ("ask", r["prompt"]),
                ("soft" if i % 2 == 0 else "aside", r["coach"]),
            ]:
                yield say(role, t, track)
            for ko, en in chains.get(r["id"], []):
                yield say(r["voice"].upper(), ko, track)
                yield say("mark", punct(en), track)
    for role, t in [
        ("ask", b["prompt"]),
        ("f", b["ko"]),
        ("F", b["ko"]),
        ("host", b["en"]),
        ("soft", b["coach"]),
    ]:
        yield say(role, t, track)


def render(items, name):
    items = list(
        {e["key"]: e for e in items if not (CLIPS / (e["key"] + ".wav")).exists()}.values()
    )
    if not items:
        return
    if any(e["lang"] == "zh" for e in items):
        raise ValueError("Record Mandarin with record_mandarin.py and master the takes first.")
    count = min(int(os.getenv("NAJIMI_WORKERS", "4")), len(items))
    groups = [[] for _ in range(count)]
    for lang in ["en", "ko", "zh", "es", "ja"]:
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
    args = sys.argv[1:] or [f"{track}-{n:02}" for n in range(1, 31) for track in CURRENT]
    from script import compose

    errors = []
    for key in args:
        t, n = key.split("-")
        try:
            for _ in range(720):
                if path(t, int(n)).exists():
                    break
                time.sleep(5)
            items = list(inventory(t, int(n)))
            # Bring back earlier takes even after local recording caches were cleared.
            if t in (*ADVANCED, *BEGINNER, *SECOND):
                items.extend(compose(t, int(n), 15))
            render(items, key)
            cues = WORK / "cues.json"
            if cues.exists():
                render(json.loads(cues.read_text()), "hints")
        except Exception:
            traceback.print_exc()
            errors.append(key)
    print("DONE, failed:", errors)
