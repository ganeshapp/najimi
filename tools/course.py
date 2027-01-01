"""Build a signed-in-app index and the public, human-readable lesson list."""

import json, random
from voices import ROOT, WORK, ADVANCED, CURRENT, READINGS, SECOND
import sys
from pack import archive_name, read, write, PACKS, validate_archive, sha, dump, source_hashes
from catalog import info
from master import direct, timing
from script import compose


def practice(c):
    lid = c["id"]
    t = c["track"]
    refs = {r["id"]: r for r in c["references"]}
    items = []
    questions = ROOT / "course" / f"{t}-questions.json"
    qs = read(questions).get(lid[-2:], []) if questions.exists() else []
    assert len(qs) == 2, lid
    for i, q in enumerate(qs, 1):
        assert q["id"] in refs and len(set(q["choices"])) == 3, (lid, q)
        choices = [
            dict(id=f"option-{k+1}", text=s, correct=(k == 0), feedback=q["why"])
            for k, s in enumerate(q["choices"])
        ]
        random.Random(lid + str(i)).shuffle(choices)
        items.append(
            dict(
                id=f"{lid}-reply-{i}",
                kind="reply",
                title="Catch the meaning",
                prompt=q["question"],
                sourceRefId=q["id"],
                answerRefId=q["id"],
                hints=[dict(label="A clue", text=refs["w" + q["id"][1:]]["en"])],
                choices=choices,
                explanation=q["why"],
            )
        )
    for i, sid in enumerate([f"s{7+c['number']%6:02}", "bridge"], 1):
        r = refs[sid]
        clue = r["note"] if i == 2 else refs["w" + sid[1:]]["en"]
        items.append(
            dict(
                id=f"{lid}-change-{i}",
                kind="change",
                title="Make it yours" if i == 2 else "Take a turn",
                prompt=r["task"],
                sourceRefId=sid,
                answerRefId=sid,
                explanation=r["en"],
                hints=[
                    dict(label="One clue", text=clue),
                    dict(
                        label="Start with",
                        text=(r["ko"].split()[0] if t.startswith("es") else r["ko"][:2]) + "…",
                    ),
                ],
            )
        )
    return items


def unit(t, n):
    lid = f"{t}-{n:02}"
    file = PACKS / (lid + ".json")
    data = read(file)
    p = data["pack"]
    c = p["course"]
    validate_archive(p, PACKS / archive_name(lid))
    if "sourceHashes" in data:
        actual = source_hashes(t, n)
        assert not actual or actual == data["sourceHashes"], "Changed takes " + lid
    if "performance" in data:
        ev = compose(t, n, data["timing"]["edition"])
        assert all(e["key"] in data["frames"] for e in ev), "Changed voice or script " + lid
        timing(ev, recorded=data["frames"])
        _, current, audio = info(t, n, ev)
        assert data["performance"] == sha(dump([ev, audio])), "Stale audio " + lid
    else:
        current = info(t, n, direct(t, n)[0])[1]
    assert c == current, "Stale recording " + lid
    return dict(
        c,
        **{
            k: p[k]
            for k in ["url", "sha256", "files", "downloadBytes", "installedBytes", "revision"]
        },
        practice=practice(c),
    )


