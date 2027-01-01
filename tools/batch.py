"""Assemble only complete units while the next lesson is being recorded."""

import json, sys, time, traceback
from voices import ADVANCED, CURRENT, SECOND, READINGS, reading_file, path, CLIPS, WORK, inventory
from pack import PACKS, pack
from script import compose


def ready(t, n):
    if not path(t, n).exists() or (t not in SECOND and not (WORK / "cues.json").exists()):
        return False
    if t in ADVANCED and not path(f"ko{int(t[-1])-1}", 30).exists():
        return False
    if t in (*CURRENT, *SECOND):
        if any(n > lag and not path(t, n - lag).exists() for lag in (1, 3, 7, 14, 25)):
            return False
        if t in READINGS:
            parts = WORK.parent / "course" / reading_file(t)
            if not parts.exists() or f"{n:02}" not in json.loads(parts.read_text()):
                return False
    return all(
        (CLIPS / (e["key"] + ".wav")).exists()
        for events in (inventory(t, n), compose(t, n, 15))
        for e in events
    )


def main():
    failed = set()
    second = "--second" in sys.argv
    tracks = SECOND if second else CURRENT
    while True:
        pending = []
        for n in range(1, 31):
            for t in tracks:
                key = f"{t}-{n:02}"
                if key in failed or (
                    (PACKS / (key + ".json")).exists() and (PACKS / (key + "-r1.zip")).exists()
                ):
                    continue
                try:
                    if ready(t, n):
                        pack(t, n)
                    else:
                        pending.append(key)
                except Exception:
                    traceback.print_exc()
                    failed.add(key)
        if (
            not pending
            or "--once" in sys.argv
            or not second and (WORK / "record12.log").exists()
            and "DONE, failed:" in (WORK / "record12.log").read_text()
        ):
            break
        time.sleep(20)
    print("Failed", sorted(failed), "pending", pending, flush=True)


if __name__ == "__main__":
    main()
