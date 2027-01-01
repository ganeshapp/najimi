"""Plan three scenes, guided practice, delayed recall, and a personal transfer."""

import gzip, json, re
from functools import lru_cache
from mandarin import role_for_word
from voices import (
    ADVANCED,
    SECOND,
    previous_track,
    BEGINNER,
    CURRENT,
    story,
    parts as note_parts,
    say,
    ROOT,
    WORK,
    punct,
)


@lru_cache(maxsize=1)
def seoul():
    return json.loads(gzip.decompress((ROOT / "course/ko1.json.gz").read_bytes()))


def study(track, n, legacy=False):
    # Recall the same line again after a longer interval.
    reviews = []
    for lag, slot in [(1, 0), (3, 1), (7, 0), (14, 1), (25, 0)]:
        k = n - lag
        if legacy and k > 0:
            continue
        if k <= 0 and track in BEGINNER:
            continue
        if track in (*ADVANCED, *CURRENT, *SECOND):
            origin = track if k > 0 else previous_track(track)
            number = k if k > 0 else k + 30
            rows = [r for a in story(origin, number)[1] for r in a["rows"]]
            # Two durable expressions from contrasting scenes, revisited at
            # the same intervals on both sides of a level boundary.
            choices = rows[slot * 9 : slot * 9 + 9]

            def score(row):
                size = syllables(row["ko"])
                return (int(9 <= size <= 18), int(row["id"][-1] in "24680"), len(row["word"]))

            r = max(choices, key=score)
            if origin == "ko2" and number == 30 and slot == 0:
                r = rows[16]
            source = f"{origin}-{number:02}"
        elif k <= 0:
            prior = seoul()[29 + k]
            ids = ["s18", "s17"] if k == 0 else ["s03", "s10"]
            a = next(r for r in prior["references"] if r["id"] == ids[slot])
            r = dict(
                ko=a["ko"],
                en=a["en"],
                prompt=a["task"] or a["en"],
                coach=a["note"],
                py="",
                voice="f" if slot == 0 else "m",
            )
            source = prior["id"]
        else:
            rows = [r for a in story(track, k)[1] for r in a["rows"]]
            r = rows[[(k * 7) % 9, 9 + (k * 5) % 9][slot]]
            source = f"{track}-{k:02}"
        reviews.append(dict(r, id=f"back-{len(reviews)+1}", reviewLesson=source))
    if not legacy and len(reviews) < 4:
        rows = [r for a in story(track, n)[1] for r in a["rows"]]
        for i in [1, 4, 10, 16][len(reviews) :]:
            reviews.append(rows[i])
    return reviews


def local(track, t):
    return t.replace(
        "Korean", {"zh": "Mandarin", "es": "Spanish", "ja": "Japanese"}.get(track[:2], "Korean")
    )


def cues(classic=False):
    for track in ["zh1", "ko2"] if classic else ["ko3", *CURRENT]:
        for role, pools in [
            ("soft", [INTRO, RESPOND, SWAP, RECAP]),
            ("cue", [CHAIN, REVIEW, CALL, HOME, FREE, MINI, PAIRS, BRIDGE, SPOT, ROLE]),
        ]:
            for pool in pools:
                for t in pool:
                    yield say(role, local(track, t))
    if not classic:
        for role, phrases in [("cue", QUICK), ("soft", REPLIES + SWITCH_SIDES + RECALL)]:
            for phrase in phrases:
                yield say(role, phrase)
        return
    for k in range(1, 26):
        for r in study("ko2", k, True):
            if r["reviewLesson"].startswith("v3-"):
                for role, t in [("ask", r["prompt"]), ("host", r["en"]), (r["voice"], r["ko"])]:
                    yield say(role, t)


