"""Validate the advanced Korean scripts and practice questions before recording."""

from collections import Counter
import json
import re
from voices import ADVANCED, ROOT, story, inventory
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
        assert 0 < syllables(small) < syllables(large) < syllables(rows[sid]["ko"]), (where, sid)
    k = transfer["src"]
    assert -30 <= k < n and k != 0, (where, k)
    earlier = study(track, n)
    assert len(earlier) == 5 and len(set(r["reviewLesson"] for r in earlier)) == 5, where
    assert len(questions) == 2 and len(set(q["id"] for q in questions)) == 2, where
    for q in questions:
        assert q["id"] in rows and q["question"] and q["why"], where
        assert len(q["choices"]) == 3 and len(set(q["choices"])) == 3 and all(q["choices"]), where
    return meta[0]


if __name__ == "__main__":
    titles = Counter()
    for track in ADVANCED:
        questions = json.loads((ROOT / "course" / f"{track}-questions.json").read_text())
        assert len(questions) == 30
        for n in range(1, 31):
            title = check_unit(track, n, questions[f"{n:02}"])
            titles[title] += 1
        print(track, "30 lessons, 540 dialogue turns and 60 questions checked")
    assert len(titles) == 90, [t for t in titles if titles[t] > 1]
