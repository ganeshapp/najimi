"""Offline Mandarin recording review. Signals for listening, never a pass/fail oracle.

From najimi, run python tools/tone_check.py --partial while recording, then
python tools/tone_check.py when all takes exist. Reruns re-read the jobs and
reuse ASR results only for byte-identical WAVs. --jobs and --takes can also
point at a retake list and a separate folder of key.wav files. To review
specific tones in context, install praat-parselmouth and add --pitch.
The optional pitch.tsv shows the actual pitch in Hz every 30 ms. Dots
mark unvoiced frames. Brackets give the approximate CTC detection time
and are not syllable boundaries.

Requires numpy scipy onnxruntime kaldi-native-fbank pypinyin. Download only
the files below into artifacts/toneqa/model before running. No inference
service or network access is used.

  https://huggingface.co/robinsonphan/sensevoice-small-zh-pinyin-dual-ctc
  revision ea81ad8cd1ec56983565a09ad6ff72993dc84d26
  sensevoice_dual/outputs/sensevoice_dual_int8.onnx
  sensevoice_dual/data/vocab_pinyin.json
  https://huggingface.co/FunAudioLLM/SenseVoiceSmall
  revision 21d26ca904138df3c5b1f7585f6f0f47c457cc30
  am.mvn

This AISHELL-trained CTC model often gives dictionary tones for 一 and 不,
third-tone pairs and unstressed syllables. The review report marks those
separately. Compare recordings with the actual spoken forms by ear too.
"""

import argparse
import hashlib
import io
import itertools
import json
import re
import time
import unicodedata
from functools import lru_cache
from pathlib import Path

import kaldi_native_fbank as knf
import numpy as np
import onnxruntime as ort
from pypinyin import Style, pinyin
from scipy.io import wavfile
from scipy.signal import resample_poly

ort.disable_telemetry_events()
ROOT = Path(__file__).resolve().parent.parent / "artifacts"
MODEL = {
    "sensevoice_dual_int8.onnx": "ed3c7db2468b99fd3811578fff6000c990875c22b1e93abcd08f9c05bc61a93a",
    "vocab_pinyin.json": "8f9060fab8b31dec4920132d9d2aebde3fa77b4d6ff815ef2d1e59cf4b3d2ddf",
    "am.mvn": "29b3c740a2c0cfc6b308126d31d7f265fa2be74f3bb095cd2f143ea970896ae5",
}


def letters(s):
    marks = {"\u0304": "1", "\u0301": "2", "\u030c": "3", "\u0300": "4"}
    bases = []
    accents = []
    for c in unicodedata.normalize("NFD", s.lower()):
        if c in marks:
            accents[-1] = marks[c]
        elif c == "\u0308":
            bases[-1] = "v"
        elif "a" <= c <= "z":
            bases.append(c)
            accents.append("")
    return "".join(bases), accents


@lru_cache(None)
def syllables(c):
    if c == "嗯":
        return ["en", "ng", "n"]
    if c == "儿":
        return ["er", "r"]
    return pinyin(c, style=Style.NORMAL, heteronym=True)[0]


def parse(text, reading):
    chars = re.findall("[一-鿿]", text)
    s, accents = letters(reading)

    def match(i, p):
        if i == len(chars):
            return [] if p == len(s) else None
        for base in syllables(chars[i]):
            if s.startswith(base, p):
                end = p + len(base)
                t = "".join(accents[p:end]) or "5"
                if len(t) > 1:
                    continue
                rest = match(i + 1, end)
                if rest is not None:
                    return [base + t] + rest
        return None

    result = match(0, 0)
    if result is None:
        raise ValueError((text, reading))
    return result


