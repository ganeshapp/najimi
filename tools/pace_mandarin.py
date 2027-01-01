"""Prepare cast B for conversation and deliberate practice, retaining pitch."""

import argparse, json, subprocess, wave, audioop
from mandarin import WORK, count

RATE = 24000
OUT = WORK.parent / "clips"


def read(path):
    with wave.open(str(path)) as f:
        assert (f.getnchannels(), f.getframerate(), f.getsampwidth()) == (1, RATE, 2)
        return f.readframes(f.getnframes())


def analyze(d):
    hop = RATE // 100 * 2
    rms = [audioop.rms(d[i : i + hop], 2) for i in range(0, len(d), hop)]
    peak = max(rms)
    if peak < 240:
        raise ValueError("silent take")
    voiced = [i for i, x in enumerate(rms) if x > max(30, peak * 0.018)]
    gaps = [(a + 1, b) for a, b in zip(voiced, voiced[1:]) if b - a > 23]
    # Avoid counting a pause as extra pronunciation time.
    start, end = voiced[0], voiced[-1] + 1
    span = (end - start) * 0.01
    sounding = span - sum((b - a - 10) * 0.01 for a, b in gaps)
    return start, end, span, sounding, gaps


def adjusted(d, tempo):
    if tempo >= 0.996:
        return d
    # Guard consonants and tones at the edges of the time-domain processing window.
    pad = bytes(RATE // 2)
    x = subprocess.check_output(
        [
            "ffmpeg",
            "-nostdin",
            "-loglevel",
            "error",
            "-f",
            "s16le",
            "-ar",
            str(RATE),
            "-ac",
            "1",
            "-i",
            "pipe:0",
            "-af",
            f"atempo={tempo:.4f}",
            "-f",
            "s16le",
            "pipe:1",
        ],
        input=pad + d + pad,
    )
    a, b, *_ = analyze(x)
    return x[max(a - 9, 0) * 480 : (b + 13) * 480]


def tempo_for(n, sounding, kind):
    # A short reply still needs a landing, particularly the last falling tone.
    target = {
        "dialogue": 0.243 * n + 0.089,
        "study": 0.289 * n + 0.14,
        "word": 0.314 * n + 0.1,
    }[kind]
    # Avoid stretching an already considered delivery. A second, slightly
    # more deliberate model comes from the approved line, never a fresh guess.
    slow = kind != "dialogue"
    tempo = max(0.78 if slow else 0.84, min(0.945 if slow else 1.0, sounding / target))
    # Very short questions can pack six or seven syllables into a second.
    # Ease those further without dragging an already relaxed performance.
    ceiling = {"dialogue": 4.32, "study": 3.70, "word": 3.58}[kind]
    return max(0.615 if slow else 0.68, min(tempo, sounding * ceiling / n))


def pace(d, text, kind):
    tempo = tempo_for(count(text), analyze(d)[3], kind)
    return adjusted(d, tempo), tempo


def save(path, x):
    temp = path.with_suffix(".tmp")
    with wave.open(str(temp), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes(bytes(2 * round(RATE * 0.55)) + x + bytes(2 * round(RATE * 0.18)))
    temp.replace(path)


def prepare(job, force=False, takes=WORK / "takes"):
    src = takes / (job["key"] + ".wav")
    if not src.exists():
        return None
    pcm = read(src)
    a, b, span, voiced, gaps = analyze(pcm)
    n = count(job["text"])
    record = dict(
        job,
        seconds=round(span, 2),
        active=round(voiced, 2),
        rate=round(n / voiced, 2),
        gap=max([b - a for a, b in gaps] or [0]) * 0.01,
    )
    for kind in job["targets"]:
        file = OUT / (job["key"] + "-" + kind + ".wav")
        if force or not file.exists() or file.stat().st_mtime_ns < src.stat().st_mtime_ns:
            data, tempo = pace(pcm, job["text"], kind)
            save(file, data)
        else:
            data = read(file)
        dur = analyze(data)[3]
        record[kind] = round(n / dur, 2)
    return record


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--lessons", nargs="+", type=int)
    args = parser.parse_args()
    OUT.mkdir(exist_ok=True)
    jobs = json.loads((WORK / "jobs.json").read_text())
    reports = []
    for j in jobs:
        if args.lessons and j["lesson"] not in args.lessons:
            continue
        row = prepare(j, args.force)
        if row:
            reports.append(row)
    if not args.lessons:
        (WORK / "rates.json").write_text(json.dumps(reports, ensure_ascii=False))
    print(len(reports), "readings processed")