def publish(lessons):
    public = WORK / "public"
    public.mkdir(exist_ok=True)
    write(
        public / "catalog.json",
        [
            {
                k: c[k]
                for k in [
                    "id",
                    "title",
                    "track",
                    "number",
                    "outcome",
                    "durationMs",
                    "previous",
                    "url",
                    "downloadBytes",
                    "installedBytes",
                    "sha256",
                ]
            }
            for c in lessons
        ],
    )
    lines = [
        "# najimi.",
        "",
        "*A little more at home, every day.*",
        "",
        "Eleven courses, 330 half-hour conversations. [Get the Android app](https://github.com/ganeshapp/najimi/releases/latest) or download individual lessons below. Each ZIP holds chaptered audio, reference cards and short pronunciation clips. You can import a saved ZIP from the corresponding lesson’s menu in Najimi.",
        "",
        "Use Najimi 1.6 or later for Level 2 in Tokyo, Shanghai and Madrid. Each story continues from Level 1, with earlier phrases woven into new conversations.",
        "",
        "Shanghai Level 1 has new Mandarin voices and more space between speakers. Use Najimi 1.3 or later for these ZIPs. [First-edition audio for older versions](https://github.com/ganeshapp/najimi-assets/releases/tag/najimi-v1).",
        "",
        "The [catalog](catalog.json) lists file sizes, checksums and earlier lessons to revisit. Korean Level 1 uses the original [Life in Korea V3 recordings](https://github.com/ganeshapp/teum-assets/releases/tag/life-in-korea-v3).",
        "",
    ]
    for t, title in [
        ("zh1", "Shanghai · Mandarin 1"),
        ("zh2", "Shanghai · Mandarin 2 · A map of our own"),
        ("es1", "Madrid · Spanish 1"),
        ("es2", "Madrid · Spanish 2 · Radio Delicias"),
        ("ja1", "Tokyo · Japanese 1"),
        ("ja2", "Tokyo · Japanese 2 · Room at the table"),
        ("ko1", "Seoul · Korean 1"),
        ("ko2", "Busan · Korean 2"),
        ("ko3", "Busan · Korean 3 · Neighbourhood life"),
        ("ko4", "Jeonju · Korean 4 · The guesthouse"),
        ("ko5", "Seoul · Korean 5 · Back among friends"),
    ]:
        lines += ["## " + title, "", "Lesson | What you’ll practise | Size", "---|---|---:"]
        for c in lessons:
            if c["track"] == t:
                lines.append(
                    f"[{c['number']:02} · {c['title']}]({c['url']}) | {c['outcome']} | {c['downloadBytes']/1e6:.1f} MB"
                )
        lines.append("")
    lines += ["Made by [gapp](https://www.gapp.in)", ""]
    (public / "README.md").write_text("\n".join(lines))


def compact(lesson):
    """Store only timed cues. Text translations and chapter titles live in the cards."""
    if "cues" in lesson:
        return lesson
    copy = dict(lesson)
    refs = {r["id"]: r for r in lesson["references"]}
    cues = []
    for row in copy.pop("timeline"):
        ref_id = row["refId"]
        ref = refs.get(ref_id, {})
        assert row["english"] == ref.get("en", "")
        assert row.get("py") == ref.get("py") or (not row.get("py") and not ref.get("py"))
        cues.append(
            [
                row["startMs"],
                row["speechEndMs"],
                row["role"],
                ref_id,
                row["text"] if row["text"] != ref.get("ko") else "",
            ]
        )
    # Defer decoding each lesson's hundreds of cues until it is opened.
    copy["cues"] = json.dumps(cues, ensure_ascii=False, separators=(",", ":"))
    return copy


def main():
    # Published archives are immutable. Keep their metadata even when the
    # original studio takes have been removed from this machine.
    index = ROOT / "assets/course.json"
    prior = read(index)
    original = [
        f"{t}-{n:02}" for t in ("zh1", "v3", "ko2", *ADVANCED, *CURRENT) for n in range(1, 31)
    ]
    added = [f"{t}-{n:02}" for t in SECOND for n in range(1, 31)]
    assert [l["id"] for l in prior] in (original, original + added)
    second = "--second" in sys.argv
    tracks = () if second else ("zh1",) if "--mandarin" in sys.argv else CURRENT
    if second:
        prior = prior[:len(original)]
    lessons = []
    for old in prior:
        if old["track"] not in tracks:
            lessons.append(old)
            continue
        updated = unit(old["track"], old["number"])
        if old["track"] == "zh1":
            assert updated["revision"] == 2 and old["revision"] in (1, 2)
            clocks = (
                old.get("previousChapterMs")
                if old["revision"] == 2
                else {row["id"]: row["startMs"] for row in old["chapters"]}
            )
            assert set(clocks) == {row["id"] for row in updated["chapters"]}
            assert [(r["id"], r["ko"]) for r in updated["references"]] == [
                (r["id"], r["ko"]) for r in old["references"]
            ]
            updated["previousChapterMs"] = clocks
        lessons.append(updated)
    if second:
        lessons.extend(unit(t, n) for t in SECOND for n in range(1, 31))
    seen = set()
    for c in lessons:
        assert c["id"] not in seen and set(c["previous"]) <= seen, c["id"]
        seen.add(c["id"])
        assert c["durationMs"] == 1800000
        assert len(c["practice"]) >= 4 and c["url"].startswith("https://github.com/ganeshapp/")
        for r in c["references"]:
            assert r["audio"] in c["files"]
            assert c["track"] not in READINGS or r.get("py"), r
    assert len(seen) == 330
    publish(lessons)
    write(index, [compact(l) for l in lessons])
    print(
        len(lessons),
        "lessons",
        sum(len(c["references"]) for c in lessons),
        "cards",
        sum(len(c["practice"]) for c in lessons),
        "exercises",
    )


if __name__ == "__main__":
    main()