INTRO = [
    "Listen to the short piece first. Say it in the space, then try the whole line.",
    "Take the short piece. When the voice stops, it's yours.",
    "Try the parts aloud. Then join them.",
    "A little at a time, out loud.",
    "Say it in the gap.",
]
CHAIN = [
    "Start at the end.",
    "Take it from the last few words.",
    "Build it backwards.",
    "The ending first.",
    "From the end.",
]
REVIEW = [
    "A quick trip back.",
    "A voice from earlier.",
    "Remember this one?",
    "A moment from another day.",
    "Go back a little.",
]
CALL = [
    "I'll give you the meaning. You give me the Korean.",
    "Your turn, in Korean.",
    "Say these in Korean.",
    "Can you bring these back?",
    "Try these without the model.",
]
RESPOND = [
    "You take the second part. Hear the first line, answer in the space, then compare.",
    "Take the replies. There'll be a voice after the pause to compare with yours.",
    "Play the second person in each scene. Answer before they do.",
]
SWAP = [
    "Swap sides. This time, start each pair. I'll give you the meaning.",
    "Other side now. You start, from the English.",
    "Change places. You go first, in Korean.",
]
HOME = [
    "One last listen. Back to the beginning.",
    "Back to that first conversation.",
    "Hear where you started.",
    "Now listen to the opening again.",
]
FREE = [
    "One last change. Make it yours.",
    "Take it somewhere new.",
    "One for you to try on your own.",
    "Try this in your own words.",
]
MINI = [
    "Try the whole thing.",
    "Put it together.",
    "All of it now.",
    "From the top.",
    "Join it up.",
]
PAIRS = ["Hear the two sides together.", "Listen to the exchange.", "Listen to them together."]
BRIDGE = [
    "Now change the situation.",
    "A different twist.",
    "What if this happened?",
    "Let's change one detail.",
]
RECAP = [
    "A few quick decisions. Say what fits, then listen.",
    "No help this time. Give it a try in Korean.",
    "I'll give you the situation or the meaning. Find the Korean.",
    "A few lines from memory. Say them out loud.",
]
SPOT = [
    "Can you catch just one piece? Hear the Korean and think of the meaning.",
    "A few sounds to recognise. What's the meaning?",
]
ROLE = ["Back to the first scene.", "Next scene.", "Last scene."]


QUICK = ["Your turn.", "From memory.", "How would you say it?", "Try these.", "Over to you."]
REPLIES = [
    "Listen for your cue. Take the replies.",
    "You have the second line.",
    "Answer as yourself, then compare.",
]
SWITCH_SIDES = ["Swap roles. You start.", "Now you open.", "This time you go first."]
RECALL = ["One last round, from memory.", "Without the script.", "Find the words yourself."]


def syllables(t):
    # Approximate the time needed to reproduce a phrase. Japanese kanji
    # often occupy two beats. In Spanish count vowel groups, not letters.
    han = len(re.findall("[一-鿿]", t))
    kana = len(re.findall("[ぁ-んァ-ヴー]", t))
    if kana:
        return 2 * han + kana - len(re.findall("[ゃゅょャュョ]", t))
    if han or re.search("[가-힣]", t):
        return han + len(re.findall("[가-힣]", t))
    return len(re.findall(r"[aeiouáéíóúü]+|\by\b", t.lower()))


