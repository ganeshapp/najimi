# Pictures

Explore opens the book for the active language. All five Korean levels share one book. Switch to Pictures to browse, search, explore a scene or start a round. Everything ships in the Android app. Pictures uses no network, speech service or lesson archive.

## Editorial format

[The index](../course/pictures/subjects.txt) defines a stable topic ID, a title, an English grouping and the English concepts in illustration order. Keep the topic ID and concept spelling stable since picture bookmarks and practice use both, along with the language code. When renaming a concept, migrate its saved key first.

The [Korean index](../course/pictures/subjects-ko.txt) adds 44 collections of 16 entries to the shared book. Its topic IDs start with `k-`. A Korean book has 1,000 distinct illustrated meanings, including the separate meanings of 배, 눈 and 다리. Each of the 63 topics includes a usage note and five sentence swaps. The other three languages load only the shared index and their own language files.

Each language file has one block per topic. A header starting with `#` contains the ID, local title and a short note on using the words. Each line below it supplies one headword and one example. Fields are separated by a vertical bar.

| Language | Fields in order |
|---|---|
| Korean | Word, sentence, English meaning of the sentence, romanized word |
| Spanish | Word with article where appropriate, sentence, English meaning |
| Mandarin | Word, pinyin, sentence, sentence pinyin, English meaning |
| Japanese | Word, rōmaji, sentence, sentence rōmaji, English meaning, kana |

Use an everyday example that makes sense in the learner's city. Prefer a small change to a familiar pattern, a request or a reply. Keep notes concrete enough to try in conversation. A given word can have several meanings across topics. Preserve each picture separately and avoid ambiguous options in Find it.

Each language also has a `frames-xx.txt` file. Each topic has a short action title, an English tip and five complete sentences using the same structure. An option gives the English concept, the local sentence, the English translation and, in Mandarin and Japanese, the reading. Review all five sentences together. The learner should be able to see what stays the same and what has to move or change.

## Artwork and testing

The built-in image generation tool produced the original [illustrations](../assets/pictures/). [The complete prompt set](picture-prompts.txt) records the briefs. Each of the 64 square sheets contains 16 illustrations in reading order. The first two rows of local1 are the Korean menu and the last two are the Shanghai menu. The same arrangement in local2 holds Tokyo and Madrid. Four portrait diptychs contain the eight shared scenes. Three more add six scenes for Korean.

The additional Korean illustrations use `cwebp -q 79 -m 6 -sharp_yuv` with `-resize 1032 1032` for sheets or `-resize 960 1440` for scenes. The first 20 sheets and four shared diptychs use quality 85 at their original resolution.

After changing artwork, inspect each image on its own. Adjust the cuts in [picture_scenes.dart](../lib/picture_scenes.dart) if the art drifts. Position scene markers on a 360 by 270 coordinate grid per panel. Each marker links to a unique English concept in the book, including details that live in a different topic.

Run `flutter test --concurrency=1` for vocabulary, assets, search, review order, interactions and regressions. On Android, check the dictionary without a connection, swipe between words, try hidden labels and restart to check saved items. The existing catalogue and media service remain independent.