class Recognizer:
    def __init__(self, model):
        for name, expected in MODEL.items():
            if hashlib.sha256((model / name).read_bytes()).hexdigest() != expected:
                raise ValueError(f"Unexpected model data in {name}")
        self.vocab = {
            v: k
            for k, v in json.loads((model / "vocab_pinyin.json").read_text()).items()
        }
        self.shift, self.scale = [
            np.fromstring(s.split("[")[1].split("]")[0], dtype=np.float32, sep=" ")
            for s in (model / "am.mvn").read_text().splitlines()
            if "LearnRateCoef" in s
        ]
        opts = ort.SessionOptions()
        opts.intra_op_num_threads = 1
        opts.inter_op_num_threads = 1
        self.engine = ort.InferenceSession(
            str(model / "sensevoice_dual_int8.onnx"),
            sess_options=opts,
            providers=["CPUExecutionProvider"],
        )

    def decode(self, samples, leading):
        # Kaldi Hamming log mel features, stacking 7 frames with stride 6.
        opts = knf.FbankOptions()
        opts.frame_opts.dither = 0.0
        opts.frame_opts.window_type = "hamming"
        opts.mel_opts.num_bins = 80
        f = knf.OnlineFbank(opts)
        f.accept_waveform(16000, np.pad(samples, (leading, 1600)).tolist())
        f.input_finished()
        frames = np.stack([f.get_frame(i) for i in range(f.num_frames_ready)])
        idx = (np.arange(0, len(frames), 6)[:, None] + np.arange(-3, 4)).clip(
            0, len(frames) - 1
        )
        features = (frames[idx].reshape(1, len(idx), 560) + self.shift) * self.scale
        out = self.engine.run(
            ["pinyin_log_probs"],
            {"feats": features, "feats_lens": np.array([len(idx)], dtype=np.int32)},
        )[0][:, 0]
        if not np.isfinite(out).all():
            raise ValueError("Non-finite model output")
        items = []
        for token, frames in itertools.groupby(
            range(len(out)), lambda i: out[i].argmax()
        ):
            if token:
                peak = max(frames, key=lambda i: out[i, token])
                items.append(
                    [
                        self.vocab[token],
                        round(float(np.exp(out[peak, token])), 3),
                        60 * peak - round(leading / 16),
                    ]
                )
        return items


def classify(text, expected, heard):
    if len(heard) != len(expected):
        return 3, [f"length {len(heard)}/{len(expected)}"]
    score = 0
    issues = []
    chars = re.findall("[一-鿿]", text)
    for i, (c, a, b) in enumerate(zip(chars, expected, heard)):
        if a == b:
            continue
        issue = f"{c} {a}>{b}"
        if a[:-1] != b[:-1]:
            weight = 3
        elif (
            (c == "一" and b == "yi1")
            or (c == "不" and b == "bu4")
            or (
                a[-1] == "3"
                and b[-1] == "2"
                and i + 1 < len(expected)
                and expected[i + 1][-1] == "3"
            )
        ):
            weight = 0
        elif "5" in (a[-1], b[-1]):
            weight = 1
        else:
            weight = 2
        issues.append((weight, issue))
        score = max(score, weight)
    return score, [msg for weight, msg in issues if weight == score]


def analyze(job, results):
    expected = parse(job["text"], job["py"])
    observations = [[x[0] for x in sequence] for sequence in results]
    checks = [classify(job["text"], expected, obs) for obs in observations]
    severity, flags = min(checks, key=lambda c: c[0])
    if len(checks) > 1 and severity == 0 and checks[0][0] > 1:
        severity = 1
    return dict(
        key=job["key"],
        lesson=job["lesson"],
        refs=job["refs"],
        speaker=job["speaker"],
        text=job["text"],
        expected=" ".join(expected),
        heard=[" ".join(x) for x in observations],
        severity=severity,
        issues=flags,
    )


def save(path, text):
    tmp = path.with_suffix(path.suffix + ".part")
    tmp.write_text(text)
    tmp.replace(path)


def waveform(raw, path):
    rate, samples = wavfile.read(io.BytesIO(raw))
    if samples.ndim != 1 or samples.dtype != np.int16 or not samples.any():
        raise ValueError(f"Expected audible mono 16-bit PCM in {path}")
    return rate, samples


