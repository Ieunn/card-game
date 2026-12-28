'use strict';
const fs = require('node:fs');
const path = require('node:path');
const read = (name) => fs.readFileSync(path.resolve(__dirname,name));
const file = (name) => read(name).toString('utf8');
const data = JSON.parse(file('evidence.json'));
const sources = JSON.parse(file('sources.json'));
const strings = JSON.parse(file('../Game/data/zh_CN.json'));
const bufferURL = (type,p) => 'data:'+type+';base64,'+read(p).toString('base64');
const pictures = {};
for(const id of new Set(data.fork.paths.flatMap(turns=>turns.flatMap(t=>[t.lead,t.partner,...t.stage])))){
  const file = __dirname + '/../Game/assets/art/'+id+'.webp';
  pictures[id] = { name:strings['card.'+id],src:bufferURL('image/webp',file) };
}
const page = file('article.html')
  .replaceAll('{{style}}',file('design.css'))
  .replaceAll('{{script}}',file('stage.js'))
  .replaceAll('{{font}}',bufferURL('font/ttf','../Game/assets/fonts/SmileySans-Oblique.ttf'))
  .replaceAll('{{license}}',file('../Legal/smiley-license.txt'))
  .replaceAll('{{cover}}',bufferURL('image/webp','../Game/assets/art/cover.webp'))
  .replaceAll(/\{\{shot:(\w+)\}\}/g,(_,id)=>bufferURL('image/webp','figures/'+id+'.webp'))
  .replaceAll(/\{\{url:(\w+)\}\}/g,(_,key)=>sources[key])
  .replaceAll('{{paths}}',JSON.stringify(data.fork.paths))
  .replaceAll('{{images}}',JSON.stringify(pictures));
if(page.includes('{{')||page.includes('href="undefined"'))throw Error('Unresolved template value');
const out = path.resolve(__dirname,'../试玩复盘.html');
fs.writeFileSync(out,page);
console.log(path.basename(out),fs.statSync(out).size);