def compose(track, n, extra=0):
    meta, acts, builds, bridge = story(track, n)
    reviews = study(track, n)
    events = []

    def chapter(cid, title):
        nonlocal section
        section = (cid, title)

    section = None

    def put(actor, text, gap=0.87, r=None, tag="", focus=""):
        e = say(actor, text, track)
        e.update(section=section, gap=gap, tag=tag, refId=r["id"] if r else "", focus=focus)
        events.append(e)

    def pick(pool, k=0):
        if track in (*ADVANCED, *SECOND) or (track in CURRENT and n > 2):
            if pool is CALL:
                pool = QUICK
            elif pool is RESPOND:
                pool = REPLIES
            elif pool is SWAP:
                pool = SWITCH_SIDES
            elif pool is RECAP:
                pool = RECALL
        if track in CURRENT and n <= 2 and pool in (RESPOND, SWAP, RECAP):
            return local(track, pool[n - 1])
        return local(track, pool[(n + k) % len(pool)])

    def wait(t, mode="recall"):
        l = syllables(t)
        if mode == "echo":
            return min(8.8, 2.35 + 0.31 * l)
        return min(12.25, 4.15 + 0.35 * l + (0.7 if mode == "build" else 0))

    def ko(r, slow=False, echo=False, gap=1.0):
        put(
            r["voice"].upper() if slow else r["voice"],
            r["ko"],
            wait(r["ko"], "echo") if echo else gap,
            r,
            "!" if echo else "",
            r.get("word", "") if slow and not track.startswith("zh") else "",
        )

    def word(r, repeat=True):
        t = punct(r["word"])
        put(
            role_for_word(track, r["voice"]),
            t,
            wait(t, "echo") if repeat else 0.84,
            {"id": r["id"].replace("s", "w", 1) if r["id"] != "bridge" else "bridge-word"},
            "!" if repeat else "",
        )

    def gloss(r):
        put("mark", punct(r["gloss"]), 0.92)

    def mean(r):
        put("host", r["en"], 0.92, r)

    def recall(r, task=False, echo=False):
        put(
            "ask" if task else "host",
            r["prompt"] if task else r["en"],
            wait(r["ko"], "build" if task else "recall"),
            r,
            "?",
        )
        ko(r, echo=echo, gap=1.45)

    def conversation(rows):
        for i, r in enumerate(rows):
            gap = 0.46 if i % 2 == 0 else 0.66
            if track.startswith("zh"):
                # Let the learner parse the question before the answer arrives.
                gap = 0.76 if i % 2 == 0 else 0.94
                if syllables(r["ko"]) >= 8 or "？" in r["ko"]:
                    gap += 0.14
            ko(r, gap=gap if i < len(rows) - 1 else 1.84)

    def note(r, i):
        put("soft" if i % 2 == 0 else "aside", r["coach"], 1.15, r)

    def back(r, idx):
        put("cue", pick(CHAIN, idx))
        for ko_bit, en_bit in builds[r["id"]]:
            put("mark", punct(en_bit), 0.77)
            put(r["voice"].upper(), ko_bit, wait(ko_bit, "echo"), r, "!")
        put("cue", pick(MINI, idx))
        ko(r, True, True)

    allrows = [r for a in acts for r in a["rows"]]
    chapter("opening", acts[0]["title"])
    put("host", meta[2], 1.22)
    conversation(acts[0]["rows"])
    events[-1]["gap"] = 4.35
    put("soft", meta[3], 1.6)
    for j, a in enumerate(acts):
        rows = a["rows"]
        chapter("scene" + str(j), a["title"] if j else "Inside the exchange")
        put("host", a["scene"], 1.32)
        if j:
            conversation(rows)
        if j == 0 and (
            track not in (*ADVANCED, *CURRENT, *SECOND) or n == 1 or (track in CURRENT and n <= 3)
        ):
            put("soft", INTRO[min(n - 1, 4)] if n <= 5 else pick(INTRO[2:]), 1.18)
        for i, r in enumerate(rows):
            if i == 2:
                for k, line in enumerate(note_parts(a["note"])):
                    put("soft" if k == 0 else "host", line, 0.84 if k == 0 else 1.06)
            style = (i + j + n - 2) % 4
            if r["id"] in builds:
                ko(r, True)
                mean(r)
                word(r, False)
                gloss(r)
                note(r, i)
                back(r, j)
                ko(r, gap=1.44)
            elif style == 0:
                ko(r, True)
                mean(r)
                word(r, False)
                gloss(r)
                word(r)
                note(r, i)
                ko(r, True, True)
                ko(r, gap=1.4)
            elif style == 1:
                gloss(r)
                word(r)
                note(r, i)
                ko(r, True)
                mean(r)
                ko(r, echo=True)
            elif style == 2:
                ko(r)
                mean(r)
                note(r, i)
                gloss(r)
                word(r)
                ko(r, True, True)
                ko(r, gap=1.2)
            else:
                mean(r)
                ko(r, True, True)
                note(r, i)
                word(r, False)
                gloss(r)
                ko(r, echo=True)
            if i == 3 and extra >= 3 + j:
                put("cue", pick(PAIRS, j))
                conversation(rows[2:4])
        chapter("turn" + str(j), ["Your turn", "From memory", "The other side"][j])
        put("aside", a["tip"], 1.13)
        put("cue", pick(CALL, j), 1.14)
        # Retrieve from the scene in pairs. The first cue is situational,
        # not a translation of the line just heard.
        for pair in [[0, 2, 4], [2, 0, 4], [0, 4, 2]][(j + n) % 3]:
            for r in rows[pair : pair + 2]:
                recall(r, True)
        put("ask", a["check"], 1.0)
        conversation(rows)
        events[-1]["gap"] = 4.5
        put("soft", a["solution"], 1.55)
        if j == 0:
            chapter("return", "Another day")
            put("cue", pick(CALL if n == 1 and track in BEGINNER else REVIEW), 1.12)
            for r in reviews[:2]:
                recall(r, True)
        elif j == 1:
            chapter("bridge", "A change of plan")
            put("cue", pick(BRIDGE), 0.94)
            recall(bridge, True)
            put("soft", bridge["coach"], 1.08, bridge)
            ko(bridge, True, True)
            mean(bridge)
            ko(bridge, gap=1.6)
        else:
            chapter("distance", "A familiar voice")
            put("cue", pick(CALL if n < 4 and track in BEGINNER else REVIEW, 3))
            for r in reviews[2:]:
                recall(r, True)
        if extra >= 10 + j:
            put("cue", pick(SPOT, j), 1.22)
            for i in (2, 0, 4, 1, 5, 3):
                word(rows[i], False)
                events[-1]["gap"] = 3.4
                gloss(rows[i])
                ko(rows[i], gap=1.1)
        if extra >= 13 + j:
            put("cue", pick(CALL, j + 3))
            for i in [4, 0, 2]:
                recall(rows[i], True)
                events[-1]["gap"] = 0.86 if track.startswith("zh") else 0.55
                ko(rows[i + 1], gap=1.42)
        if extra >= 6 + j:
            put("cue", pick(CALL, j + 2))
            for r in rows[1::2]:
                recall(r)
    chapter("listen", "Take the replies")
    put("soft", pick(RESPOND), 1.32)
    for j, a in enumerate(acts):
        put("host", a["scene"], 1.1)
        for i, r in enumerate(a["rows"]):
            if i % 2 == 0:
                put(r["voice"], r["ko"], wait(a["rows"][i + 1]["ko"]), r, "?")
            else:
                ko(r, gap=1.48)
    if extra >= 1:
        chapter("switch", "Start the conversation")
        put("soft", pick(SWAP), 1.21)
        for j, a in enumerate(acts):
            put("cue", ROLE[j])
            for i, r in enumerate(a["rows"]):
                if i % 2 == 0:
                    recall(r)
                    events[-1]["gap"] = 0.86 if track.startswith("zh") else 0.55
                else:
                    ko(r, gap=1.36)
    chapter("recall", "Without a script")
    put("soft", pick(RECAP), 1.32)
    for i in [0, 7, 14, 3, 10, 17]:
        recall(allrows[i])
    for r in reviews[::2]:
        recall(r)
    recall(bridge)
    if extra >= 2:
        for i in [12, 2, 9, 15, 5, 6]:
            recall(allrows[i])
    put("cue", pick(FREE))
    put("soft", meta[4], 12.5, None, "?")
    chapter("closing", "Back to the beginning")
    put("cue", pick(HOME), 1.3)
    for a in acts[: 3 if extra >= 9 else 1]:
        conversation(a["rows"])
    events[-1]["gap"] = 2.25
    return events


if __name__ == "__main__":
    import sys

    tasks = {e["key"]: e for e in cues("--classic" in sys.argv)}
    file = WORK / "cues.json"
    file.with_suffix(".tmp").write_text(json.dumps(list(tasks.values()), ensure_ascii=False))
    file.with_suffix(".tmp").replace(file)
    print(len(tasks), "guide and review clips")