def pitch_trace(raw, path, speaker, tokens):
    import parselmouth

    rate, samples = waveform(raw, path)
    sound = parselmouth.Sound(samples.astype(float) / 32768, sampling_frequency=rate)
    higher = speaker in {"vivian", "serena"}
    pitch = sound.to_pitch_ac(
        time_step=0.01,
        pitch_floor=125 if higher else 65,
        pitch_ceiling=490 if higher else 330,
        silence_threshold=0.1,
    )
    marks = {round(ms / 30): label for label, _, ms in tokens}
    cells = []
    for i, hz in enumerate(pitch.selected_array["frequency"][::3]):
        if i in marks:
            cells.append(f"[{marks[i]}]")
        cells.append(str(round(hz)) if hz else ".")
    return " ".join(cells)


def check(args, session=None):
    cache = args.results / "cache"
    cache.mkdir(parents=True, exist_ok=True)
    jobs = json.loads(args.jobs.read_text())
    rows = []
    traces = []
    missing = []
    for j in jobs:
        path = args.takes / (j["key"] + ".wav")
        if not path.is_file():
            missing.append(j["key"])
            continue
        raw = path.read_bytes()
        digest = hashlib.sha256(raw).hexdigest()
        saved = cache / ("asr1-" + digest + ".json")
        decoded = json.loads(saved.read_text()) if saved.is_file() else []
        if not decoded or (len(decoded) == 1 and analyze(j, decoded)["severity"] >= 2):
            if session is None:
                session = Recognizer(args.model)
            sr, signal = waveform(raw, path)
            x = resample_poly(signal.astype(np.float32), 16000, sr)
            x *= 32767 / np.abs(x).max()
            if not decoded:
                decoded.append(session.decode(x, 0))
            # Test uncertain readings twice at a different analysis frame offset.
            if analyze(j, decoded)["severity"] >= 2:
                decoded.append(session.decode(x, 2400))
            save(saved, json.dumps(decoded))
        rows.append(dict(analyze(j, decoded), wav_sha256=digest))
        if args.pitch:
            pitch_file = cache / f"pitch-{j['speaker']}-{digest}.txt"
            if not pitch_file.exists():
                save(pitch_file, pitch_trace(raw, path, j["speaker"], decoded[0]))
            traces.append(
                "\t".join([j["refs"][0], j["text"], j["py"], pitch_file.read_text()])
            )
    out = args.results
    if args.pitch:
        save(out / "pitch.tsv", "\n".join(traces) + "\n")
    save(
        out / "screen.json",
        json.dumps(dict(missing=missing, clips=rows), ensure_ascii=False, indent=2),
    )
    review = [
        "\t".join(
            [
                str(r["severity"]),
                r["refs"][0],
                r["text"],
                r["expected"],
                " / ".join(r["heard"]),
                " ".join(r["issues"]),
                r["key"],
            ]
        )
        for r in rows
        if r["severity"] >= 2
    ]
    save(out / "review.tsv", "\n".join(review) + "\n")
    print(
        len(rows),
        "checked,",
        len(missing),
        "pending,",
        len(review),
        "priority reviews",
        flush=True,
    )
    if missing and not (args.partial or args.watch):
        raise SystemExit("Incomplete WAV set")
    return session, missing


if __name__ == "__main__":
    p = argparse.ArgumentParser(
        description="Compare spoken syllables against authored pinyin."
    )
    p.add_argument(
        "--pitch",
        action="store_true",
        help="Include a time-sampled pitch trace in pitch.tsv.",
    )
    p.add_argument("--jobs", type=Path, default=ROOT / "zh2/jobs.json")
    p.add_argument("--takes", type=Path, default=ROOT / "zh2/takes")
    p.add_argument("--model", type=Path, default=ROOT / "toneqa/model")
    p.add_argument("--results", type=Path, default=ROOT / "toneqa")
    p.add_argument(
        "--partial", action="store_true", help="Report missing files without failing."
    )
    p.add_argument(
        "--watch",
        action="store_true",
        help="Update partial results every 30 seconds until the set is complete.",
    )
    args = p.parse_args()
    session = None
    while True:
        session, missing = check(args, session)
        if not args.watch or not missing:
            break
        time.sleep(30)
