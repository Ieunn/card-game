'use strict';

const path = require('node:path');
const fs = require('node:fs');
const sharp = require('sharp');
const {export: settings, sheets, images, masks} = require('../Art/atlas.json');
const root = path.resolve(__dirname, '..');
const dest = path.join(root, 'Game/assets/art');

function output(id) {
  return path.join(dest, id + '.webp');
}

async function cutTiles(file, sheet) {
  const {width, height} = await sharp(file).metadata();
  const col = Math.floor(width / 2);
  const row = Math.floor(height / 2);
  const pad = sheet.padding ?? settings.padding;
  for (const [i, id] of sheet.tiles.entries()) {
    const left = (i % 2) * col + pad;
    const top = Math.floor(i / 2) * row + pad;
    await sharp(file)
      .extract({left, top, width: col - 2 * pad, height: row - 2 * pad})
      .resize(settings.size, settings.size)
      .webp({quality: settings.tile_quality})
      .toFile(output(id));
  }
}

async function tintableInk(file, cuts) {
  for (const [id, [left, top, width, height]] of Object.entries(cuts)) {
    const part = await sharp(file).extract({left, top, width, height}).png().toBuffer();
    const {data, info} = await sharp(part)
      .trim({background: '#000', threshold: settings.ink_threshold})
      .greyscale().linear(settings.ink_gain, settings.ink_bias)
      .raw().toBuffer({resolveWithObject: true});
    const size = {width: info.width, height: info.height};
    await sharp({create: {...size, channels: 3, background: '#fff'}})
      .joinChannel(data, {raw: {...size, channels: 1}})
      .webp({lossless: true})
      .toFile(output(id));
  }
}

async function pack(names) {
  fs.mkdirSync(dest, {recursive: true});
  const all = [...Object.keys(sheets), ...images, ...Object.keys(masks)];
  for (const name of names.length ? names : all) {
    const file = path.join(root, 'Art', name + '.png');
    if (sheets[name]) await cutTiles(file, sheets[name]);
    else if (masks[name]) await tintableInk(file, masks[name]);
    else if (images.includes(name)) await sharp(file).webp({quality: settings.image_quality}).toFile(output(name));
    else throw new Error('Unknown sheet ' + name);
  }
}

pack(process.argv.slice(2)).catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
