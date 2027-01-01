# Customizing the prompter to your presentation

Nothing in the tool is tied to a topic. You bring a deck and a `talk.json`; the rest is setup for your screens and devices. Every piece below is optional.

## 1. Decide how each slide is prompted

| You want | Put this on the slide | What you get |
|---|---|---|
| Full sentences that keep up with you | `say` | One sentence per line, the current one highlighted, words you have said turn teal, the line advances when you finish it. |
| Cue cards | `beats` | A short list. Step with the down arrow, or set a timed pace with **F**. Nothing is matched to your voice. |
| Only the slide name and a note | `name`, `cue` | A reminder, no script. |

Mix them freely. A keynote might script the opening and closing and use beats for the middle.

## 2. Start from your deck

Run `-Action Import -Deck "C:\path\deck.pptx"`. If your notes are already your script, you are nearly done. If you only have on-slide text, you get beats. Then edit `talk.json`.

## 3. Screens

In `config.json`:

- `stage.screen` is the screen you present and record from.
- `prompter.screen` is the screen your camera is on, so you read close to the lens.
- If they are the **same** screen, the tool splits it: slides on one half (the part OBS records) and the prompter on the other, with `stage.slidesSide` choosing the side. The prompter half is never recorded.
- With one screen only, the prompter shares it. Use two screens if you can.

`-Action Check` lists the screens with their numbers.

## 4. Devices

Set `devices.cameraContains` and `devices.micContains` to any part of the device names, for example `"C920"` and `"USB"`. `Check` shows whether each is found. Voice following uses the **default Windows microphone**; the prompter shows its name while listening.

## 5. Recording with OBS (optional)

`Setup` installs OBS with winget if needed, creates a profile and scene for your screen and devices, and records to `obs.recordDir` as MP4. Camera background blur is off by default; set `camera.backgroundBlur` to `true` to install a signed, hash-checked OBS plugin (Background Removal) during `Setup`.

Without OBS you can still use the prompter and the timer. Slide sync and the Ctrl+Alt hotkeys use OBS as their message channel, so they need OBS running.

## 6. A live demo (optional)

Set `demo.urls` to the pages to open in a separate browser profile placed in the recorded area. Add a `demo` storyboard to the slide where you switch over, press **D** to see it, and **Alt+Tab** between the slideshow and the demo browser. With no demo, leave `demo.urls` empty.

## 7. Not using PowerPoint

The slideshow sync reads PowerPoint. With other tools (Google Slides, Keynote exports, PDFs), open the prompter alone (`-Action Prompter`) and change slides in the prompter with the arrow keys or Page Up and Page Down.

## 8. Pace and length

Time yourself reading one slide aloud and set `wordsPerMinute` to your real pace. Set `capMinutes` to the length you must hit. `Build` tells you whether the plan fits.
