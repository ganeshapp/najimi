"""Build reference cards and player metadata directly from the recording script."""

import json
from mandarin import role_for_word
from voices import ROOT, story, punct, say, previous_track, reading_file, READINGS
from script import study
from master import ms


def lesson(track, n, title, outcome, patterns, previous):
    return dict(
        id=f"{track}-{n:02}",
        number=n,
        track=track,
        title=title,
        outcome=outcome,
        patterns=patterns,
        previous=sorted(set(previous)),
        durationMs=1800000,
    )


def card(sid, kind, ko, en, task="", note="", prior=None):
    obj = dict(
        id=sid,
        kind=kind,
        ko=ko,
        en=en,
        task=task,
        note=note,
        parts=[],
        audio=f"reference/{sid}.m4a",
    )
    if prior:
        obj["reviewLesson"] = prior
    return obj


def timed(outline, refs, grammar, events):
    index = {r["id"]: r for r in refs}
    assert len(refs) == len(index)
    chapters = []
    timeline = []
    for e in events:
        key, title = e["section"]
        start, end = ms(e["start"]), ms(e["end"])
        stop = ms(e["end"] + e["pause"])
        if not chapters or key != chapters[-1]["id"]:
            chapters.append(dict(id=key, title=title, startMs=start))
        isko = e["lang"] != "en"
        ref = index.get(e["refId"])
        if isko:
            assert ref, e
            ref.setdefault("atMs", start)
        isrecall = e["tag"] == "?"
        role = (
            ("respond" if isrecall else "repeat" if e["tag"] == "!" else "model")
            if isko
            else ("prompt" if isrecall else "guide")
        )
        # Never expose the answer in an English cue or its gap.
        timeline.append(
            dict(
                startMs=start,
                speechEndMs=end,
                endMs=stop,
                label=title,
                chapterId=key,
                korean=e["text"] if isko else "",
                english=ref["en"] if isko else "",
                py=ref["py"] if isko else "",
                text=e["text"],
                language=e["lang"],
                lessonKey=outline["id"],
                repeat=isko and bool(e["tag"]),
                recall=bool(e["tag"]),
                role=role,
                refId=ref["id"] if isko else "",
            )
        )
    assert timeline[-1]["endMs"] == 1800000
    assert all("atMs" in r for r in refs), [r["id"] for r in refs if "atMs" not in r]
    assert len(chapters) == len({c["id"] for c in chapters})
    assert set(["listen", "recall", "closing"]) <= {c["id"] for c in chapters}
    assert all(e["startMs"] < e["speechEndMs"] < e["endMs"] for e in timeline)
    assert all(x["endMs"] == y["startMs"] for x, y in zip(timeline, timeline[1:]))
    return dict(outline, references=refs, grammar=grammar, timeline=timeline, chapters=chapters)


def info(track, n, events):
    meta, acts, builds, bridge = story(track, n)
    reviews = [r for r in study(track, n) if "reviewLesson" in r]
    k = bridge["src"]
    if k < 0:
        prev = previous_track(track)
        bridge["reviewLesson"] = f"{prev}-{-k:02}"
    elif k:
        bridge["reviewLesson"] = f"{track}-{k:02}"
    readings = reading_file(track) if track in READINGS else None
    subpy = iter(
        json.loads((ROOT / "course" / readings).read_text())[f"{n:02}"] if readings else []
    )
    outline = lesson(
        track,
        n,
        *meta[:2],
        "  ·  ".join(a["pattern"] for a in acts),
        [r["reviewLesson"] for r in reviews + [bridge] if "reviewLesson" in r],
    )
    refs = []
    audio = {}
    grammar = []
    for j, a in enumerate(acts, 1):
        grammar.append(
            dict(
                id=f"g{j}",
                title=a["title"],
                pattern=a["pattern"],
                explanation=a["note"] + "\n\n" + a["tip"],
                examples=[r["id"] for r in a["rows"]],
            )
        )
    for r in [r for a in acts for r in a["rows"]] + [bridge] + reviews:
        sid = r["id"]
        sentence = card(
            sid, "sentence", r["ko"], r["en"], r["prompt"], r["coach"], r.get("reviewLesson")
        )
        sentence.update(py=r["py"], speaker=r["voice"])
        refs.append(sentence)
        audio[sid] = say(r["voice"].upper() if r not in reviews else r["voice"], r["ko"], track)
        if r in reviews or r == bridge:
            continue
        wordid = "w" + sid[1:]
        sentence["parts"].append(wordid)
        refs.append(
            card(
                wordid,
                "word",
                r["word"],
                r["gloss"],
                note=r["coach"],
                prior=r.get("reviewLesson"),
            )
        )
        refs[-1].update(py=r["wpy"], parent=sid)
        audio[wordid] = say(role_for_word(track, r["voice"]), punct(r["word"]), track)
        for k, (ko, en) in enumerate(builds.get(sid, [])):
            sub = f"{sid}-part-{k+1}"
            refs.append(card(sub, "word", ko, en, note="Build up to " + r["ko"]))
            sentence["parts"].append(sub)
            refs[-1].update(py=next(subpy, ""), parent=sid)
            audio[sub] = say(r["voice"].upper(), ko, track)
            for e in events:
                if e["refId"] == sid and e["text"] == ko:
                    e["refId"] = sub
    for e in events:
        if e["lang"] != "en":
            assert audio[e["refId"]]["text"] == e["text"], (n, e)
    course = timed(outline, refs, grammar, events)
    return outline, course, audio
