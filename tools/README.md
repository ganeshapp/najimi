# Course production

The Android app reads the checked-in `assets/course.json`. These tools are only needed to make **new recordings**.

## Writing a lesson

Each UTF-8 lesson file for Mandarin, Japanese, Spanish and Korean 2–5 in `course/` contains 25 pipe-separated rows. The first gives the title, outcome, opening listening question, answer and final invitation to improvise. Each of three scenes begins with a `#` row describing the situation, pattern, explanation, comprehension check, answer, speaking tip and two voices. Six turns follow each header.

A turn contains the line, translation, speaking prompt, focus expression, gloss and coaching note. Mandarin adds sentence and expression readings in tone-marked pinyin. Japanese has the same two fields in Hepburn rōmaji. The two `+` rows build a longer turn from its ending. The `@` row asks the learner to use an earlier idea in a changed situation. Negative source IDs point to a lesson in the preceding course in the same language. In metadata, `ko` is the line in the target language and `py` is its optional pronunciation guide. These field names preserve compatibility with the original recordings.

`parts.json` (Mandarin 1) and `{track}-parts.json` (other Mandarin and Japanese courses) contain the four shorter readings per lesson, ordered by sentence ID. Each `*-questions.json` supplies two authored interpretation questions per lesson. The first choice is the intended answer, and the catalogue builder shuffles them. Two other prompts invite a spoken answer before comparison. `ko1.json.gz` preserves the original thirty Korean lesson indexes and exercises.

## Recording locally

