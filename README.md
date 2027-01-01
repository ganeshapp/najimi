# najimi.

*A little more at home, every day.*

Learn Mandarin, Spanish, Japanese and Korean through conversations with the same people over time. Follow a commute, make a plan, change it, and get to know a neighbourhood well enough that “the usual place” means something.

[Install the Android app](https://github.com/ganeshapp/najimi/releases/latest) · [Browse all 330 lessons](https://github.com/ganeshapp/najimi-assets)

## Eleven courses

| Course | First meeting | Where it goes |
| --- | --- | --- |
| Shanghai · Mandarin 1 | Introduce yourself by the office window near Jing’an Temple. | Get around Changning, share a meal, handle a move and welcome the next neighbour. |
| Shanghai · Mandarin 2 | Meet Xiao Gu under the bakery awning. | Design a neighbourhood map, ask to use a photograph and negotiate a change of plans. |
| Madrid · Spanish 1 | Meet Vera at the front door in Delicias. | Navigate the Metro, make friends, plan a surprise and show a newcomer the neighbourhood. |
| Madrid · Spanish 2 | Join the regulars on the green bench in Delicias. | Swap shifts, settle shared bills and get a neighbourhood story on the radio. |
| Tokyo · Japanese 1 | Meet Ken by the lift in Kōenji. | Take a local train, return a borrowed umbrella and put on a small exhibition at a record shop. |
| Tokyo · Japanese 2 | Catch the last song at the exhibition in Kōenji. | Deal with a lost card, navigate a salon appointment and bring friends and neighbours together for supper. |
| Seoul · Korean 1 | Order coffee for two. | Find a home, make plans and organise a farewell for Jisoo. |
| Busan · Korean 2 | Jisoo calls after her move. | Pass on news, read the mood, soften a refusal and plan a visit. |
| Busan · Korean 3 | Sora comes to visit with the map Minsu brought home. | Sort out a delivery, join a game, get to know neighbours and organise a photo walk. |
| Jeonju · Korean 4 | Sora’s aunt shows Jisoo around her guesthouse. | Interpret a hesitant answer, negotiate a change, untangle crossed messages and help guests feel at home. |
| Seoul · Korean 5 | Minsu is waiting at the station with an umbrella Jisoo left behind. | Pick up on teasing, repair a misunderstanding, tell stories together and welcome a newcomer. |

Each course contains thirty 30-minute lessons. That’s 165 hours across the library. **Today** opens in Shanghai on first use. Tap the language at the top to switch courses. Your place in each one stays on this phone. The course menu groups levels by language. At the end of a course you can jump to the next level when one is available. You can also start at any level from the course menu.

- **Listen** to a whole exchange, learn it in pieces, then speak in the pauses before the other person answers. Earlier phrases return in later lessons, even across level changes. Each new course picks up a thread from the one before.
- **Take a role** for just the conversational practice or choose **Review** to answer from memory. All three modes have their own bookmarks. The player resumes with a two-second lead-in.
- **Explore** sentences, words and grammar without downloading audio. Search in English or the local script. Type Spanish without accents, use Mandarin pinyin with or without tones, or enter Japanese rōmaji with or without macrons. Choose **All levels** to search across courses in the same language. Tap a line for its notes, related clips and recording position.
- **Pictures** in Explore works offline, even before your first lesson download. Korean has 1,000 illustrated entries in 63 collections and 14 interactive scenes. Mandarin, Spanish and Japanese each have 296 entries in 19 collections and eight interactive scenes.
- In Korean, tap **Browse** to jump to a topic, from taking the subway to getting a haircut. Search in English, Hangul or romanization. You can even type just the initial consonants, such as ㅈㅎㅊㅇ for 지하철역. All five Korean levels share your picture bookmarks and practice history.
- Tap the dots in a scene to name what you see. Open any picture for a sentence, swipe to nearby words and save favourites in **You → Saved pictures**. Tap **Swap the word** to change a sentence one word at a time. Switch off labels for recall or try **Find it** for a short matching round.
- **Practise** with a listening question or try saying a reply before revealing the model. Save lines for later. Review intervals grow when you remember them.
- **You** holds reading preferences, saved material, downloads and progress. Toggle rōmaji and pinyin independently. No account, microphone, analytics or system speech voices are required.

## Try a sentence with Pictures

Choose a Korean course and open **Explore → Pictures → On the subway**. Tap the card in the passenger’s hand, then open **교통카드**. At the station you can say **교통카드에 만 원만 충전해 주세요** to ask for a 10,000 won top-up.

<p>
  <img src="docs/pictures/collections.webp" width="30%" alt="Browse the Korean dictionary with 1,000 illustrated entries">
  <img src="docs/pictures/subway.webp" width="30%" alt="Choose the transit card at a Seoul subway station">
  <img src="docs/pictures/transit.webp" width="30%" alt="Ask to top up a transit card in Korean">
</p>

Open **Explore → Pictures → Browse → Health → Your body**. Tap the shoulder to see the word. Choose **Swap the word**, then tap the hand. In Korean, watch 어깨가 become 손이 in the same sentence.

<p>
  <img src="docs/pictures/body.webp" width="30%" alt="Choose a body part on an illustration">
  <img src="docs/pictures/swap.webp" width="30%" alt="Practise saying that your right hand hurts in Korean">
</p>

## Installing and managing audio

Choose the regular APK for a modern 64-bit ARM phone. The arm32 download is for older 32-bit ARM devices. The application ID is `in.gapp.najimi`. Updates use the same local development signing identity.

Upgrading from 1.5? Install 1.6 over the existing app. Your earlier downloads, saved lines and progress stay on the device. Tap the current course, choose Japanese, Mandarin or Spanish and select **Level 2**. You can follow a link from the final lesson of Level 1 back to the place you reached in Level 2.

If you still have the original Mandarin recordings from before version 1.3, you can update any of the 30 Shanghai Level 1 lessons. Install the APK over the previous version and choose **Update & play** on the lesson you want. The app maps your place to the corresponding part of the chapter and keeps saved lines. It removes the old recording once the new one is verified. Other courses keep their existing downloads.

Tap **Download & play** to keep a lesson offline. The recording includes the speaking pauses, chapter markers and both short modes. The player supports background playback, media controls, five-second skips, line replay and variable speed.

Audio comes directly from public GitHub Releases. Each download is checked against the expected length and SHA-256 before installation. If the phone can’t reach GitHub, transfer the ZIP from the [lesson library](https://github.com/ganeshapp/najimi-assets) and choose **Import a lesson ZIP** from that lesson’s menu. Removing recordings leaves progress, written help and saved lines intact. Uninstalling the app removes local data.

## Development

The app uses Flutter 3.29.3, Dart 3.7, Java 17 and the Android SDK. It targets Android 8 and later. The catalogue, illustrations and fonts are included. No speech model or synthesis tooling is required to build the APK.

```sh
flutter pub get
(cd tools && flutter pub get)
flutter analyze
flutter test --concurrency=1
flutter build apk --release --split-per-abi
```

The release build uses the local Android development keystore. Builds signed on another machine need their own installation unless they use the original key. Keep keystores private.

The [course production notes](tools/README.md) cover the lesson format, synthetic voices, timing and archive checks. Korean 1 uses the original [Everyday V3](https://github.com/ganeshapp/teum-assets/releases/tag/life-in-korea-v3) recordings. The app is independent of Teum and contains only everyday language material.

[Picture dictionary](tools/pictures.md) · [City artwork](tools/artwork.md) · [Manrope licence](assets/OFL-Manrope.txt)

Made by [gapp](https://www.gapp.in)
