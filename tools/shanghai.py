"""Record and screen Shanghai 2 without overwriting the Level 1 session.

Use the MLX environment for record and the assembly environment for pace.
A candidate's observed syllables, rhythm and silences help prioritise retakes.
The recogniser can confuse tone changes and unstressed syllables.
"""

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import time

from mandarin import WORK as ORIGINAL, jobs, count

STUDIO = ORIGINAL.parent / "shanghai2"
TAKES = STUDIO / "takes"


def write(path, data):
    temp = path.with_suffix(".part")
    temp.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    temp.replace(path)


def plan(numbers):
    items = jobs("zh2", numbers)
    for j in items:
        assert j["py"] and count(j["text"]), j
    return items


def review(j, path, recognizer):
    import numpy as np
    from scipy.signal import resample_poly
    from tone_check import analyze, waveform
    raw = path.read_bytes()
    rate, data = waveform(raw, path)
    assert rate == 24000
    scale = data.astype(np.float32)
    energy = np.sqrt(np.mean(scale[:len(scale)//240*240].reshape(-1,240)**2, axis=1))
    frames = np.flatnonzero(energy > max(30, energy.max() * .018))
    duration = (frames[-1] - frames[0] + 1) / 100
    gaps = [int(d)-1 for d in np.diff(frames) if d > 24]
    active = duration - sum((g-10)/100 for g in gaps)
    speed = count(j["text"]) / active
    x = resample_poly(scale, 16000, rate)
    x *= 32767 / np.abs(x).max()
    decoded = [recognizer.decode(x, 0)]
    if analyze(j, decoded)["severity"] >= 2:
        decoded.append(recognizer.decode(x, 2400))
    result = analyze(j, decoded)
    # Reject unnatural tails or rushed questions even if the words match.
    gap = max(gaps, default=0)/100
    long_tail = duration > count(j["text"]) * .51 + .9
    score = result["severity"] + max(0, speed-5.35) * 1.35 + max(0, gap-.45)*5
    if long_tail or speed < 1.45:
        score += 4
    return dict(result, score=round(float(score),3), rate=round(float(speed),2),
                gap=gap, seconds=round(float(duration),2),
                wav_sha256=hashlib.sha256(raw).hexdigest())


def record(numbers, retries):
    from record_mandarin import WEIGHTS, mx, load_model, run_batch
    from tone_check import Recognizer, parse
    for filename, sha in WEIGHTS.items():
        with (ORIGINAL / "qwen" / filename).open("rb") as f:
            if hashlib.file_digest(f, "sha256").hexdigest() != sha:
                raise ValueError(f"Unexpected model data in {filename}")
    mx.set_cache_limit(96 * 1024**2)
    recognizer = Recognizer(ORIGINAL.parent / "toneqa/model")
    model = load_model(ORIGINAL / "qwen")
    log = STUDIO / "decisions"
    for folder in (TAKES, log):
        folder.mkdir(parents=True, exist_ok=True)
    for n in numbers:
        items = plan([n])
        for j in items:
            if (STUDIO / "stop").exists():
                return
            if shutil.disk_usage(STUDIO).free < 1150 * 10**6:
                raise RuntimeError("Low storage, resume after freeing space")
            key = j["key"]
            path = TAKES / (key + ".wav")
            report = log / (key + ".json")
            parse(j["text"], j["py"])
            if path.exists() and report.exists():
                prior = json.loads(report.read_text())
                if (prior["selected"]["wav_sha256"] == hashlib.sha256(path.read_bytes()).hexdigest()
                        and prior["py"] == j["py"]):
                    continue
            original = ORIGINAL / "takes" / path.name
            attempts = []
            for attempt in range(retries+1):
                folder = STUDIO / f"try{attempt}"
                folder.mkdir(exist_ok=True)
                candidate = folder / path.name
                if original.exists():
                    candidate = original
                elif not candidate.exists():
                    run_batch(model, [j], folder, attempt)
                if not candidate.is_file():
                    continue
                info = review(j, candidate, recognizer)
                attempts.append(dict(info, source=candidate.parent.name))
                if original.exists() or info["score"] < 1.7:
                    break
            if not attempts:
                raise ValueError(f"No audio {j}")
            choice = min(attempts, key=lambda a: (a["score"], abs(a["rate"]-4.15)))
            source = original if original.exists() else STUDIO / choice["source"] / path.name
            tmp = path.with_suffix(".part")
            shutil.copyfile(source, tmp)
            tmp.replace(path)
            write(report, dict(selected=choice, py=j["py"], attempts=attempts))
            if choice["score"] >= 1.7:
                print("Check", j["refs"][0], j["text"], choice["issues"], choice["rate"], flush=True)
        print("Screened", n, time.strftime("%H:%M:%S"), flush=True)


def pace(numbers, partial=False):
    from pace_mandarin import prepare
    records = []
    for j in plan(numbers):
        row = prepare(j, takes=TAKES)
        if row is None and not partial:
            raise ValueError(f"Missing take {j}")
        if row is not None:
            records.append(row)
    print(len(records), "readings prepared", flush=True)
    if not partial:
        write(STUDIO / "rates.json", records)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=("record", "pace", "plan"))
    parser.add_argument("--lessons", type=int, nargs="+", choices=range(1,31))
    parser.add_argument("--retries", type=int, default=2)
    parser.add_argument("--partial", action="store_true")
    args = parser.parse_args()
    numbers = args.lessons or range(1,31)
    STUDIO.mkdir(exist_ok=True)
    if args.command == "record":
        record(numbers, args.retries)
    elif args.command == "pace":
        pace(numbers, args.partial)
    else:
        write(STUDIO / "jobs.json", plan(numbers))
