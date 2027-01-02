# Beats prompter

A teleprompter that keeps up with you, for any PowerPoint talk.

It shows your script one sentence at a time and **follows your voice**: the words you have said turn teal and the line advances when you finish it. It stays in step with your running slideshow, counts silent pauses, shows a live-demo storyboard, checks your time plan against a cap, and starts and stops an OBS recording with one hotkey. Everything about your talk lives in one file, `talk.json`.

- **Any deck.** `Import` builds `talk.json` from your slide titles and speaker notes (or on-slide bullets when there are no notes).
- **Script or cue cards.** Give a slide a `say` script that the prompter follows, or `beats` that you step through. Mix them.
- **Forgiving.** You can ad-lib, drop words or reorder a little. If the microphone or network fails, it falls back to a timed pace, and you can always use the arrow keys.
- **One-key recording.** Ctrl+Alt+T starts the timer and the OBS recording together, from any window. Ctrl+Alt+S twice stops and saves a take log with your real time per slide.
- **Time plan.** `Build` prints each slide's target and the total against your cap before you record.

Windows only: PowerShell 7, PowerPoint, Microsoft Edge and (for recording) OBS Studio.

## Quick start

```powershell
git clone https://github.com/GuillaumeCodes/beats-prompter.git
cd beats-prompter\skills\beats-prompter\kit

Copy-Item config.example.json config.json       # then set deckPath to your .pptx
pwsh -NoProfile -ExecutionPolicy Bypass -File .\kit.ps1 -Action Import    # creates talk.json from your deck
# edit talk.json: tighten the scripts, add [pause 3], cues, a demo storyboard
pwsh -NoProfile -ExecutionPolicy Bypass -File .\kit.ps1 -Action Build     # prints the time plan
pwsh -NoProfile -ExecutionPolicy Bypass -File .\kit.ps1 -Action Prompter  # opens the prompter; press M for a mic test
```

To record, run `-Action Setup` once (installs and configures OBS), then `-Action Prep` before each session and `-Action Finish` afterwards. Open the `kit` folder in VS Code to get these as tasks (Terminal, Run Task, "Kit: ...").

No OBS? The prompter and timer work on their own; change slides with the arrow keys.

## Keys

| Key | Action |
|---|---|
| `T` / `Ctrl+Alt+T` | Start the take (timer and OBS recording); afterwards pause or resume the timer |
| `S` `S` / `Ctrl+Alt+S` twice | Stop the take and save the take log |
| `F` | Follow mode: voice, timed pace, manual |
| `A` | Auto-advance on or off: the slide changes when its script is done |
| `M` | Mic test without starting a take |
| `C` | Camera check: switch the camera on to check framing, and off again (not while recording) |
| `↓` / `↑` | Next or previous line or beat |
| `→` / `←` | Next or previous slide (when no slideshow is driving) |
| `P` / `Ctrl+Alt+P` | Silent countdown |
| `D` / `Ctrl+Alt+D` | Demo storyboard |
| `I` | Include or exclude the demo in the time plan |
| `+` / `-` | Text size |
| `L` | Save the take log |
| `Shift+R` | Reset |
| `H` | Hide the key hints |

## How it is organized

```
skills/beats-prompter/        the skill (SKILL.md) and everything it needs
  SKILL.md                    instructions for an AI agent (Scout, GitHub Copilot CLI, ...)
  references/                 talk format, customizing, how voice following works, troubleshooting
  kit/                        the tool
    kit.ps1                   Import, Build, Setup, Check, Prep, Prompter, Sync, Test, Finish, Blur
    prompter/                 the prompter page and the voice matcher
    scripts/                  OBS control, slide sync and hotkeys, windows, import and build
    examples/                 a small neutral example talk
    tests/                    matcher tests
hub/                          ready to upload to an AI skills hub (SKILL.md + attachments, no scripts)
```

Use it as a skill: copy `skills/beats-prompter` into your agent's skills folder and ask it to "set up the beats prompter for my deck".

## Privacy and safety

- Voice following sends microphone audio to Microsoft's online speech service through Edge while it is listening. For sensitive talks, press **F** for timed or manual mode, or use beats only.
- `Import` reads speaker notes locally and writes `talk.json` on your disk. Nothing else leaves your machine.
- `Setup`, `Prep` and `Finish` change your machine (OBS install and profile, a Windows notification setting that `Finish` restores, window placement). `Check`, `Import` and `Build` do not.
- `prompter/obs.js` holds a generated OBS WebSocket password. It, `config.json`, `talk.json`, `.state/` and recordings are git-ignored. Do not commit them.
- The optional camera blur installs the OBS Background Removal plugin from its GitHub release after a SHA-256 check. It is off by default.

## Tests

```powershell
node skills\beats-prompter\kit\tests\follow.test.js
```

Simulates reading every script word by word, cleanly and with missed words and filler, and fails if the prompter ever jumps ahead of the speaker.

## Licence

MIT. See `LICENSE`. Microsoft, PowerPoint, Edge and OBS Studio are trademarks of their respective owners; this project is not affiliated with or endorsed by them.
