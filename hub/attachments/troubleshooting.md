# Troubleshooting

Run `kit.ps1 -Action Check` first. It reports what is missing and tells you what to do.

| Symptom | Likely cause and fix |
|---|---|
| `talk.json not found` | Run `-Action Import` to create it from your deck, or copy `examples/quarterly-review/talk.json` to `talk.json`. |
| `talk.json is not valid JSON` | A missing comma or quote. Open it in VS Code with the schema (it is linked at the top of the file) and fix the marked line. |
| The plan warns the deck and talk have different slide counts | The prompter follows the slideshow by slide number. Add or remove entries in `slides` so they match, or set the deck path correctly. |
| The chip says `Follow: not hearing you` | The default Windows microphone is not the one you speak into. Open Sound settings, choose the right input as the default, then press **M** and speak. |
| The chip says `timed pace (mic: not-allowed)` | Edge blocked the microphone for this profile. Close the prompter and run `-Action Prompter` again, which reopens it with microphone access. Or press **F** to choose timed or manual on purpose. |
| The chip says `timed pace (mic: network)` | The speech service could not be reached (offline, proxy or VPN). Timed pace keeps you going. |
| It lags behind you | Use the down arrow to catch up. If it happens on the same sentence every time, shorten or simplify it in `talk.json`. |
| It does not advance at the end of a slide's last sentence | That is expected: move the slideshow. The prompter follows the slideshow and shows an **End of this slide** row. |
| `Slides not synced` in the header | Slide sync needs OBS running and the helper started by `Prep` or `Sync`. Run `-Action Sync`. The helper's log is `.state\sync.log`. |
| Ctrl+Alt hotkeys do nothing | They are sent through OBS by the sync helper. Check that OBS is running and the chip says `Slides synced`. |
| `OBS did not answer` | Open OBS, or run `-Action Setup` again. Close OBS completely (tray icon, Exit) first if Setup says OBS was open without the kit settings. |
| The prompter or demo browser opens on the wrong screen | Set `stage.screen` and `prompter.screen` in `config.json` (numbers from `Check`), or drag the window once. |
| A yellow bar appears at the top of the prompter | Edge's notice about the `--use-fake-ui-for-media-stream` flag. The prompter is launched with `--test-type`, which hides it. If it still shows, click its X. It is cosmetic and not recorded. |
| The camera light is on when I am not recording | The kit switches the Camera source off in OBS between takes. Run `-Action Prep` (or `Setup` once) to apply it, and check the **Camera** chip in the prompter header. **C** toggles the camera for a framing check. |
| The video has a black camera, or no camera, at the start | The camera needs about a second to start. Start takes from the prompter (T or Ctrl+Alt+T), which waits for it. If you start recording in OBS yourself, the camera stays off. |
| Import gives slide titles like `Slide 3` | The slide has no text to use as a title. Rename it in `talk.json`. |
| Import says the deck was not found or cannot open it | Check `deckPath` or pass `-Deck`. A deck protected so that PowerPoint cannot open it will not import. |
| Notification banners still appear while recording | Turn on Do Not Disturb (Win+N). `Finish` restores the banner setting the kit changed. |
