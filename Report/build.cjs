// Build the offline page from screenshots, the shipped portraits and the saved runs.
const fs = require('node:fs');
const path = require('node:path');
const sharp = require('sharp');
const here = __dirname;
const root = path.join(here, '..');
const file = (...v) => path.join(root, ...v);
const read = p => fs.readFileSync(p, 'utf8');
const report = p => read(path.join(here, p));
const game = p => JSON.parse(read(file('Game', 'data', p + '.json')));
const encoded = (buf, type = 'image/webp') => 'data:' + type + ';base64,' + buf.toString('base64');
const font = name => encoded(fs.readFileSync(file('Game','assets','fonts',name+'.ttf')), 'font/ttf');
const requireValue = (v, message) => { if (!v) throw new Error(message); };

async function render() {
  const raw = JSON.parse(report('evidence.json'));
  const text = game('zh_CN');
  const ids = game('cards');
  const data = {
    sets:raw.sets, redos:raw.redos, fork:raw.fork.groove, options:raw.bots.choice_examples[0],
    names:{}, images:{}, frames:{}, before:raw.before, after:{}
  };
  const show = game('show');
  requireValue(show.rounds===7 && game('feature').groove.signature===raw.rules, 'Different release data');
  requireValue(data.sets.length===6 && data.sets.every(s=>s.steps.length===14), 'Incomplete shows');
  requireValue(data.fork.branches.slice(0,3).every(b=>b[0].hearts[0]===72 && b[0].partner==='fox'),'Unexpected fork');
  for (const [k,v] of Object.entries(raw.after)) {
    const {n,wins,starts,gaps,maxima,big,fewbig} = v;
    requireValue(wins.reduce((s,i)=>s+i)===n,k+' fixture count');
    data.after[k] = {n,wins,starts,gaps,maxima,big,fewbig};
  }
  const art = (k,ext='webp') => sharp(file('Game','assets','art',k+'.'+ext));
  for(const key of [...Object.keys(ids),'flame','tofu','nova','player','tofu_cheer','tofu_whoa']) {
    const k = ids[key]?.art || key;
    const px = ['otter','lion','dots','fox','host','cherry','duck','twin','koi'].includes(k)?336:156;
    data.images[key] = encoded(await art(k).resize(px,px).webp({quality:86}).toBuffer());
    if(ids[key]) data.names[key]=text['card.'+key];
  }
  for(const k in show.rivals) data.names[k]=text[k];
  requireValue(raw.redos.length===3 && raw.redos.every(g=>g.seed===raw.sets[1].seed && g.steps.length===14),'Incomplete rematches');
  for(const k of ['fork','opening','peak','win']) {
    data.frames[k] = encoded(fs.readFileSync(file('Report','Frames',k+'.webp')));
  }
  const images = {
    logo: encoded(await art('logo','png').resize(300).webp({quality:90}).toBuffer()),
    stage: encoded(await art('stage').resize(1430).webp({quality:78}).toBuffer())
  };
  const css = report('layout.css')
    .replace('@@FACE@@',()=>font('SmileySans-Oblique'))
    .replace('@@NUM@@',()=>font('BarlowCondensed-BlackItalic'))
    .replace('@@STAGE@@',()=>images.stage);
  const licenses = ['smiley','barlowcondensed'].map(f=>read(file('Legal',f+'-license.txt'))).join('\n').replaceAll('-->', '-- >');
  const page = report('page.html')
    .replace('@@CSS@@',()=>css).replace('@@LOGO@@',()=>images.logo)
    .replace('@@LICENSE@@',()=>licenses)
    .replace('@@DATA@@',()=>JSON.stringify(data).replaceAll('<','\\u003c'))
    .replace('@@JS@@',()=>report('read.js'));
  requireValue(!page.includes('@@'), 'Missing template substitution');
  fs.writeFileSync(file('试玩复盘.html'),page);
  console.log('Offline review',Buffer.byteLength(page),'bytes');
}
render().catch(e=>{console.error(e);process.exitCode=1});
