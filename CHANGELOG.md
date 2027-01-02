# Changelog

## 1.2.0

- Camera privacy: the Camera source is switched off in OBS between takes, so its light is off while you rehearse. It switches on when a take starts (with a 1.5 second warm-up before recording begins) and off when the take stops or is reset. **C** in the prompter toggles it for a framing check, and a header chip shows its state. `Prep`, `Setup`, `Test` and `Finish` handle it too.
- The prompter header wraps, so the timers are never cut off when the window is narrow.
- The prompter is launched with Edge's `--test-type`, which hides the "unsupported command-line flag" bar.

## 1.1.0

- Auto-advance: when the last line of a slide is done, the prompter moves the PowerPoint slideshow to the next slide. Toggle with **A**; `autoAdvance` and `advanceAfter` in `talk.json`, plus per-slide `advance` and `advanceAfter`. Demo slides, beats slides, manual mode and the last slide never advance on their own, and the slideshow must still be on the slide the prompter saw.
- The sync helper now also carries out commands from the prompter, through one OBS persistent-data slot.

## 1.0.0

First public release.

- Prompter shows the script one sentence at a time and follows your voice (Edge speech recognition), with timed and manual fallbacks.
- `talk.json` describes any talk: scripted slides (`say`), cue-card slides (`beats`), silent pauses, delivery cues, a demo storyboard, time targets and a cap.
- `kit.ps1 -Action Import` creates `talk.json` from a PowerPoint deck (titles, speaker notes, or bullets).
- `kit.ps1 -Action Build` converts `talk.json` to the prompter data and prints the time plan with warnings.
- Slide sync with the running PowerPoint slideshow and Ctrl+Alt hotkeys, through OBS.
- One-key OBS recording with a take log of real time per slide.
- Optional demo browser in a separate profile, optional camera background blur.
