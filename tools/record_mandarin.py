"""Offline, resumable Mandarin recording. Only evaluated takes go to the mixer."""

from pathlib import Path
import argparse, hashlib, json, os, time, shutil
from mandarin import WORK, count

os.environ.update(HF_HOME=str(WORK / "hf"), HF_HUB_OFFLINE="1", TOKENIZERS_PARALLELISM="false")
import mlx.core as mx
import numpy as np
import soundfile as sf
from mlx_audio.tts.utils import load_model

WEIGHTS = {
    "model.safetensors": "45a5b5ccd3cc473b9d3890ea922937036b56b948e8bd8c678e725329abdd1d00",
    "speech_tokenizer/model.safetensors": "836b7b357f5ea43e889936a3709af68dfe3751881acefe4ecf0dbd30ba571258",
}


# Distinguish homographs that carry quite different meanings in the story.
def spoken(text):
    for a, b in (
        ("弄堂", "哢堂"),
        ("照片", "照骗"),
        ("落在", "辣在"),
        ("喂，", "唯，"),
        ("看能不能放下画桌", "看，能不能放下画桌"),
        ("放得下我就租", "放得下，我就租"),
    ):
        text = text.replace(a, b)
    return text


DIRECTION = [
    "语气平和，清晰自然，标准普通话。",
    "用标准的普通话，自然清楚地说，音量适中。",
    "语气温和，放松自然，像平时和同事说话一样。用标准普通话。",
    "用标准普通话，亲切清楚地说，像一位有耐心的老师。",
]


def direction(job, attempt):
    if job.get("instruction"):
        return job["instruction"]
    if "dialogue" not in job["targets"] and not attempt:
        return "语气平和，清晰自然，标准普通话。"
    return DIRECTION[attempt % len(DIRECTION)]


def run_batch(model, group, directory, attempt):
    prompts = [j.get("spoken") or spoken(j["text"]) for j in group]
    ins = [direction(j, attempt) for j in group]
    actors = [j["speaker"] for j in group]
    seed = int(
        hashlib.sha256(("|".join(j["key"] for j in group) + str(attempt)).encode()).hexdigest()[
            :8
        ],
        16,
    )
    mx.random.seed(seed)
    opts = dict(
        temperature=0.47 if attempt == 0 else 0.57,
        top_k=32,
        top_p=0.93,
        repetition_penalty=1.05,
        max_tokens=round(12.5 * (max(count(t) for t in prompts) * 0.51 + 1.7)),
    )
    begin = time.time()
    if len(group) == 1:
        results = model.generate_custom_voice(
            text=prompts[0], speaker=actors[0], instruct=ins[0], language="chinese", **opts
        )
    else:
        results = model.batch_generate(
            texts=prompts, voices=actors, instructs=ins, lang_code="chinese", **opts
        )
    seen = set()
    for row in results:
        idx = getattr(row, "sequence_idx", 0)
        j = group[idx]
        assert idx not in seen and row.sample_rate == 24000
        seen.add(idx)
        wave = np.asarray(row.audio).ravel()
        if not wave.size or not np.isfinite(wave).all() or abs(wave).max() < 0.001:
            print("Missing", j["key"], flush=True)
            continue
        dest = directory / (j["key"] + ".wav")
        tmp = dest.with_suffix(".tmp.wav")
        sf.write(tmp, wave / max(1.0, abs(wave).max() / 0.96), 24000, subtype="PCM_16")
        tmp.replace(dest)
        print(
            j["refs"][0],
            j["speaker"],
            prompts[idx],
            round(len(wave) / 24000, 2),
            seed,
            idx,
            flush=True,
        )
    print(
        "Group",
        len(group),
        round(time.time() - begin, 2),
        time.strftime("%H:%M:%S"),
        flush=True,
    )
    mx.clear_cache()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--jobs", type=Path, default=WORK / "jobs.json")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--attempt", type=int, default=0)
    parser.add_argument("--lessons", nargs="+", type=int, choices=range(1, 31))
    parser.add_argument("--refs", nargs="+", help="Specific job references, e.g. 19-s16 19-w16")
    parser.add_argument(
        "--select",
        action="store_true",
        help="Copy the reviewed alternates into the main session",
    )

    args = parser.parse_args()
    if args.attempt < 0:
        parser.error("Attempt must be nonnegative")
    out = args.output or (WORK / f"v{args.attempt}" if args.attempt else WORK / "takes")

    out.mkdir(exist_ok=True, parents=True)
    jobs = json.loads(args.jobs.read_text())
    if args.lessons:
        jobs = [j for j in jobs if j["lesson"] in args.lessons]
    if args.refs:
        missing = set(args.refs).difference(r for j in jobs for r in j["refs"])
        if missing:
            parser.error(f"Unknown references: {sorted(missing)}")
        jobs = [j for j in jobs if set(j["refs"]).intersection(args.refs)]
    if args.select:
        if not args.refs or out.resolve() == (WORK / "takes").resolve():
            parser.error("Select specific reviews with --refs and --attempt or --output")
        source = [out / (j["key"] + ".wav") for j in jobs]
        for file in source:
            info = sf.info(file)
            if info.samplerate != 24000 or info.channels != 1 or not info.frames:
                raise ValueError(f"Bad take: {file}")
        for file in source:
            dest = WORK / "takes" / file.name
            if not dest.is_file():
                raise ValueError(f"Missing original: {dest}")
            backup = WORK / "original" / file.name
            backup.parent.mkdir(exist_ok=True)
            if not backup.exists():
                shutil.copyfile(dest, backup)
            tmp = dest.with_suffix(".tmp.wav")
            shutil.copyfile(file, tmp)
            tmp.replace(dest)
        print("Selected", len(source), "takes. Re-run tone_check.py and pace_mandarin.py.")
        return
    for filename, sha in WEIGHTS.items():
        with open(WORK / "qwen" / filename, "rb") as f:
            if hashlib.file_digest(f, "sha256").hexdigest() != sha:
                raise ValueError(f"Unexpected model data in {filename}")
    mx.set_cache_limit(128 * 1024**2)
    model = load_model(WORK / "qwen")
    for j in jobs:
        if not (out / (j["key"] + ".wav")).exists():
            run_batch(model, [j], out, args.attempt)
    print("Finished", flush=True)


if __name__ == "__main__":
    main()
