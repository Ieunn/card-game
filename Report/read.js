(() => {
'use strict'
const data = JSON.parse(document.getElementById('data').textContent)
const {cards, names, sets, leads, turns, evidence, goal} = data
const $ = id => document.getElementById(id)
const el = (tag, cls, text) => {
  const view = document.createElement(tag)
  if (cls) view.className = cls
  if (text !== undefined) view.textContent = text
  return view
}
const btn = (cls, text, fn) => {
  const b = el('button',cls,text)
  b.type = 'button'
  b.addEventListener('click',fn)
  return b
}
function art(id){
  const im = el('img')
  im.src = data.images[id]
  im.alt = ''
  im.draggable = false
  return im
}
const fmt = v => v.toLocaleString('zh-CN')
const percent = (v,n) => (100*v/n).toFixed(1)+'%'
const board = $('board')
const trail = [turns.root]
const current = () => turns.states[trail.at(-1)]
const table = () => current().end ? turns.states[trail.at(-2)] : current()
const last = document.createElement('div')
let selected = null
let timer
function tell(text){
  $('status').textContent = text
}
function missed(elm,text) {
  clearTimeout(timer)
  last.remove()
  last.className='callout'
  last.textContent=text
  elm.append(last)
  tell(text)
  timer=setTimeout(()=>last.remove(),1100)
}
function stamp(id,cost,value){
  const a = [names[id],cost+'拍']
  if (value) a.push(value+'颗心')
  return a.concat(cards[id].text.replace(/\n/g,'')).join('，')
}
function face(arr, zone, play, off=false) {
  const [uid,id,cost,value] = arr
  const d = cards[id]
  const card = play ? btn('card','',play) : el('div','card')
  card.dataset.id=id
  card.dataset.uid=String(uid)
  card.classList.add(value ? 'person' : 'single', zone)
  card.setAttribute('aria-label',stamp(id,cost,value))
  card.style.setProperty('--a',d.color)
  if (off) card.classList.add('unpaid')
  const print=el('span','print')
  print.append(art(id))
  const c=el('span','chip numbers',cost)
  if (cost<d.cost) c.classList.add('deal')
  card.append(print,c,el('span','label',names[id]),el('span','copy',d.text))
  if (value) {
    const badge=el('span','badge numbers')
    badge.append(el('b','',value))
    card.append(badge)
  }
  return card
}
function fresh(){
  trail.length=1
  paint()
}
function previous(){
  if (selected===null && trail.length>1) trail.pop()
  paint()
}
function step(action){
  if (!action) return
  trail.push(action[1])
  paint(true)
}
function playOptions(uid){
  const t=current()
  const choices=n=>t.actions.filter(([[op,v]])=>op==='play'&&v===n)
  let out=choices(uid)
  if (!out.length && uid){
    // The resolver merges equivalent copies in hand.
    const card=t.hand.find(c=>c[0]===uid)
    if (card){
      for(const [key,id,cost,value] of t.hand){
        if(id===card[1] && cost===card[2] && value===card[3] && key!==uid){
          out=choices(key)
          if (out.length) break
        }
      }
    }
  }
  return out
}
function focusTargets(uid){
  selected=uid
  const on=uid!==null
  const targets=on?playOptions(uid).map(([[,,v]])=>v):[]
  for(const card of board.querySelectorAll('.stage .card,.hand .card')){
    const key=Number(card.dataset.uid)
    card.classList.toggle('selected',key===uid)
    card.classList.toggle('target',targets.includes(key))
  }
  board.classList.toggle('aiming',on)
  $('undo').disabled=!on && trail.length===1
}
function play(uid, b, cost){
  const t=current()
  if(t.end||t.offers.length) return
  last.remove()
  if(selected!==null) {
    const target=playOptions(selected).find(([[,,v]])=>v===uid)
    if(target) return step(target)
    if(uid===selected) return focusTargets(null)
    if(t.stage.some(c=>c[0]===uid)) return missed(b,'右边还少一位')
    focusTargets(null)
  }
  const actions=playOptions(uid)
  if(actions.length) {
    if(actions[0][0][2]===0) return step(actions[0])
    return focusTargets(uid)
  }
  if(uid===0 && t.used) return missed(b,'唱过了')
  if(cost>t.beats) return missed(b,'还差'+(cost-t.beats)+'拍')
  return missed(b,uid===0?'手里拿不下了':'台上还差一位')
}
function score(pair){
  const bar=el('div','score')
  for(const [i,id] of ['summer','dj'].entries()){
    const side=el('div','side '+(i?'right':'left'))
    const portrait=el('span','portrait')
    portrait.append(art(id))
    const meter=el('span','meter')
    meter.style.setProperty('--v',Math.min(100,100*pair[i]/goal)+'%')
    side.append(portrait,el('span','who',names[id]),el('span','heart','♥'),el('b','numbers',pair[i]),el('small','numbers','/ '+goal),meter)
    bar.append(side)
  }
  return bar
}
function row(t,zone){
  const arr=t[zone], n=arr.length
  const r=el('div','row '+zone+(n>5?' packed':''))
  r.setAttribute('role','group')
  r.setAttribute('aria-label',zone==='stage'?'舞台':'手牌')
  if(zone==='hand'){
    r.style.setProperty('--w',Math.min(13.74,83.5/n-1.1)+'cqw')
    r.style.setProperty('--gap',Math.min(1.57,84/n-parseFloat(r.style.getPropertyValue('--w')))+'cqw')
  }
  for(const [i,a] of arr.entries()){
    const dist=i-(n-1)/2
    const onTable=zone==='stage'
    const card=face(a,onTable?'up':'down', e=>play(a[0],e.currentTarget,a[2]),a[2]>t.beats)
    card.style.setProperty('--rot',(onTable?0:dist*8/Math.max(4,n-1))+'deg')
    card.style.setProperty('--drop',(onTable?0:(dist*dist)*5/Math.max(16,(n-1)*(n-1)))+'cqw')
    r.append(card)
  }
  return r
}
function controls(t){
  const back=btn('undo','↶',previous)
  back.id='undo'
  back.title='撤回上一步'
  back.setAttribute('aria-label',back.title)
  back.disabled=trail.length===1
  const hero=btn('hero','',e=>play(0,e.currentTarget,cards.summer.cost))
  hero.classList.toggle('unpaid',t.used || t.beats<cards.summer.cost)
  hero.setAttribute('aria-label',stamp('summer',cards.summer.cost,0))
  hero.append(art('summer'),el('span','chip numbers',cards.summer.cost),el('span','label',t.used?'唱过了':leads.summer.title),
    el('span','tip',cards.summer.text))
  const actions=el('div','actions')
  const beats=el('div','beats')
  beats.append(el('span','numbers',t.beats),document.createTextNode('拍'))
  const bars=el('span','bars')
  for(let n=0;n<5;n++) bars.append(el('i',n<t.beats?'lit':''))
  beats.append(bars)
  const pass=btn('ticket pass','交麦',()=>{
    if(selected!==null) focusTargets(null)
    else step(current().actions.find(([[op]])=>op==='pass'))
  })
  actions.append(beats,pass)
  const track=el('div','track')
  if(t.last){
    track.title='上一张唱片'
    track.append(art(t.last),el('span','label',names[t.last]))
  }
  return [hero,actions,back,track]
}
function sheet(){
  const veil=el('div','veil')
  const box=el('div','sheet')
  box.setAttribute('role','dialog')
  box.setAttribute('aria-modal','true')
  veil.append(box)
  return [veil,box]
}
function choose(t) {
  const [veil,box]=sheet()
  box.setAttribute('aria-label','挑一张')
  box.append(el('h2','','挑一张'))
  const picks=el('div','offers')
  for(const [id,cost] of t.offers){
    const card=face([id,id,cost,cards[id].value],'offer',()=>step(t.actions.find(([[op,key]])=>op==='pick'&&key===id)))
    picks.append(card)
  }
  box.append(picks,btn('link','退一步',previous))
  return veil
}
function outcome(t){
  const [veil,box]=sheet()
  const ok=t.score[1]<goal
  const title=ok?'麦克风回来了！':'阿酷先到'+goal+'颗心'
  box.classList.add('ending')
  box.setAttribute('aria-label',title)
  const reply=el('div','reply')
  for(const id of t.answer) {
    const item=el('figure')
    item.append(art(id),el('figcaption','',leads[id]?.title || names[id]))
    reply.append(item)
  }
  const end=el('div','end numbers')
  end.append(el('span','pink',t.score[0]),document.createTextNode(' – '),el('span','mint',t.score[1]))
  const nav=el('div','reprise')
  nav.append(btn('link','退一步',previous),btn('ticket','再试一次',fresh))
  box.append(el('h2','',title),end,reply,nav)
  tell(title+'。'+t.score.join('比'))
  return veil
}
function paint(changed=false){
  selected=null
  board.classList.remove('aiming')
  const t=current(), base=table(), body=el('div','scene')
  body.append(score(base.score),row(base,'stage'),...controls(base),row(base,'hand'))
  if(t.offers.length||t.end) body.inert=true
  board.replaceChildren(body)
  if(t.end) board.append(outcome(t))
  else{
    if(t.offers.length) board.append(choose(t))
    tell(t.score.join('比')+'，还剩'+t.beats+'拍')
  }
  if(changed && !t.end && !matchMedia('(prefers-reduced-motion:reduce)').matches){
    const before=turns.states[trail.at(-2)]
    if(before.score[0]!==t.score[0]){
      const b=el('b','gain numbers','+'+(t.score[0]-before.score[0]))
      board.append(b)
      b.animate([{opacity:1,transform:'translate(-50%,0) scale(.8)'},{opacity:1,transform:'translate(-50%,-15%) scale(1.05)',offset:.55},{opacity:0,transform:'translate(-50%,-75%)'}],{duration:810}).onfinish=()=>b.remove()
    }
    for(const zone of ['hand','stage']){
      for(const c of body.querySelectorAll('.'+zone+' .card')){
        if(!before[zone].some(([uid])=>uid===Number(c.dataset.uid))){
          c.animate([{opacity:.15,scale:.8,translate:'0 10%'},{opacity:1,scale:1.04,translate:'0 -3%',offset:.68},{scale:1}],{duration:230})
        }
      }
    }
  }
  const modal=board.querySelector('.sheet')
  if(modal) modal.querySelector('button')?.focus({preventScroll:true})
}
let album='session'
const members=Object.fromEntries(Object.entries(sets).map(([k,d])=>[k,d.lead]))
function lineup(){
  const rack=$('albums')
  rack.replaceChildren()
  for(const [id,d] of Object.entries(sets)){
    const b=btn('album','',()=>{album=id;lineup()})
    b.setAttribute('aria-pressed',id===album)
    b.append(art(d.cover),el('span','',d.title))
    rack.append(b)
  }
  const deck=sets[album]
  const role=members[album]
  const seat=el('div','seat')
  const people=el('div','people')
  for(const [id,v] of Object.entries(leads)){
    const b=btn('member','',()=>{members[album]=id;lineup()})
    b.setAttribute('aria-pressed',role===id)
    b.setAttribute('aria-label',names[id])
    b.title=names[id]
    b.append(art(id))
    people.append(b)
  }
  const skill=el('div','about')
  const head=el('h2','',names[role]+'的'+leads[role].title)
  head.append(el('span','numbers',cards[role].cost+'拍'))
  skill.append(head, el('p','',cards[role].text.replace(/\n/g,'')))
  seat.append(people,skill)
  const listing=el('div','listing')
  for(const id of [...new Set(deck.cards)].sort((a,b)=>cards[a].cost-cards[b].cost)){
    const count=deck.cards.filter(v=>v===id).length
    const card=face([id,id,cards[id].cost,cards[id].value],'library')
    if (count>1) card.append(el('div','copies numbers','×'+count))
    listing.append(card)
  }
  $('liner').replaceChildren(seat,listing)
}
function evidenceView(){
  const e=evidence.studies
  const s=e.live
  const details=$('methods')
  const p=v=>el('p','',v)
  const compare=$('comparison')
  for(const [title,v] of [['原有牌组',e.stock],['同费换牌',e.curve]]){
    const r=el('div','bar')
    const fill=el('i')
    const v1=percent(v.left,v.n)
    fill.style.setProperty('--v',v1)
    r.append(el('span','',title),fill,el('b','numbers',v1))
    compare.append(r)
  }
  compare.append(p('每组各打 '+fmt(e.stock.n)+' 局。换过牌的一侧少赢了 '+(e.stock.left-e.curve.left)+' 局。单牌强弱也跟着变了，这个差距里既有单张牌的影响，也有搭配的影响。'))
  const cells=$('facts')
  for(const [a,b] of [
    [percent(s.stage,s.plays),'的出牌直接点了台上的乐手'],
    [percent(s.other,s.stage),'的点唱用的是对方送上台的乐手'],
    [percent(s.behind15,s.n),'的胜者曾在接麦时落后至少十五颗心']
  ]){
    const item=el('article')
    item.append(el('b','numbers',a),p(b))
    cells.append(item)
  }
  cells.after(p('双方都由老练的电脑出牌，互换先后手，共打 '+fmt(s.n)+' 局。先唱一方赢了 '+percent(s.first,s.n)+'，后唱仍然稍占优势。'))
  const grid=(titles,rows)=>{
    const t=el('table')
    const line=(tag,cols)=>{
      const r=el('tr')
      for(const v of cols) r.append(el(tag,'',v))
      t.append(r)
    }
    line('th',titles)
    for(const a of rows) line('td',a)
    details.append(t)
  }
  details.append(p('六套牌两两相遇，每一场都让四位主唱轮流上阵。点唱次数只算直接点台上的乐手，不含唱片带来的重唱。开场已经在台上的乐手不属于任何一方。'))
  grid(['牌组','出场','场均唱片','场均点唱','胜率'],Object.entries(evidence.decks).map(([id,v])=>[sets[id].title,fmt(v.n),v.d,v.s,percent(v.wins,v.n)]))
  grid(['主唱','出场','场均技能','胜率'],Object.entries(evidence.leads).map(([id,v])=>[names[id],fmt(v.n),v.skill,percent(v.wins,v.n)]))
  const ids=Object.keys(leads)
  const swap=evidence.swaps
  details.append(p('另外取 '+fmt(swap.positions)+' 个开局，固定双方牌组、发牌、先后手和对手，只换左边的主唱。换过四位主唱，有 '+swap.changed+' 组出现不同胜者。每格各打 '+swap.leads.summer.decks.rush[1]+' 局。'))
  grid(['牌组',...ids.map(k=>names[k])],Object.keys(sets).map(id=>[sets[id].title,...ids.map(k=>percent(...swap.leads[k].decks[id]))]))
  details.append(p('另外几组使用乐队原配的主唱。下表给出左边一方的胜率。单步对手每次只挑当前最赚的一张牌，一种按净分差，另一种还要除以拍数。'))
  const rows=[['casual','老练','随性'],['expert','高手','老练'],['point','老练','单步分差'],['speed','老练','单步效率']]
  if(e.planner){
    rows.push(['planner','高手','三步分差'])
    details.append(p('三步分差和高手的试算设置相同。它只看这几步能拉开多少分，不考虑打完手里还剩什么、会给对方留下谁。'))
  }
  grid(['左边','右边','局数','左边胜率'],rows.map(([id,l,r])=>[l,r,fmt(e[id].n),percent(e[id].left,e[id].n)]))
  details.append(p('这些结果来自电脑对局。每组都让同一副起手分别先唱和后唱，组与组之间会用到相同的种子。测试内容不包括真人偏好和自由组牌的强度上限。'))
}
function view(name){
  for(const child of document.querySelectorAll('main>section')) child.hidden=child.id!==name
  for(const b of document.querySelectorAll('nav button')) {
    b.classList.toggle('active',b.dataset.view===name)
    if(b.dataset.view===name) b.setAttribute('aria-current','page')
    else b.removeAttribute('aria-current')
  }
  window.scrollTo(0,0)
}
document.addEventListener('click',e=>{
  const link=e.target.closest('[data-view]')
  if(link) view(link.dataset.view)
  if(selected!==null && (e.target===board || e.target.classList.contains('scene'))) focusTargets(null)
})
document.addEventListener('keydown',e=>{
  if($('desk').hidden || $('guide').open) return
  if(e.key==='Escape' && (selected!==null||current().offers.length||current().end)) previous()
})
$('reset').onclick=fresh
$('how').onclick=()=>$('guide').showModal()
lineup()
evidenceView()
paint()
view('desk')
})()
