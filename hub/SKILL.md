---
name: beats-prompter
description: "Set up a voice-following teleprompter and one-key recording kit for any PowerPoint talk. Imports slide titles and speaker notes from a deck into talk.json, shows the script one sentence at a time and follows your voice (Edge speech recognition), with timed and manual fallbacks, a beats mode for slides you do not script, silent-pause countdowns, a live-demo storyboard, a time plan against a cap, slide sync with the running slideshow, auto-advance that moves to the next slide when a slide's script is done, and Ctrl+Alt hotkeys that start and stop an OBS recording, with the camera off between takes. Windows, PowerPoint, Edge and OBS. Use when someone says 'teleprompter', 'prompter for my talk', 'record my presentation', 'follow my voice', 'beats prompter', or wants to rehearse and record a talk with notes that keep up with them."
version: "1.2.0"
license: "MIT"
metadata:
  tags: "presentation, teleprompter, recording, powerpoint, obs, speech"
  platforms: "Scout, GitHub Copilot CLI, PowerPoint"
  example_prompt: "Set up the beats prompter for my deck and import my notes"
---

# Beats prompter

A prompter you customize to any presentation. It shows what to say one sentence at a time, follows your voice as you speak, stays in step with your PowerPoint slideshow, and starts and stops an OBS recording from one hotkey. Everything about your talk lives in one file, `talk.json`.

It is a Windows tool: PowerShell 7, PowerPoint, Microsoft Edge and OBS Studio. Read `references/customizing.md` for how each piece is optional.

## Get the kit

This skill is instructions plus a small open-source tool. The tool (PowerShell scripts, the prompter page and the voice matcher) lives in the `beats-prompter` repository on GitHub, owned by GuillaumeCodes, because a skills hub does not host scripts. Clone that repository and work in its `skills/beats-prompter` folder; every `kit` path below is relative to that folder.

The attached files (`talk-format.md`, `customizing.md`, `voice-following.md`, `troubleshooting.md`, `talk.schema.json`, `config.example.json`, `talk.example.json`, `README.md`) are the same documents that ship in the repository. `README.md` has the exact clone command.

## When to use this skill

- The user wants a teleprompter or cue cards for a talk, a demo recording or a video.
- They want notes that keep up with them instead of scrolling at a fixed speed.
- They have a deck (with or without speaker notes) and want a prompter made from it.

## Guardrails (read first)

- **Ask before changing the machine.** `Setup`, `Prep` and `Finish` install or configure OBS, flip a Windows notification setting (restored by `Finish`), open and move windows, and start a helper process. `Import`, `Build` and `Check` only read the deck and write `talk.json` and the generated prompter data file.
- **Voice following uses Microsoft's online speech service.** While the prompter is listening, Edge sends microphone audio to it. For a talk whose content must not leave the device, tell the user to press **F** to switch to timed or manual mode, or use beats only.
- **Keep private files private.** Never commit or share `config.json`, `talk.json`, the generated prompter data file, the OBS connection file (it holds the OBS WebSocket password), the kit's state folder, recordings or take logs. The repository's `.gitignore` already excludes them.
- **Speaker notes can be confidential.** `Import` copies them into `talk.json` on the local disk only. Do not paste them anywhere else without asking.

## Workflow

Run commands from the skill folder. Replace the paths with the user's.

1. **Gather the facts.** Deck path, talk length (the cap), whether each slide is scripted or just cued, whether there is a live demo, which screen the camera is on, and whether they record with OBS or only want the prompter.
2. **Create the config.** Copy `kit/config.example.json` to `kit/config.json` and set `deckPath`. Set `demo.urls` only if there is a live demo. Set `devices.cameraContains` and `devices.micContains` to part of the device names.
3. **Import the deck.**
   ```powershell
   pwsh -NoProfile -ExecutionPolicy Bypass -File .\kit\kit.ps1 -Action Import -Deck "my-talk.pptx"
   ```
   Speaker notes become `say` (the script). Slides without notes get their on-slide bullets as `beats`. A line such as `Target duration: 40 seconds.` in the notes sets that slide's `seconds`.
