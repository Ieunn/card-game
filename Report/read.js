"use strict";
const $ = id => document.getElementById(id);
const { board, lines, stats, labels, decks, pictures, logo } = JSON.parse($("data").textContent);
const pct = v => (v * 100).toFixed(1) + "%";
const keys = Object.keys(decks);
const samples = stats.games / keys.length * 2;
const each = samples / keys.length;
function add(parent, tag, value) {
  const child = document.createElement(tag);
  if (value !== undefined) child.textContent = value;
  parent.append(child);
  return child;
}
const positions = ["最左边", "老牛和大声之间", "大声和乌龙之间", "最右边"];
const endings = [
  "老牛连唱两次，恰好用完拍子。每次都能多拿七颗心，霜姐当场翻盘。",
  "大声两次带上乌龙。交麦后，阿酷用混音让老牛唱了一次。",
  "乌龙左边是正在唱的教授，没能再请他开唱。交麦后，阿酷点了教授。",
  "教授的右手边空着。阿酷接过麦，请老牛唱完最后一句。"
];
$("brand").src = logo;
function seat(index) {
  const branch = lines[index];
  $("table").src = pictures[index];
  $("table").alt = "教授站在" + positions[index] + "，拖动时的舞台";
  Array.from($("places").children).forEach((e, i) => e.setAttribute("aria-pressed", String(i === index)));
  $("caption").textContent = branch.winner === 0 ? "霜姐唱到终场" : "交麦时的比分";
  $("score").replaceChildren();
  add($("score"), "b", branch.immediate[0]);
  add($("score"), "span", " – ");
  add($("score"), "em", branch.immediate[1]);
  $("gain").textContent = "这次收下 " + (branch.immediate[0] - board.hearts[0]) + " 颗心";
  const points = {};
  for (const [id, n] of branch.singers) points[id] = (points[id] || 0) + n;
  $("sequence").replaceChildren();
  for (const [id, n] of Object.entries(points)) add($("sequence"), "span", labels[id] + " +" + n);
  $("follow").textContent = endings[index] + (branch.winner === 0 ? "" : "最终比分 " + branch.final.join(" 比 ") + "。");
}
positions.forEach((label, i) => {
  const b = add($("places"), "button", label);
  b.addEventListener("click", () => seat(i));
});
seat(1);
$("source").textContent = "两边用相同难度的电脑，每组牌用同一个种子各打一次先手和后手。点表格里的一格，看左边这套牌对上方这套牌的胜率。";
for (const [value, label] of [
  [stats.games.toLocaleString("zh-CN"), "模拟对局"],
  [pct(stats.first), "先手胜率"],
  [pct(stats.behind15), "曾落后至少 15 颗心的赢家"],
  [stats.peak, "单回合最高得分的中位数"]
]) {
  const box = add($("stats"), "div");
  add(box, "b", value);
  add(box, "small", label);
}
const head = $("versus").createTHead().insertRow();
const body = $("versus").createTBody();
add(head, "th", "牌组");
for (const k of keys) add(head, "th", decks[k].title).scope = "col";
function pick(i, j) {
  const current = keys[i], opposite = keys[j], info = decks[current];
  const data = stats.decks[current], matched = data["vs_" + opposite];
  Array.from(head.cells).forEach((th, n) => th.classList.toggle("on", n === j + 1));
  Array.from(body.rows).forEach((tr, row) => {
    tr.cells[0].classList.toggle("on", row === i);
    for (let n = 1; n < tr.cells.length; n++) tr.cells[n].setAttribute("aria-selected", String(row === i && n === j + 1));
  });
  $("art").src = info.cover;
  $("genre").textContent = info.lead + "的" + info.genre + "乐队";
  $("duet").textContent = info.title + " 对 " + decks[opposite].title;
  $("rate").textContent = pct(matched);
  $("trend").textContent = "这套牌总胜率 " + pct(data.victory) + "。平均每局从手里打出 " + data.expensive.toFixed(1) + " 张四拍以上的牌，点唱对手留下的乐手 " + data.borrowed.toFixed(1) + " 次。";
  $("curve").replaceChildren();
  info.curve.forEach((count, cost) => {
    const bar = add($("curve"), "div");
    add(bar, "span", count);
    const block = add(bar, "i");
    block.style.height = (2 + count * 5.4) + "px";
    block.style.background = cost >= 4 ? "var(--sun)" : "var(--mint)";
    add(bar, "small", cost + "拍");
  });
}
keys.forEach((name, i) => {
  const tr = body.insertRow();
  add(tr, "th", decks[name].title).scope = "row";
  keys.forEach((rival, j) => {
    const td = tr.insertCell();
    const value = stats.decks[name]["vs_" + rival];
    const button = add(td, "button", pct(value));
    const base = value > .5 ? "61,223,180" : "245,71,118";
    button.style.background = i === j ? "#30253b" : "rgba(" + base + "," + (.08 + Math.min(.51, Math.abs(value - .5) * 1.85)) + ")";
    button.setAttribute("aria-label", decks[name].title + "对" + decks[rival].title + "的胜率 " + pct(value));
    button.addEventListener("click", () => pick(i,j));
  });
});
pick(keys.indexOf("late"),keys.indexOf("rush"));
$("note").textContent = "每对不同预组交手 " + each + " 局。同套牌对打时双方都计入，因此对角线为 50%。这些是这版电脑的表现，真人对局可能不同。";

const control = stats.control;
if (control) {
  $("comparison").hidden = false;
  $("method").textContent = "从同一边看，八套牌原本的平均胜率是 " + pct(control.original) +
    "。保留主唱，只把这边的每张牌随机换成同拍数的乐手或同拍数的唱片，平均胜率变为 " + pct(control.replaced) + "。";
  for (const k of keys) {
    const info = control.decks[k];
    const row = add($("contrast"), "div");
    const img = add(row, "img");
    img.alt = "";
    img.src = decks[k].cover;
    add(row, "strong", decks[k].title);
    const bars = add(row, "div");
    for (const [value, label] of [[info.original, "原牌组"], [info.replaced, "随机替换后"]]) {
      const line = add(bars, "div");
      add(line, "i").style.width = (100 * value) + "%";
      const rate = add(line, "span", pct(value));
      rate.setAttribute("aria-label", label + "胜率 " + pct(value));
    }
  }
  $("paired").textContent = "另打了 " + control.games.toLocaleString("zh-CN") +
    " 局。两组的对手、随机种子和先后手安排一致。这里只统计被换牌的一边，所以原牌组胜率与上表的双边统计略有不同。";
}
