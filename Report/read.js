'use strict';
const byId = id => document.getElementById(id);
const data = JSON.parse(byId('data').textContent);
const {names, images, after, before, fork, sets} = data;
const img = (id, alt='') => `<img src="${images[id]}" alt="${alt}" draggable="false">`;
const namesOf = ids => ids.map(id=>names[id]).join('、');
const digits = ['零','一','二','三','四','五','六','七'];
const rating = (v,side=0) => 100*(v.wins[side]+.5*(v.wins[2]||0))/v.n;
const pct = n => (Math.round((n+1e-9)*10)/10).toFixed(1)+'%';
const pressed = (group, key) => {
  for (const b of byId(group).querySelectorAll('button')) b.setAttribute('aria-pressed', String(b.dataset.id === String(key)));
};
const delegated = (group, handler) => byId(group).addEventListener('click',e=>{
  const b=e.target.closest('button');
  if (b) handler(b.dataset.id);
});

const copy = {
  lion:'火山留在台上，帮不了阿酷请嘉宾。他让闪闪和樱桃合唱，靠双双翻倍，只追回 8 颗心。',
  dots:'你的硬币落了反面。阿酷接过滚滚，下一枚却是正面。他手里还有双双，这首就拿了 14 颗心。',
  otter:'你没请来嘉宾。阿酷用大声接走拿铁，卷毛和虹姐都来了。八个人唱完，闪闪又多送了 6 颗心。'
};
const lines = {lion:'留在手里请嘉宾',dots:'正面多收五颗心',otter:'正面请两位嘉宾'};
const forks = fork.branches.slice(0,3);
byId('pick').innerHTML = forks.map(([a]) => `<button aria-pressed="false" data-id="${a.lead}">
  ${img(a.lead)}<b>${names[a.lead]}</b><small>${lines[a.lead]}</small>
  </button>`).join('');