4. **Edit `kit\talk.json` with the user.** See `references/talk-format.md`. Tighten each script so it reads the way the person talks, add `[pause N]` where silence helps, add `cue` (delivery notes), and add a `demo` storyboard if needed.
5. **Build and check the time plan.**
   ```powershell
   pwsh -NoProfile -ExecutionPolicy Bypass -File .\kit\kit.ps1 -Action Build
   ```
   It prints each slide's target, the total, and warnings (slide count differs from the deck, plan over the cap, slide with nothing to show). Adjust until it fits.
6. **Rehearse without recording.** `-Action Prompter` opens only the prompter. Press **M** for a mic test and read the first line: the words should turn teal as they are said. **F** cycles voice, timed and manual. Arrow keys step lines.
7. **One-time recording setup (ask first).** `-Action Setup` installs and configures OBS (profile, scene, camera, mic, MP4 output) and stores a generated WebSocket password in local files that are git-ignored. `-Action Test` records six seconds and plays them back.
8. **Record.** `-Action Prep` starts quiet mode, OBS, the demo browser (if any), the slideshow and the prompter, and the slide sync. **Ctrl+Alt+T** starts the take (timer and recording), **Ctrl+Alt+S** twice stops it and saves the take log, **Ctrl+Alt+P** is a silent countdown, **Ctrl+Alt+D** shows the demo storyboard. With slide sync running, the slideshow moves to the next slide by itself when a slide's script is done (auto-advance; press **A** to turn it off, or set `autoAdvance` or a slide's `advance` in `talk.json`). `-Action Finish` restores notifications and opens the recordings folder. **The camera is off between takes** for privacy: Prep and Setup switch the Camera source off in OBS, it switches on when the take starts (with a short warm-up before recording begins) and off when the take stops or is reset, and `-Action Finish` switches it off too. Press **C** in the prompter for a framing check. Start takes from the prompter or its hotkeys; if you start recording in OBS itself, the camera stays off.

## Customizing to any presentation

- **Fully scripted talk:** every slide has `say`. The prompter follows your voice.
- **Cue cards only:** give slides `beats` instead. Beats are stepped with the down arrow (or a timed pace) and never matched to your voice.
- **Mixed:** any slide can be either. The time plan counts both.
- **No live demo:** leave `demo.urls` empty and omit `demo` on slides.
- **No OBS or no recording:** use `-Action Prompter` and change slides in the prompter with the arrow keys, or let it follow the slideshow if OBS is set up.
- **Not PowerPoint:** the slide sync reads PowerPoint only. For other tools, use the prompter's own slide keys.

## Writing scripts that the prompter follows well

- Write it the way you speak. Short sentences, plain words. Read it aloud once.
- You do not have to read verbatim. The matcher ignores filler and tolerates reordered or dropped words.
- Spell out numbers as you say them ("sixteen-digit", "five to ten").
- `[pause 3]` is a silent three-second beat with a countdown. Plain `[pause]` is two seconds.
- Put one idea per sentence. The current sentence is the unit the prompter highlights.

## Verifying

- `node kit\tests\follow.test.js` simulates reading every script and fails if the prompter ever jumps ahead of the speaker.
- `-Action Check` reports missing pieces (deck, talk.json, Edge, OBS, devices, screens, apps that should be closed).

## Files

| Path | Purpose |
|---|---|
| `kit\kit.ps1` | The launcher: Import, Build, Setup, Check, Prep, Prompter, Sync, Test, Finish, Blur |
| `kit\talk.schema.json` | The format of `talk.json` |
| `kit\config.example.json` | Screens, devices, OBS, demo browser |
| `kit\examples\quarterly-review\talk.json` | A small neutral example with a script slide, a beats slide and a demo |
| `kit\prompter\` | The prompter page and the voice matcher |
| `kit\scripts\` | OBS control, slide sync and hotkeys, window placement, import and build |
| `references\` | Format, customization, how voice following works, troubleshooting |
