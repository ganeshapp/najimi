"""Assemble only complete units while the next lesson is being recorded."""

import sys, time, traceback
from voices import ADVANCED, path, CLIPS, WORK, inventory
from pack import PACKS, pack
from script import compose


def ready(t, n):
    if not path(t, n).exists() or not (WORK / "cues.json").exists():
        return False
    if t in ADVANCED and not path(f"ko{int(t[-1])-1}", 30).exists():
        return False
    return all(
        (CLIPS / (e["key"] + ".wav")).exists()
        for events in (inventory(t, n), compose(t, n, 15))
        for e in events
    )


def main():
    failed = set()
    while True:
        pending = []
        for n in range(1, 31):
            for t in ADVANCED:
                key = f"{t}-{n:02}"
                if key in failed or (PACKS / (key + ".json")).exists():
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
            or (WORK / "record.log").exists()
            and "DONE, failed:" in (WORK / "record.log").read_text()
        ):
            break
        time.sleep(15)
    print("Failed", sorted(failed), "pending", pending, flush=True)


if __name__ == "__main__":
    main()
