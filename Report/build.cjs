// Build a standalone offline sheet with four actual table previews.
const fs = require("node:fs");
const path = require("node:path");
const root = path.join(__dirname, "..");
const load = name => fs.readFileSync(path.join(__dirname, name), "utf8");
const read = name => JSON.parse(load(name));
const game = name => read("../Game/data/" + name + ".json");
const blob = name => fs.readFileSync(path.join(__dirname, name)).toString("base64");
const image = file => "data:image/webp;base64," + blob(file);
const art = id => image("../Game/assets/art/" + id + ".webp");
const frames = ["win", "peak", "fork", "opening"];

async function build() {
  if (process.argv.includes("--frames")) {
    const sharp = require("sharp");
    for (let i = 0; i < frames.length; i++) {
      await sharp(path.join(root, "lab/shots/slot" + i + ".png")).webp({ quality: 90 })
        .toFile(path.join(__dirname, "Frames", frames[i] + ".webp"));
    }
  }
  const stats = read("evidence.json");
  const lines = read("branches.json"), board = read("turn.json");
  if (stats.signature !== board.signature || board.signature !== game("feature")[board.feature].signature)
    throw Error("Rules and report are from different builds");
  const words = game("zh_CN"), cards = game("cards"), rules = game("show");
  const decks = {}, labels = {};
  for (const id of Object.keys(cards)) labels[id] = words["card." + id];
  for (const [key, set] of Object.entries(game("sets"))) {
    const curve = new Array(rules.maximum + 1).fill(0);
    for (const id of set.cards) curve[cards[id].cost]++;
    decks[key] = { title: words["set." + key], lead: words[set.lead], genre: words["genre." + rules.leads[set.lead].genre],
      cover: art(cards[set.cover].art), curve };
  }
  const data = JSON.stringify({ stats, board, lines, decks, labels, logo: art("tourLogo"),
    pictures: frames.map(n => image("Frames/" + n + ".webp")) }).replace(/</g,"\\u003c");
  const css = load("layout.css").replace("/* SCORE */", blob("../Game/assets/fonts/BarlowCondensed-BlackItalic.ttf"));
  const html = load("page.html").replace("/* PRINT */", () => css)
    .replace("/* PLAYER */", () => load("read.js")).replace("/* DATA */", () => data);
  fs.writeFileSync(path.join(root, "试玩复盘.html"), html);
  console.log("Report", html.length, "characters");
}
build().catch(e => { console.error(e.message); process.exitCode = 1; });
