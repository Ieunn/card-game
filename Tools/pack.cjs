'use strict';
const path = require('node:path');
const sharp = require('sharp');
const root = path.resolve(__dirname, '..');
const sheets = require('../Art/atlas.json');
const dest = path.join(root, 'Game/assets/art');
async function pack(name, ids) {
  const src = path.join(root, 'Art', name + '.png');
  const {width:w, height:h} = await sharp(src).metadata();
  if (!ids) return sharp(src).webp({quality:95}).toFile(path.join(dest, name + '.webp'));
  const pad = name === "ovation" || name.endsWith("Solo") ? 0 : 4, col = Math.floor(w / 2), row = Math.floor(h / 2);
  for (const [i,id] of ids.entries()) {
    await sharp(src).extract({
      left: i % 2 * col + pad, top: Math.floor(i / 2) * row + pad, width: col - 2*pad, height: row - 2*pad
    }).resize(576,576).webp({quality:96}).toFile(path.join(dest, id + '.webp'));
  }
}
// White ink becomes the tintable alpha channel. The cuts are measured on the original sheets.
const masks = {
  menuInk: [
    ['type_online', 0, 0, 1254, 354], ['type_training', 0, 354, 1254, 327],
    ['type_collection', 0, 681, 1254, 305], ['type_store', 0, 986, 1254, 268]
  ],
  encoreInk: [
    ['type_win', 0, 0, 627, 627], ['type_loss', 627, 0, 627, 627],
    ['type_final', 0, 627, 627, 627], ['type_loud', 627, 627, 627, 627]
  ],
  strokes: [
    ['paint', 0, 50, 1254, 291], ['swipe', 0, 350, 1254, 310],
    ['tear', 0, 670, 1254, 270], ['streak', 0, 950, 1254, 304]
  ]
};
async function inkSheet(name) {
  const file = path.join(root, 'Art', name + '.png');
  for (const [id, left, top, width, height] of masks[name]) {
    const part = await sharp(file).extract({left, top, width, height}).png().toBuffer();
    const {data, info} = await sharp(part).trim({background:'#000',threshold:36})
      .greyscale().linear(1.10, -12).raw().toBuffer({resolveWithObject:true});
    const options = {width:info.width, height:info.height};
    await sharp({create:{...options,channels:3,background:'#fff'}})
      .joinChannel(data, {raw:{...options,channels:1}}).webp({lossless:true})
      .toFile(path.join(dest, id+'.webp'));
  }
}
(async () => {
  const wanted = process.argv.slice(2);
  for (const [name,ids] of Object.entries(sheets)) {
    if (wanted.length === 0 || wanted.includes(name)) await pack(name,ids);
  }
  for (const key of ['tourLead','tourLogo','rooftops','headliner','airwave','recordshop','crash','backstage']) {
    if (wanted.length === 0 || wanted.includes(key)) await pack(key);
  }
  for (const name of Object.keys(masks)) {
    if (!wanted.length || wanted.includes(name)) await inkSheet(name);
  }
  if (wanted.length) return;
  for (const bg of ['stage','cover']) await pack(bg);
  await require('node:fs/promises').copyFile(path.join(root,'Art/logo.png'),path.join(dest,'logo.png'));
})().catch(e => { console.error(e.message); process.exitCode = 1; });
