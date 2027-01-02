# How voice following works

The prompter matches what you say to the script, a sentence at a time. This page explains what it does and what it sends where.

## The pieces

1. **Speech recognition.** The prompter page uses the browser's Web Speech API (`SpeechRecognition`) in Microsoft Edge, listening to the default Windows microphone with interim results. While it listens, Edge sends audio to Microsoft's online speech service. Nothing is recorded or stored by the kit.
2. **Matching.** `prompter/follow.js` compares the words heard since the current sentence began with the words of the next few sentences. It ignores filler and short common words, glues spelled-out acronyms back together ("S S N" becomes "ssn"), treats spoken and written numbers alike, and tolerates small spelling differences.
3. **Advancing.** A sentence is complete when most of its words were heard in order and the tail of the sentence was reached. If you skip the end of a sentence but start the next one, the prompter catches up. It never moves backward on its own, and it never moves ahead of what you have actually said.
4. **Pauses.** `[pause N]` stops the matcher and shows a silent countdown. After the countdown, following resumes on the next sentence.

## Modes (press F)

| Mode | Behavior |
|---|---|
| Voice (default) | Follows your voice. If the microphone is blocked or the speech service is unreachable, it switches to the timed pace and says so in the chip at the top. |
| Timed | Advances each sentence after its estimated time (about 145 words a minute, or your `wordsPerMinute`). No microphone or network needed. |
| Manual | Only the arrow keys move the script. |

Beats slides are always manual (or timed), because cues are not words you say.

## Auto-advance

When the last line of a slide is matched (and any trailing pause has run out), the prompter waits a moment (`advanceAfter`, 1.2 seconds by default) and moves the slideshow to the next slide. It does this through the slide sync, so it needs the "Slides synced" chip. Demo slides, beats slides, the last slide, manual mode and mic tests never advance on their own, and any arrow key cancels a pending advance. Press **A** to turn it off. See `talk-format.md` for the per-slide switches.

## Testing it

- Press **M** for a mic test without starting a take. The bar at the bottom shows the microphone's name and what the recognizer heard.
- The chip says **Follow: your voice** after it has heard words, and **not hearing you** after 12 seconds of silence.
- `node kit/tests/follow.test.js` simulates reading every script word by word, cleanly and with missed words and filler, and fails if the prompter ever jumps ahead.

## Tuning

- If it lags on a sentence you often rephrase, shorten the sentence in `talk.json`.
- Proper names and product names that the recognizer spells differently still match if most of the sentence matches.
- If you ad-lib for a long stretch, use the arrow keys to jump to where you rejoin the script.

## Privacy

Voice following sends microphone audio to Microsoft's online speech service through Edge while it is listening. For a talk whose content must not leave the device, press **F** to switch to timed or manual mode before you start, or use beats only. The prompter window is opened with Edge's `--use-fake-ui-for-media-stream` flag so that a microphone prompt does not appear on file pages, and with `--test-type` so that Edge does not show its "unsupported command-line flag" bar. Neither flag changes anything outside the prompter's own Edge profile. If the bar still appears in the prompter window, it is not part of the recording.
