# Course production

The Android app reads the checked-in `assets/course.json`. These tools are only needed to make **new recordings**.

## Writing a lesson

Each UTF-8 lesson file in `course/es1`, `course/ja1`, `course/zh1` or `course/ko2` through `course/ko5` contains 25 pipe-separated rows. The first gives the title, outcome, opening listening question, answer and final invitation to improvise. Each of three scenes begins with a `#` row describing the situation, pattern, explanation, comprehension check, answer, speaking tip and two voices. Six turns follow each header.

A turn contains the line, translation, speaking prompt, focus expression, gloss and coaching note. Mandarin adds sentence and expression readings in tone-marked pinyin. Japanese has the same two fields in Hepburn rōmaji. The two `+` rows build a longer turn from its ending. The `@` row asks the learner to use an earlier idea in a changed situation. Negative source IDs point to a lesson in the preceding Korean course. In metadata, `ko` is the line in the target language and `py` is its optional pronunciation guide. These field names preserve compatibility with the original recordings.

`parts.json` and `ja1-parts.json` contain the four shorter readings per lesson for Mandarin and Japanese respectively, ordered by sentence ID. Each `*-questions.json` supplies two authored interpretation questions per lesson. The first choice is the intended answer, and the catalogue builder shuffles them. Two other prompts invite a spoken answer before comparison. `ko1.json.gz` preserves the original thirty Korean lesson indexes and exercises.

## Recording locally

The reference environment is macOS on Apple silicon, Flutter 3.29.3, Python 3.9–3.12 with audioop, FFmpeg with AAC support and sherpa-onnx 2.0.1. The speech is synthetic. [Supertonic 3](https://huggingface.co/Supertone/supertonic-3) handles the English guide and Korean, Spanish and Japanese roles. The Japanese pronunciation overrides in `voices.py` can send kana to the model while preserving kanji on the page. Kokoro v1.1 handles Mandarin.

- Unzip [Supertonic 3 int8](https://github.com/ganeshapp/teum-assets/releases/download/packs-v1/voice-supertonic3-v1.zip) into a local directory and point `SUPERTONIC` to it. ZIP SHA-256 is `cb1132151ae795e76cd3bb13f19bbb09dc05fe56815d8b75ac6297fd3bdb623b`.
- Extract [Kokoro int8 multilingual v1.1](https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-int8-multi-lang-v1_1.tar.bz2) into `artifacts/` or set `KOKORO` to the model directory. Archive SHA-256 is `6ea79a9e7384721688b715d0fd4075a057559ca98e82b17760ead993918c777c`. Both model distributions include their terms.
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

The guide changes from full instructions to short cues. Sentence models alternate natural and deliberate readings. Learners hear earlier material after 1, 3, 7, 14 and 25 lessons, with Korean reviews crossing levels. Timing comes from the actual takes. The director adds or drops whole optional exchanges, then adjusts the response pauses to reach 1,800 seconds.

The recording workers reuse complete takes. To rebuild a changed unit, run `python3 tools/voices.py ja1-05` and `python3 tools/pack.py ja1-05`. Rebuild any later units that reuse changed lines as well. The script checks for stale metadata when compiling a complete catalogue. The existing Mandarin and five Korean courses remain in the checked-in index. Their URLs, hashes, reference keys and bookmark revisions are preserved. To regenerate a first-edition lesson for local comparison, use `python3 tools/script.py --classic` and pass its lesson ID explicitly to the voices and pack scripts, along with any earlier units used in reviews. Restore the current cue list with `python3 tools/script.py`.

The catalogue stores the start time, speech end, role, reference ID and optional spoken text of each cue in a compact list. The Android app builds full caption maps for a lesson when first opened, resolving the chapter name and translation from the same notes used in Explore.

Each ZIP contains `lesson.m4a`, `reference.json` and individual `reference/*.m4a` files. The packer decodes all audio, checks the length of the recording and silence inside response windows, and compares the ZIP members, sizes and hashes against the index.

## Releases

`tools/course.py` writes a small public index and a Markdown lesson list to `artifacts/public/`. Only those files belong on the lesson repository’s main branch. For a new edition choose a fresh GitHub release tag and revision so installed versions continue to work. The current tag is `spanish-japanese-1-v1`. Never replace published downloads in place. With GitHub CLI access to the lesson repository, `python3 tools/publish.py upload` stages verified archives as a draft. `python3 tools/publish.py publish` checks the complete release, publishes it and fetches public samples without credentials. Use `verify` to repeat the remote checks.

The disposable `artifacts/` directory holds working audio and models. Keep the published lesson catalogue, authored sources and the app’s original signing key for later updates.