function choose(id) {
  pressed('pick',id);
  const line = forks.find(v=>v[0].lead===id);
  if(!line) {
    byId('answer').innerHTML = `<div class="rest"><div>${img('fox')}<b>小焰等谁来唱？</b></div>
      <p>点一位主唱，看看阿酷怎么接。他手里有${namesOf(fork.known)}。</p></div>`;
    return;
  }
  const [a,b] = line;
  byId('answer').innerHTML = `<div class="ticket">
    <div class="reply"><div class="pair">${img(b.lead)}${img(b.partner)}</div>
    <span>阿酷选了<br><strong>${names[b.lead]}和${names[b.partner]}</strong></span>
    <b class="nums" aria-label="比分 ${b.hearts.join(' 比 ')}">${b.hearts[0]} <i>–</i> ${b.hearts[1]}</b></div>
    <p>${copy[a.lead]}</p></div>`;
}
delegated('pick', choose);
choose('');
byId('players').innerHTML = [
  ['twin','别再叫人了。','双双留在手里时，两个人唱就能翻倍。再拉一位，反倒少赚。'],
  ['host','后台还有谁？','闪闪给每位嘉宾加三颗心。多来一位，连锁反应就可能多走一步。'],
  ['koi','再抛一次。','锦鲤会把这一首的第一个反面翻过来。现在我敢带拿铁出门了。'],
  ['lion','把最后一位也叫上。','火山等全场都唱了才请两位嘉宾。要是闪闪也在手里，就更热闹了。']
].map(([id,h,t])=>`<article>${img(id)}<h3>${h}</h3><p>${t}</p></article>`).join('');
const portraits = {jam:'flame',ace:'nova',groove:'tofu'};
const notes = [
  ['我把闪闪送走了。','开头我抢了锦鲤，没想到阿酷一曲就把比分打成 0 比 19。后来我看见他手里的樱桃、泡泡和滚滚，先拿走双双。倒数第二首，卷毛来挑人，我舍得换掉闪闪了。小焰和泡泡留到最后，两个人刚好够。',7,'opening','回看开局'],
  ['攒了六首，还是晚了。','我一直把慢慢捏在手里。等到第七首，他已经攒了 12 颗心。和樱桃唱，再由双双翻倍，一次拿到 32 颗。可霜姐已经有 96 颗。下一把，我决定让慢慢早两首上台。',7],
  ['最后来了七位嘉宾。','我很早就拿到了锦鲤，却把拿铁留到最后。等闪闪也在手里，才等到台上的啾啾。啾啾学拿铁，乌龙又学一遍。卷毛让我从手里挑人，我挑了磁带。七位嘉宾来齐，光是闪闪就送了 21 颗心。',7,'peak','看拿到 47 颗心的那一刻'],
  ['领先到最后一首。','小满一早就拿下双双。小焰和泡泡唱完，比分变成 21 比 5。轮到最后一轮，小满把大牙留给了毛豆。大声和阿鸽带着全场一起唱，毛豆反超了两颗心。',7],
  ['从 8 比 34 追上来。','小满先让泡泡和锦鲤唱二人曲。下一首慢慢配刺头，双双帮这一对拿了 22 颗心。轮到刺头当主唱时，他找了八拍。接下来三首，全都触发了锦鲤和火山。',4],
  ['两个人唱出 24 颗心。','第三轮，小满落后 11 颗。啾啾跟滚滚学抛硬币，锦鲤救回一次反面。两次都拿了奖励，双双再翻倍。霜姐后来也让慢慢和小焰合唱，可没能把这 24 颗心追回去。',3],
  ['提前两首，还差七颗。','前四手跟上次一样。打到 21 比 71，我把慢慢交给泡泡，两个人唱出 26 颗心。最后又请乌龙模仿米粒，叫来暴龙。分差从 50 颗缩到 7 颗，还是没追上。',5],
  ['拿走八拍，丢了开场。','这次我先抢八拍，打算下一轮拿锦鲤。轮到霜姐，她把年糕、拿铁和滚滚都叫上了台。第二次轮到我时，已经是 4 比 41。后来我用慢慢和啾啾拿了 14 颗，没能补上开头那个大坑。',2],
  ['最后一枚硬币。','大牙站在最右边，右边没人。正好让小焰唱二人曲。下一首小焰和啾啾又拿了 10 颗心。最后我还差 13 颗，米粒请来叮当。手里留着锦鲤，我敢选这枚硬币。大声叫来泡泡和火山，这首正好拿到 14 颗。',7,'win','看最后一次请嘉宾']
];
const order = [2,0,1,4,3,5];
byId('shows').innerHTML = order.map(i=>{
  const g=sets[i];
  return `<button data-id="${i}">${img(portraits[g.rival])}<span>${g.watch?'小满':'我'}对${names[g.rival]}</span></button>`;
}).join('');
const runs=[...sets,...data.redos];
byId('redos').innerHTML=['第一次','慢慢提前唱','先抢八拍','先找小焰'].map((txt,k)=>`<button data-id="${[1,6,7,8][k]}">${txt}</button>`).join('');
delegated('redos',showAt);
let current;
let points;
function drawGraph(round) {
  const high = Math.max(...points.flat(),1);
  const x = i => 46+i*76;
  const y = value => 153-value/high*132;
  const grid=[0,1,2].map(i=>`<line x1="22" x2="526" y1="${21+66*i}" y2="${21+66*i}" stroke="#fff1db29" stroke-dasharray="3 6"/>`).join('');
  const series = [0,1].map(side=>{
    const color=side?'#59f0d4':'#ff497f';
    return `<polyline fill="none" stroke="${color}" stroke-width="4" stroke-linecap="round" stroke-linejoin="round" points="${points.map((p,i)=>x(i)+','+y(p[side])).join(' ')}"/>`
      +points.map((p,i)=>`<circle stroke="${color}" stroke-width="3" fill="${i===round-1?color:'#211433'}" cx="${x(i)}" cy="${y(p[side])}" r="${i===round-1?7:4}"/>`).join('');
  });
  const focus = `<rect x="${x(round-1)-21}" width="42" y="6" height="164" rx="13" fill="#fff4df15"/>`;
  const hot=points.map((p,i)=>`<rect x="${x(i)-36}" y="0" height="175" width="72" fill="transparent" data-round="${i+1}"><title>第${digits[i+1]}轮 ${p.join(' 比 ')}</title></rect>`).join('');
  const desc=points.map((p,i)=>digits[i+1]+'轮 '+p.join(' 比 ')).join('，');
  byId('graph').innerHTML=`<svg role="img" aria-label="${desc}" viewBox="8 0 532 176">${focus}${grid}${series.join('')}${hot}</svg>`;
}
function roundAt(number) {
  const n=Number(number);
  const g=runs[current];
  const segment=g.steps.slice(2*n-2,2*n);
  const who=segment.findIndex(t=>t.who===0);
  const p=segment[who];
  const rival=segment[1-who];
  const prior=g.steps[2*n-3+who]?.score||[0,0];
  const delta=p.score[0]-prior[0];
  const pair=points[n-1];
  byId('left').innerHTML=`${g.watch?'小满':'我'} <b>${pair[0]}</b>`;
  byId('right').innerHTML=`<b>${pair[1]}</b> ${names[g.rival]}`;
  const band=p.held.map(id=>`<div class="person ${id===p.lead?'chosen':''}">${img(id)}<span>${names[id]}</span></div>`).join('');
  byId('song').innerHTML=`<div class="hand">${band}</div>
    <div class="pairing"><div>第${digits[n]}首<span>${g.watch?'小满':'我'}的手牌</span></div>
    <strong>${names[p.lead]}和${names[p.partner]} <i>+${delta}</i></strong>
    <p>${names[g.rival]}选了${names[rival.lead]}和${names[rival.partner]}</p></div>`;
  pressed('rounds',n);
  drawGraph(n);
}
function showAt(index) {
  current = Number(index);
  const g=runs[current], [title,copy,focus,pic,label]=notes[current];
  pressed('shows',current>=6?1:current);
  byId('redos').hidden=current!==1 && current<6;
  pressed('redos',current);
  points=g.steps.filter((s,i)=>i%2===1).map(s=>s.score);
  byId('match').innerHTML=`<span>终场</span> <b>${g.end[0]} <i>–</i> ${g.end[1]}</b>`;
  byId('moment').textContent=title;
  byId('recap').textContent=copy;
  byId('photo').hidden = !pic;
  byId('photo').dataset.frame=pic||'';
  byId('photo').textContent=(label||'')+' ↗';
  byId('rounds').innerHTML=points.map((_,i)=>`<button data-id="${i+1}" aria-label="第${digits[i+1]}轮">${i+1}</button>`).join('');
  roundAt(focus);
}
delegated('shows',showAt);
delegated('rounds',roundAt);
byId('graph').addEventListener('click',e=>{if(e.target.dataset.round) roundAt(e.target.dataset.round)});
showAt(order[0]);
const op = data.options;
const firstMove=sets[0].steps[0];
byId('moves').innerHTML=[
  ['flame','毛豆',op.jam],['tofu','阿酷',op.groove],['nova','霜姐',op.ace],['player','我',[firstMove.lead,firstMove.partner]]
].map(([id,label,p])=>`<div class="move">${img(id)}<b>${label}</b><span>${names[p[0]]}找</span>${img(p[1])}<b>${names[p[1]]}</b></div>`).join('');
byId('compare').innerHTML=[['crowd','找最多人合唱'],['now','只看这一首能拉开多少分']].map(([id,label])=>`<div class="meter"><h4>${label}</h4>${[before,after].map((d,k)=>`<div class="bar" aria-label="${k?'新版':'旧版'}"><span style="width:${rating(d[id])*1.58}%"></span>${pct(rating(d[id]))}</div>`).join('')}</div>`).join('');
const a=before.mirror,b=after.mirror;
byId('metrics').innerHTML=[
  ['每局最高的单曲得分，中位数',a.maxima[2],b.maxima[2]],
  ['拿到至少 9 颗心的歌里，两三个人唱的占比',pct(100*a.fewbig/a.big),pct(100*b.fewbig/b.big)],
  ['终场分差，中位数',a.gaps[2],b.gaps[2]],
  ['歌还没唱完就结束的局数',a.unresolved,0]
].map(v=>`<tr><th scope="row">${v[0]}</th><td>${v[1]}</td><td>${v[2]}</td></tr>`).join('');
for(const [id,k,side] of [['ignore','band',0],['reply','reply',0],['two','two',0],['jg','jg',1],['ag','ag',1],['ja','ja',1]]) {
  byId(id).textContent=pct(rating(after[k],side));
}
byId('first').textContent=pct(['jam','flow','expert'].reduce((n,k)=>n+rating(after[k]),0)/3);
const dialog = byId('photoView');
document.addEventListener('click',e=>{
  const trigger=e.target.closest('button[data-frame]');
  if(!trigger) return;
  byId('board').src=data.frames[trigger.dataset.frame];
  byId('board').alt=trigger.textContent.replace('↗','')+'，游戏实机截图';
  dialog.showModal();
});
byId('dismiss').onclick=()=>dialog.close();
dialog.onclick=e=>{if(e.target===dialog)dialog.close()};
