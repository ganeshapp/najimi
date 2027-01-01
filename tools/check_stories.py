"""Validate the lesson scripts and practice questions before recording."""

from collections import Counter
import json
from voices import BEGINNER, SECOND, READINGS, reading_file, ROOT, story, inventory
from script import study, syllables


def check_unit(track, n, questions):
    meta, acts, builds, transfer = story(track, n)
    where = f"{track}-{n:02}"
    rows = {r["id"]: r for a in acts for r in a["rows"]}
    assert len(rows) == 18
    # Inventory also validates the permitted scripts and voice identifiers.
    assert len(list(inventory(track, n))) > 150, where
    for r in rows.values():
        assert r["word"] in r["ko"], (where, r["id"], r["word"])
    assert len(builds) == 2, where
    for sid, chain in builds.items():
        small, large = [bit[0] for bit in chain]
        assert large.endswith(small) and rows[sid]["ko"].endswith(large), (where, sid)
        assert 0 < syllables(small) < syllables(large) < syllables(rows[sid]["ko"]), (
            where,
            sid,
        )
    k = transfer["src"]
    if track in BEGINNER:
        assert k == 0 if n == 1 else 0 < k < n, (where, k)
    else:
        assert -30 <= k < n and k != 0, (where, k)
    earlier = study(track, n)
    expected = [lag for lag in (1, 3, 7, 14, 25) if track not in BEGINNER or n > lag]
    assert len(set(r["reviewLesson"] for r in earlier if "reviewLesson" in r)) == len(
        expected
    ), where
    if track in BEGINNER:
        assert all(
            r["reviewLesson"].startswith(track + "-") for r in earlier if "reviewLesson" in r
        )
    if track in (*BEGINNER, *SECOND):
        assert all(bool(r["py"] and r["wpy"]) == (track in READINGS) for r in rows.values())
        assert bool(transfer["py"]) == (track in READINGS)
        if track in READINGS:
            fname = reading_file(track)
            parts = json.loads((ROOT / "course" / fname).read_text())[f"{n:02}"]
            assert len(parts) == 4 and all(parts), where
    assert len(questions) == 2 and len(set(q["id"] for q in questions)) == 2, where
    for q in questions:
        assert q["id"] in rows and q["question"] and q["why"], where
        assert (
            len(q["choices"]) == 3 and len(set(q["choices"])) == 3 and all(q["choices"])
        ), where
    return meta[0]


if __name__ == "__main__":
    titles = Counter()
    for track in (*BEGINNER, *SECOND):
        questions = json.loads((ROOT / "course" / f"{track}-questions.json").read_text())
        assert len(questions) == 30
        for n in range(1, 31):
            title = check_unit(track, n, questions[f"{n:02}"])
            titles[(track, title)] += 1
        print(track, "30 lessons, 540 dialogue turns and 60 questions checked")
    assert len(titles) == 30 * (len(BEGINNER) + len(SECOND)), [t for t in titles if titles[t] > 1]