The reference environment is macOS on Apple silicon, Flutter 3.29.3, Python 3.9–3.12 with audioop, FFmpeg with AAC support and sherpa-onnx 2.0.1. The speech is synthetic. [Supertonic 3](https://huggingface.co/Supertone/supertonic-3) handles the English guide and Korean, Spanish and Japanese roles. The Japanese pronunciation overrides in `voices.py` can send kana to the model while preserving kanji on the page. The Shanghai recording steps are below.

- Unzip [Supertonic 3 int8](https://github.com/ganeshapp/teum-assets/releases/download/packs-v1/voice-supertonic3-v1.zip) into a local directory and point `SUPERTONIC` to it. ZIP SHA-256 is `cb1132151ae795e76cd3bb13f19bbb09dc05fe56815d8b75ac6297fd3bdb623b`.
- Set `NAJIMI_DART` to your Dart executable if your Flutter SDK isn’t in `~/development/flutter`. Set `SHERPA_LIB` to the directory holding the native library if needed. `NAJIMI_WORKERS` defaults to four.

Run from the project root. These commands target Spanish 1 and Japanese 1. For this batch only the Supertonic model is used. You can run the assembly step alongside the recording step by omitting `--once` and redirecting the recording log to `artifacts/record12.log`.

```sh
(cd tools && flutter pub get)
python3 tools/check_stories.py
python3 tools/script.py
python3 -u tools/voices.py > artifacts/record12.log 2>&1
python3 -u tools/batch.py --once
python3 tools/course.py
```

The guide changes from full instructions to short cues. Sentence models alternate natural and deliberate readings. Learners hear earlier material after 1, 3, 7, 14 and 25 lessons, with reviews crossing levels in every language. Timing comes from the actual takes. The director adds or drops whole optional exchanges, then adjusts the response pauses to reach 1,800 seconds.

The recording workers reuse complete takes. To rebuild a changed unit, run `python3 tools/voices.py ja1-05` and `python3 tools/pack.py ja1-05`. Rebuild any later units that reuse changed lines as well. The script checks for stale metadata when compiling a complete catalogue. The existing Mandarin and five Korean courses remain in the checked-in index. Their URLs, hashes, reference keys and bookmark revisions are preserved.

The catalogue stores the start time, speech end, role, reference ID and optional spoken text of each cue in a compact list. The Android app builds full caption maps for a lesson when first opened, resolving the chapter name and translation from the same notes used in Explore.

Each ZIP contains `lesson.m4a`, `reference.json` and individual `reference/*.m4a` files. The packer decodes all audio, checks the length of the recording and silence inside response windows, and compares the ZIP members, sizes and hashes against the index.

## Level 2 in Shanghai, Madrid and Tokyo

The 90 new lessons have their own IDs, course artwork, questions and reference lists. They use the same review intervals from the start, including the previous course when a review crosses the level boundary. A Japanese counter or name in `course/ja2-readings.json` may be pronounced using kana while its caption retains the original writing.

For Shanghai, use the voice and recogniser environment below. `artifacts/zh2` remains the original **second edition of Level 1**. `tools/shanghai.py` reads that model and can reuse matching original takes, but keeps all Level 2 decisions and recordings in `artifacts/shanghai2`. It compares pronunciation and speaking rate across candidates before preparing the three listening speeds. Review machine flags and listen for homographs and short, rushed answers. Spoken tone changes and unstressed syllables can confuse automatic transcription.

```sh
python3 tools/check_stories.py
python3 tools/test_mandarin.py
python3 tools/shanghai.py plan
"$studio/python" tools/shanghai.py record
"$studio/python" tools/tone_check.py --jobs artifacts/shanghai2/jobs.json --takes artifacts/shanghai2/takes --results artifacts/shanghai2/check --pitch
python3 tools/shanghai.py pace
for n in $(seq -w 1 30); do
  python3 tools/voices.py "ja2-$n" "es2-$n" "zh2-$n"
done
python3 tools/batch.py --second --once
python3 tools/course.py --second
```

Each pack also records the measured lengths and a fingerprint of the spoken lines, voice settings, pauses and reference takes in its local metadata. The index builder checks this fingerprint against the current script and checks the archive hash. The Shanghai 2 packer also saves raw take hashes when the studio takes are available. After replacing a take, run the pacing step again and rebuild every lesson using its key, including later reviews. It does not require retaining gigabytes of intermediate WAVs. The checked-in catalogue retains the original 240 lessons, including the first Shanghai course’s bookmark migration data.

After reviewing the lessons, `tools/publish.py upload --second` uploads only the new packs to a draft release. Run `tools/publish.py publish --second` after all 90 are present. `tools/publish.py verify --second` checks the public release and samples downloads without authentication.

## Shanghai Mandarin

The second edition uses the four preset voices in [Qwen3-TTS CustomVoice for MLX](https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-4bit/tree/f35faf19b0cc2160865af64ecf0f22f83d335135). The model and intermediate WAVs stay on the recording machine. The guide remains in English. English name spellings for synthesis and Mandarin homophone prompts never replace the written words or pinyin on the cards.

Use the regular Python environment for planning, pacing and assembly. Use a separate Python 3.13 environment on Apple silicon for recording. These commands run from the repository root.

```sh
python3 tools/check_stories.py
python3 tools/mandarin.py
python3.13 -m venv artifacts/zh2/.venv
studio=artifacts/zh2/.venv/bin
"$studio/pip" install mlx-audio==0.6.13 mlx==0.33.0 soundfile==0.14.0
"$studio/hf" download mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-4bit --revision f35faf19b0cc2160865af64ecf0f22f83d335135 --include '*.json' '*.txt' '*.safetensors' --local-dir artifacts/zh2/qwen
"$studio/python" tools/record_mandarin.py
```

The recorder resumes by speaker and line. It verifies both weight files locally. A later review uses the original speaker. For instance, the following records an alternative and then selects it. Listen before running the selection step. The first original is kept in `artifacts/zh2/original/`.

```sh
"$studio/python" tools/record_mandarin.py --attempt 3 --refs 19-s16
"$studio/python" tools/record_mandarin.py --attempt 3 --refs 19-s16 --select
```

Follow the model and dependency notes in [tone_check.py](tone_check.py) for a separate offline pronunciation check. Run `python tools/tone_check.py --pitch` in that environment. The recogniser compares syllables against the authored pinyin. Inspect `artifacts/toneqa/review.tsv` and pitch traces, and listen for clipped syllables, incorrect readings, neutral tones and conversational pacing. Spoken sandhi and colloquial variants can trigger false alarms. Some released lines use a trimmed excerpt from a longer take. A fresh synthetic run needs a fresh listening pass.

The pacing step derives the conversational and deliberate readings from the same take. It measures the speaking time without long pauses and slows fast lines while preserving pitch. Keep reviewed WAVs if further edits are likely.

```sh
python3 tools/pace_mandarin.py
python3 tools/voices.py zh1-{01..30}
python3 tools/pack.py zh1-{01..30}
python3 tools/course.py --mandarin
```

Use a shell with brace expansion for these commands. The regular recording worker fills in missing English cues after pacing. To reuse unchanged English narration from the first edition, save its original `assets/course.json` as `artifacts/zh2/v1.json` and run `python3 tools/restore_guide.py` before the voices step. It checks the old archives against the original catalogue, extracts only matching guide and prompt cues and records new lines with Supertonic. The Mandarin catalogue build preserves all other tracks. Its previous chapter times let the player migrate bookmarks.

## Releases

`tools/course.py` writes a small public index and a Markdown lesson list to `artifacts/public/`. Only those files belong on the lesson repository’s main branch. For a new edition choose a fresh GitHub release tag and revision so installed versions continue to work. The Shanghai second edition uses `shanghai-mandarin-1-v2` and revision 2. Never replace published downloads in place. With GitHub CLI access to the lesson repository, `python3 tools/publish.py upload` stages verified archives as a draft. `python3 tools/publish.py publish` checks the complete release, publishes it and fetches public samples without credentials. Use `verify` to repeat the remote checks.

The disposable `artifacts/` directory holds working audio and models. Keep the published lesson catalogue, authored sources and the app’s original signing key for later updates.
