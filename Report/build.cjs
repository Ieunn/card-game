// Bundle a portable, local-only playtest from the shipped assets and Godot's turn tree.
const fs = require('node:fs')
const path = require('node:path')
const sharp = require('sharp')
const root = path.join(__dirname, '..')
const file = (...v) => path.join(root, ...v)
const read = (...v) => fs.readFileSync(file(...v), 'utf8')
const report = name => read('Report',name)
const game = name => JSON.parse(read('Game','data',name+'.json'))
const asset = (buf,mime='image/webp') => 'data:'+mime+';base64,'+buf.toString('base64')
const font = name => asset(fs.readFileSync(file('Game','assets','fonts',name+'.ttf')),'font/ttf')
const art = (key,ext='webp') => sharp(file('Game','assets','art',key+'.'+ext))
const check = (v,what) => { if(!v) throw Error(what) }

async function render() {
  if(process.argv.includes('--frames')){
    const pics={fork:'alt63',opening:'take0_hand39',peak:'take1_solo',win:'take1_finish'}
    for(const [name,src] of Object.entries(pics)){
      await sharp(file('lab','shots',src+'.png')).webp({quality:92}).toFile(file('Report','Frames',name+'.webp'))
    }
  }
  const db=game('cards'), words=game('zh_CN'), rules=game('show'), turns=JSON.parse(report('turn.json'))
  const shows=game('feature'), evidence=JSON.parse(report('evidence.json'))
  const data={evidence,turns,sets:game('sets'),leads:rules.leads,images:{},cards:{},names:{},goal:rules.goal}
  check(shows.echo.signature===turns.signature,'The turn belongs to a different edition')
  check(turns.states[0].score.join('/')==='41/58','Opening mismatch')
  const todo=[0], seen=new Set()
  while(todo.length){
    const idx=todo.pop()
    if(seen.has(idx)) continue
    seen.add(idx)
    const t=turns.states[idx]
    check(t && (t.end || t.actions.length),'Missing branch '+idx)
    for(const [,next] of t.actions) todo.push(next)
  }
  check(seen.size===turns.states.length,'Unreachable branches')
  for(const [id,info] of Object.entries({...db,...rules.leads})){
    const text=words['act.'+id].replace(/\{(\w+?)\}/g,(_,key)=>{
      const [,param,index]=key.match(/^([a-z_]+)([0-9]*)$/)
      const n=info.effects[Number(index||1)-1][param]
      check(Number.isInteger(n),'Missing number '+id)
      return words.digits[n]||String(n)
    })
    data.names[id]=words['card.'+id]||words[id]
    data.cards[id]={cost:info.cost,value:info.value||0,text,color:'#'+(info.accent||'ffe432')}
    if(!db[id]) data.leads[id].title=words['skill.'+id]
    data.images[id]=asset(await art(info.art||info.portrait).resize(328,328).webp({quality:90}).toBuffer())
  }
  for(const [id,deck] of Object.entries(data.sets)) deck.title=words['set.'+id]
  const images={
    logo: asset(await art('logo','png').resize(320).webp({quality:93}).toBuffer()),
    stage:asset(await art('stage').resize(1620).webp({quality:82}).toBuffer())
  }
  const css=report('layout.css').replace('@@FACE@@',()=>font('SmileySans-Oblique'))
        .replace('@@NUM@@',()=>font('BarlowCondensed-BlackItalic')).replace('@@STAGE@@',()=>images.stage)
  const licenses=['smiley','barlowcondensed'].map(f=>read('Legal',f+'-license.txt')).join('\n').replaceAll('-->', '-- >')
  let page=report('page.html').replace('@@CSS@@',()=>css).replace('@@LOGO@@',()=>images.logo)
          .replace('@@LICENSE@@',()=>licenses).replace('@@DATA@@',()=>JSON.stringify(data).replaceAll('<','\\u003c'))
          .replace('@@JS@@',()=>report('read.js'))
  for(const f of ['fork','opening','peak','win']){
    page=page.replace('@@'+f+'@@',()=>asset(fs.readFileSync(file('Report','Frames',f+'.webp'))))
  }
  check(!page.includes('@@'),'Missing substitution')
  fs.writeFileSync(file('试玩复盘.html'),page)
  console.log('Offline review',seen.size,'positions,',Buffer.byteLength(page),'bytes')
}
render().catch(e=>{console.error(e);process.exitCode=1})
