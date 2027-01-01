// Tests the voice matcher (prompter/follow.js) against a talk file, with no dependencies.
// Usage: node tests/follow.test.js [path\to\talk.json]   (defaults to examples/quarterly-review/talk.json)
// It simulates you reading every script: word by word (like live captions), cleanly and then with dropped words and filler.
// It fails if the prompter ever jumps ahead of you, or if clean reading does not finish every slide.
const fs = require("fs");
const path = require("path");
const F = require(path.join(__dirname, "..", "prompter", "follow.js"));

const talkPath = process.argv[2] || path.join(__dirname, "..", "examples", "quarterly-review", "talk.json");
const talk = JSON.parse(fs.readFileSync(talkPath, "utf8"));
const scripts = talk.slides.map((s, i) => ({ n: i + 1, text: s.say })).filter((s) => s.text);

let seed = 11;
const rnd = () => (seed = (seed * 1664525 + 1013904223) % 4294967296) / 4294967296;
const FILLER = ["um", "so", "right", "and", "okay"];

function speak(text, drop, filler) {
  const words = text.replace(/\[pause(?:\s+\d+)?\]/gi, " ").replace(/[.,:;?!"]/g, "").split(/\s+/).filter(Boolean).filter(() => rnd() >= drop);
  const out = [];
  for (const w of words) {
    if (rnd() < filler) out.push(FILLER[Math.floor(rnd() * FILLER.length)]);
    // Speech recognizers spell acronyms out ("S S N"); the matcher must glue them back together.
    if (/^[A-Z]{2,4}s?$/.test(w) && rnd() < 0.5) out.push(...w.replace(/s$/, "").toLowerCase().split(""));
    else out.push(w.toLowerCase());
  }
  return out;
}

function run(label, drop, filler) {
  let ahead = 0, lagged = 0, unfinished = 0, lines = 0;
  for (const s of scripts) {
    const items = F.parseScript(s.text);
    const st = { items, pos: 0, hStart: 0 };
    let finals = [];
    items.forEach((it, i) => {
      if (it.type === "pause") { if (st.pos === i) { st.pos = i + 1; st.hStart = finals.length; } return; }
      let interim = "";
      for (const w of speak(it.text, drop, filler)) {
        interim += (interim ? " " : "") + w;
        F.follow(st, finals.concat(F.heardTokens(interim)));
        if (st.pos > i + 1) ahead++;
      }
      finals = finals.concat(F.heardTokens(interim));
      F.follow(st, finals);
      lines++;
      if (st.pos < i) lagged++;
    });
    if (st.pos < items.length) unfinished++;
  }
  console.log(`${label}: ${lines} lines, jumped ahead ${ahead}, lagged 2+ lines ${lagged}, slides not finished ${unfinished}`);
  return { ahead, lagged, unfinished };
}

const clean = run("clean reading   ", 0, 0);
const noisy = run("10% words missed", 0.1, 0.08);
const failures = [];
if (clean.ahead || clean.lagged || clean.unfinished) failures.push("clean reading must track every line exactly");
if (noisy.ahead) failures.push("the prompter must never jump ahead of the speaker");
if (failures.length) { console.error("FAIL: " + failures.join("; ")); process.exit(1); }
console.log("PASS");
