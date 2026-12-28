'use strict';
const paths = {{paths}};
const pics = {{images}};
const routes = document.querySelectorAll('[data-route]');
const choices = [
  '阿星留在右边。霜姐让豆包和泡泡唱，又叫来了阿星。滚滚的硬币是反面，她拿到九颗心。',
  '大声留在中间。霜姐直接让滚滚找大声，一下叫来两位邻居。这次硬币是正面，她拿到十四颗心。'
];
function photo(id) {
  const img=new Image();
  img.src=pics[id].src;
  img.alt='';
  return img;
}
function choose(index) {
  const [mine,theirs]=paths[index];
  for (const btn of routes) btn.setAttribute('aria-pressed',String(Number(btn.dataset.route)===index));
  const people=mine.stage.map(id=>{
    const f=document.createElement('figure');
    const caption=document.createElement('figcaption');
    if (id===mine.lead) f.className='stays';
    caption.textContent=pics[id].name;
    f.append(photo(id),caption);
    return f;
  });
  document.querySelector('#cast').replaceChildren(...people);
  document.querySelector('#score').innerHTML='我 <b class="me">'+theirs.hearts[0]+'</b> <span>–</span> <b class="them">'+theirs.hearts[1]+'</b> 霜姐';
  document.querySelector('#outcome').textContent=choices[index];
}
for (const btn of routes) {
  const i=Number(btn.dataset.route);
  const turn=paths[i][0];
  btn.querySelector('.faces').append(photo(turn.lead),photo(turn.partner));
  btn.addEventListener('click',()=>choose(i));
}
choose(0);
const old = document.querySelector('#oldBoard');
const stills=[old.cloneNode(),...document.querySelector('#oldpics').content.querySelectorAll('img')];
const tabs=document.querySelectorAll('[data-example]');
for (const btn of tabs) btn.addEventListener('click',()=>{
  for (const tab of tabs) tab.setAttribute('aria-pressed',String(tab===btn));
  for (const note of document.querySelectorAll('[data-story]')) note.hidden=note.dataset.story!==btn.dataset.example;
  const current=stills[Number(btn.dataset.example)];
  old.src=current.src;
  old.alt=current.alt;
});
const zoom=document.querySelector('#zoom');
for (const btn of document.querySelectorAll('.shot')) btn.addEventListener('click',()=>{
  const target=zoom.querySelector('img'), original=btn.querySelector('img');
  target.src=original.src;
  target.alt=original.alt;
  zoom.showModal();
});
zoom.addEventListener('click',()=>zoom.close());
