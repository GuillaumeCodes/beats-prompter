# The talk file (talk.json)

`talk.json` describes one presentation. Slide N in the file is slide N of your deck. Only `slides` is required; everything else has a default. The full schema is `kit/talk.schema.json`, and a small worked example is `kit/examples/quarterly-review/talk.json`.

```json
{
  "title": "Quarterly review",
  "capMinutes": 10,
  "wordsPerMinute": 145,
  "includeDemo": true,
  "slides": [
    { "name": "Welcome", "say": "Hi everyone, and thanks for making time." }
  ]
}
```

## Top-level fields

| Field | Default | Meaning |
|---|---|---|
| `title` | none | Shown in the prompter window title. |
| `capMinutes` | 15 | The clock turns red at this length, and `Build` warns if the plan is longer. |
| `wordsPerMinute` | 145 | Speaking pace used to turn a script into seconds. Time yourself once and set your real pace. |
| `includeDemo` | true | Count demo storyboards in the plan. **I** toggles it in the prompter. |

## Slide fields

| Field | Meaning |
|---|---|
| `name` | Shown in the header. Defaults to `Slide N`. |
| `goal` | One line on what this slide must achieve. Shown dimmed above the script. |
| `say` | The script. Blank lines separate paragraphs. The prompter shows one sentence per line and follows your voice through it. `[pause N]` is a silent N-second beat with a countdown (plain `[pause]` is 2 seconds). |
| `beats` | Cue bullets for a slide you do not script. Stepped with the down arrow or a timed pace; never matched to your voice. Ignored when `say` is present. |
| `cue` | A delivery note shown under the script, for example "slow down on the last line". |
| `handoff` | A reminder of how to get to the next slide. |
| `seconds` | Target time for the slide. Default: words of `say` at `wordsPerMinute` plus pauses; 8 seconds per beat; or 30. |
| `pause` | Length of the silent countdown on the **P** key for this slide (default 3). |
| `demo` | A live-demo storyboard, shown with **D** (see below). |

## Demo storyboard

```json
"demo": {
  "seconds": 60,
  "steps": [
    { "t": "0:00", "do": "Open the sandbox workspace.", "say": "This is a fresh account." },
    { "t": "0:15", "do": "Click Get started.", "say": "The guide picks sensible defaults." }
  ],
  "fallback": "If it lags, say so calmly, show the screenshot and keep going.",
  "prep": ["Sandbox reset to empty", "Notifications off"]
}
```

`seconds` is added to the slide's time in the plan. `prep` is a checklist to run before you record. `fallback` is the plan B.

## Time plan

`kit.ps1 -Action Build` prints one row per slide (mode, target, demo) and the total against your cap. Targets are estimates; the take log (saved when you stop a take) shows your real time per slide so you can tune `seconds`.

## Importing from a deck

`kit.ps1 -Action Import` writes a starting `talk.json` from a `.pptx`:

- the slide title becomes `name` (the title placeholder, or the largest text on the slide);
- speaker notes become `say`; a notes line like `Target duration: 40 seconds.` (or `2 minutes`) sets `seconds` and is removed from the script;
- a slide with no notes gets its on-slide bullets (up to six) as `beats`.

It refuses to overwrite an existing `talk.json` unless you pass `-Force`.
