"""Create, validate and stage one archive at a time, without publishing."""

import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile
import time
from voices import WORK, ADVANCED, CURRENT, SECOND
from catalog import info
from master import direct, assemble, reference, mix, FF, GOAL, RATE, take, frames
import audioop

TAGS = {
    "zh1": "shanghai-mandarin-1-v2",
    **{k: "tokyo-shanghai-madrid-2-v1" for k in SECOND},
    **{k: "spanish-japanese-1-v1" for k in CURRENT},
    **{k: "korean-3-5-v1" for k in ADVANCED},
}


def revision(track):
    return 2 if track == "zh1" else 1


def archive_name(lid):
    return f"{lid}-r{revision(lid.split('-')[0])}.zip"


URL = "https://github.com/ganeshapp/najimi-assets/releases/download/"
PACKS = WORK / "packs"


def read(file):
    return json.loads(file.read_text())


def dump(data):
    return (json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n").encode()


def write(file, data):
    tmp = file.with_suffix(".tmp")
    tmp.write_bytes(dump(data))
    tmp.replace(file)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def check_audio(file):
    # Decode the entire track (including every reference clip). Use decoded
    # sample counts so that chapters cannot inflate the reported duration.
    data = subprocess.check_output(
        FF
        + [
            "-i",
            str(file),
            "-map",
            "0:a:0",
            "-ar",
            str(RATE),
            "-ac",
            "1",
            "-f",
            "s16le",
            "pipe:1",
        ]
    )
    if file.name == "lesson.m4a":
        assert abs(len(data) // 2 - GOAL) <= RATE / 20, (file, len(data) // 2)
    else:
        assert len(data) > RATE * 1.5, (file, len(data))
    return data


def validate_archive(pack, archive):
    assert pack["downloadBytes"] == archive.stat().st_size
    assert pack["sha256"] == sha(archive.read_bytes())
    with zipfile.ZipFile(archive) as z:
        assert len(z.namelist()) == len(pack["files"])
        assert {i.filename: i.file_size for i in z.infolist()} == pack["files"]
        assert {s: sha(z.read(s)) for s in z.namelist()} == pack["fileSha256"]
        c = pack["course"]
        assert json.loads(z.read("reference.json")) == {
            k: v for k, v in c.items() if k != "timeline"
        }
        assert {r["audio"] for r in c["references"]} == set(z.namelist()) - {
            "lesson.m4a",
            "reference.json",
        }


def source_hashes(track, n):
    # A Shanghai retake keeps the same voice/text key. Compare the raw audio
    # as well so a changed line also invalidates every subsequent review.
    if track != "zh2":
        return {}
    from shanghai import TAKES, plan

    if not TAKES.exists():
        return {}
    return {
        j["key"]: sha((TAKES / (j["key"] + ".wav")).read_bytes())
        for j in plan([n])
    }


def pack(track, n):
    frames.cache_clear()
    take.cache_clear()
    sources = source_hashes(track, n)
    lid = f"{track}-{n:02}"
    archive = PACKS / archive_name(lid)
    with tempfile.TemporaryDirectory(dir=WORK, prefix=lid + "-") as tmp:
        folder = Path(tmp)
        (folder / "reference").mkdir()
        ev, report = direct(track, n)
        outline, course, audio = info(track, n, ev)
        assemble(n, outline["title"], ev, folder)
        pcm = check_audio(folder / "lesson.m4a")
        for e in ev:
            assert audioop.max(pcm[e["start"] * 2 : e["end"] * 2], 2) > 300, e
            if e["tag"]:
                i = 2 * (e["end"] + RATE // 4)
                j = 2 * (e["end"] + e["pause"] - RATE // 4)
                assert audioop.rms(pcm[i:j], 2) < 32, e
        del pcm
        for ref in course["references"]:
            src = audio[ref["id"]]
            dest = folder / ref["audio"]
            reference(mix(src), dest)
            assert audioop.max(check_audio(dest), 2) > 300
        write(folder / "reference.json", {k: v for k, v in course.items() if k != "timeline"})
        files = {
            str(f.relative_to(folder)): f.stat().st_size
            for f in sorted(folder.rglob("*"))
            if f.is_file()
        }
        hashes = {k: sha((folder / k).read_bytes()) for k in files}
        temp = archive.with_suffix(".tmp")
        with zipfile.ZipFile(temp, "w") as z:
            for name in files:
                f = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
                f.compress_type = zipfile.ZIP_DEFLATED
                z.writestr(f, (folder / name).read_bytes(), compresslevel=2)
        p = dict(
            id=lid,
            revision=revision(track),
            kind="course",
            title=outline["title"],
            description=outline["outcome"],
            url=URL + TAGS.get(track, "najimi-v1") + "/" + archive.name,
            sha256=sha(temp.read_bytes()),
            downloadBytes=temp.stat().st_size,
            installedBytes=sum(files.values()),
            files=files,
            fileSha256=hashes,
            lessons=[],
            course=course,
        )
        validate_archive(p, temp)
        unit = dict(outline=outline, pack=p, timing=report)
        # Preserve the exact performance even after large scratch takes are cleared.
        # A change of voice, timing or spoken lines invalidates this fingerprint.
        unit["frames"] = {e["key"]: e["end"] - e["start"] for e in ev}
        unit["performance"] = sha(dump([ev, audio]))
        if sources:
            assert sources == source_hashes(track, n), "Recording changed during mix " + lid
            unit["sourceHashes"] = sources
        temp.replace(archive)
        write(PACKS / (lid + ".json"), unit)
        print(
            lid, "verified", p["downloadBytes"], report, time.strftime("%H:%M:%S"), flush=True
        )
    take.cache_clear()


if __name__ == "__main__":
    for key in sys.argv[1:]:
        track, n = key.split("-")
        pack(track, int(n))
