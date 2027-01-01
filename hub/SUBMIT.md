# Submitting to the AI Skills Hub

Everything here is ready to upload. Nothing has been submitted for you.

1. Open the hub's **Submit a skill** page.
2. Upload `hub/SKILL.md` in the SKILL.md box. The form auto-fills from it; check each field against the suggestions below.
3. Under **Optional attachments**, add the eight files in `hub/attachments/`:
   `README.md`, `config.example.json`, `customizing.md`, `talk-format.md`, `talk.example.json`, `talk.schema.json`, `troubleshooting.md`, `voice-following.md`.
4. Tick the compliance checkbox and submit for review.

The hub limits a submission to 10 attachments and 120 KB in total (SKILL.md, extracted details and attachments together), accepts only `.md`, `.txt`, `.csv`, `.json`, `.yaml`, `.yml`, `.xml`, `.html`, `.png`, `.jpg`, `.jpeg` and `.gif`, and does not accept scripts or archives. This submission is about 32 KB and uses only `.md` and `.json`. The scripts live in the GitHub repository, which is why `hub/SKILL.md` has a "Get the kit" section.

## Suggested form values

| Field | Value |
|---|---|
| Skill name | Beats Prompter |
| One-line summary | A voice-following teleprompter and one-key recording kit you customize to any PowerPoint talk. |
| Full description | Shows your script one sentence at a time and follows your voice, with timed and manual fallbacks and a beats mode for slides you do not script. Imports slide titles and speaker notes from any deck into one talk.json, prints a time plan against your cap, stays in step with the running slideshow, counts silent pauses, shows a live-demo storyboard, and starts and stops an OBS recording with Ctrl+Alt hotkeys. Windows, PowerPoint, Edge and OBS. The open-source tool is on GitHub. |
| Tags | presentation, teleprompter, recording, powerpoint, obs, speech, demo |
| Platforms | Scout, Agency/GitHub Copilot CLI, PowerPoint |

## Before you publish the GitHub repository

- The repository URL used in the docs is `https://github.com/GuillaumeCodes/beats-prompter`. If you publish under another owner or name, search and replace it in `README.md` and `hub/SKILL.md`, then rebuild `hub/attachments/README.md` (it is a copy of the root README).
- The licence is MIT with the copyright line "Copyright (c) 2026 Guillaume Couture". Change it if you prefer another licence or holder.
- Publish with GitHub CLI from the repository folder:

```powershell
gh repo create beats-prompter --public --source . --remote origin --push
```
