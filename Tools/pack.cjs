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
  const pad = 4, col = Math.floor(w / 2), row = Math.floor(h / 2);
  for (const [i,id] of ids.entries()) {
    await sharp(src).extract({
      left: i % 2 * col + pad, top: Math.floor(i / 2) * row + pad, width: col - 2*pad, height: row - 2*pad
    }).resize(576,576).webp({quality:96}).toFile(path.join(dest, id + '.webp'));
  }
}
(async () => {
  const wanted = process.argv.slice(2);
  for (const [name,ids] of Object.entries(sheets)) {
    if (wanted.length === 0 || wanted.includes(name)) await pack(name,ids);
  }
  for (const key of ['tourLead','tourLogo']) {
    if (wanted.length === 0 || wanted.includes(key)) await pack(key);
  }
  if (wanted.length) return;
  for (const bg of ['stage','cover']) await pack(bg);
  await require('node:fs/promises').copyFile(path.join(root,'Art/logo.png'),path.join(dest,'logo.png'));
})().catch(e => { console.error(e.message); process.exitCode = 1; });
