'use strict';
const $=id=>document.getElementById(id), lines=['left','middle','right'];
const list=x=>Array.isArray(x)?x:[];
const el=(parent,tag,value,cls)=>{
  const x=document.createElement(tag);
  if(value!=null)x.textContent=value;
  if(cls)x.className=cls;
  parent.append(x);return x;
};
const scene=$('scene'),choice=$('choices'),clue=$('clue'),note=$('note');
let current=null,waiting=false,armed=null;
async function post(route,data={}){
  try{
    const r=await fetch('/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)});
    return (await r.json()).ok===true;
  }catch{return false}
}
const risky=new Set(['skip','leave','finish','forget','alone']);
function submit(a,index,v,b){
  if(waiting||v!==current)return;
  if(risky.has(a.action)&&armed!==index){
    draw(v);armed=index;
    const confirm=choice.querySelector('[data-index="'+index+'"]');
    confirm.textContent='Confirm · '+a.label;confirm.focus();return;
  }
  armed=null;waiting=true;note.textContent='Checking your turn…';
  post('sunsetAct',{index,ticket:v.request_id}).then(ok=>{
    if(current===v&&!ok){waiting=false;note.textContent='Refresh to check the saved turn.'}
  });
}
function diagram(v){
  if(!v.frame)return;
  const rack=el(scene,'div',null,'rack');
  const stat=el(rack,'div',null,'stat');
  el(stat,'span','BALL '+v.ball+' OF 2','sub');
  el(stat,'b',v.mine===undefined?'Turn saved':v.mine?'Your throw':'Their throw');
  el(stat,'span',list(v.pins).length+' standing');
  const pins=el(rack,'div',null,'pins');
  for(const row of [[7,8,9,10],[4,5,6],[2,3],[1]]){
    const group=el(pins,'div',null,'pinrow');
    for(const n of row){
      const up=list(v.pins).includes(n);
      const pin=el(group,'span',n,up?'pin':'pin down');
      pin.setAttribute('aria-label','Pin '+n+(up?' standing':' down'));
    }
  }
}
function preview(values){
  for(const p of scene.querySelectorAll('.pin'))p.classList.toggle('path',!p.classList.contains('down')&&list(values).includes(Number(p.textContent)));
}
function booth(v){
  const clip=v.panel==='clip';
  const box=el(scene,'div',null,'booth '+(v.result||'')+(clip?' news':''));
  const art=el(box,'div',null,'illustration');
  art.append($('stub-art').content.cloneNode(true));
  if(v.number)el(art,'b',v.number,'digit');
  const story=el(box, 'div',null,'story');
  const stamp=clip?'Vice City Chronicle':v.result?'NELL’S  /  FINAL EDITION':v.role==='caller'?'PENCIL RUBBING':v.role==='bowler'?'RETURN TICKET':'SPLIT PALM LANES';
  el(story,'span',stamp,'mast');
  const title=v.headline||({remember:'One got away.',offer:'A second chance.',files:'The stub box',file:'Nell’s copy',remove:'Last call.',bonus:v.number?'Pin '+v.number:'One ball.',result:v.result==='hit'?'Make a wish.':'Meet the new hire.'})[v.panel];
  el(story,'b',title||'Nell’s booth');
  if(v.role==='caller'&&v.number){
    const deck=el(story,'div',null,'deck');
    deck.setAttribute('aria-label','Only pin '+v.number+' is standing');
    for(const row of [[7,8,9,10],[4,5,6],[2,3],[1]]){
      const strip=el(deck,'div');
      for(const pin of row)el(strip,'span',pin===v.number?v.number:'',pin===v.number?'up':'empty');
    }
  }
  const tag=v.result?'Original '+v.original+'/30  ·  '+(v.result==='hit'?'HIT':'MISS'):v.role==='caller'?'Call it for your partner':v.role==='bowler'?'Pick a return line':'For the two of you';
  el(story,'span',tag,'booth-tag');
}
function draw(v){
  const previous=current;
  const held=document.activeElement?.dataset?.key;
  current=v;waiting=false;armed=null;
  scene.replaceChildren();clue.replaceChildren();choice.replaceChildren();
  $('title').textContent=v.title;
  $('eyebrow').textContent=v.frame?'RACK '+v.frame+' OF 3   /   '+(v.friend?'WITH '+v.friend:'SOLO'):(v.phase==='lobby'?'NELL’S INVITATIONS':'THE SECOND SUNSET  /  '+(v.friend||'SOLO'));
  scene.className=(v.phase==='pier'&&!v.sign)||(v.phase==='lobby'&&v.album?.art==='water')?'day':'';
  if(v.frame||v.phase==='pier'){
    const score=el(scene,'div',null,'numbers');
    for(let i=1;i<=3;i++){
      const f=list(v.frames)[i-1];
      const cell=el(score,'div','F'+i,'frame'+(v.frame===i?' live':''));
      el(cell,'strong',f?(f.points===10?'★ 10':f.points):'–');
    }
    el(el(score,'div','PTS','frame'),'strong',v.score??0);
  }
  if(v.phase==='club'){
    $('eyebrow').textContent='LITTLE WAKE DINER   /   PRIVATE BOOTH';
    booth(v);
  }else if(v.frame)diagram(v);
  else if(v.phase==='pier'||v.phase==='lobby'){
    scene.append($('harbor').content.cloneNode(true));
    if(v.shared)el(scene,'div','Two stars on the marquee · '+v.score+' points','slip');
    else if(v.phase==='pier')el(scene,'div',v.sign?'One more sunset.':'At the water’s edge.','slip');
    else if(v.album)el(scene,'div','My postcard · '+(v.album.art==='orange'?'Neon on the bay':'Harbor view')+(v.album.score!=null?' · '+v.album.score+'/30':''),'slip');
  }else{
    const slip=el(scene,'div',v.phase==='talk'?list(v.lines)[0]:'Sandwiches for the road','slip');
    el(slip,'small','LITTLE WAKE DINER   /   ON THE HOUSE');
  }
  if(v.message&&v.mine===undefined)el(clue,'div',v.message,'message');
  for(const text of list(v.lines).slice(v.phase==='talk'?1:0)){
    if(v.phase==='club' && (text.startsWith('Original ')||text.startsWith('Vice City Chronicle')||text.startsWith('Private booth copy')))continue;
    el(clue,'div',text,'quote');
  }
  for(const [kind,title] of [['open','Opening line · pins left up'],['spare','Return line · pins within reach']]){
    if(!v[kind])continue;
    el(clue,'span',title,'chip');
    const line=el(clue,'div',null,'clueline');
    for(const l of lines){
      const slot=el(line,'span',l[0].toUpperCase()+l.slice(1));
      el(slot,'b',v[kind][l].join(' '));
    }
  }
  if(v.pointer)el(clue,'div','On the rail · '+v.pointer,'pointer');
  note.textContent=v.notice||'';
  const options=list(v.actions).map((a,i)=>({...a,index:i+1}));
  for(const category of ['roll','point','main','quiet']){
    const group=options.filter(a=>(a.action==='clubRoll'?'roll':['clubTrash','clubDown','clubLater','clubErase'].includes(a.action)?'quiet':a.action==='roll'||a.action==='point'?a.action: risky.has(a.action)||a.action==='pause'?'quiet':'main')===category);
    if(!group.length)continue;
    const wrap=['roll','point'].includes(category)||category==='quiet'&&group.length===3?el(choice,'div',null,'group'):choice;
    for(const a of group){
      const b=el(wrap,'button',a.label,category==='quiet'?'quiet':category==='roll'||['clubYes','clubPoint','clubOpen'].includes(a.action)||category==='main'&&group.length<=2?'primary':'');
      b.dataset.index=a.index;b.dataset.key=a.action+'-'+a.choice;
      if(group.length===1)b.classList.add('full');
      if(a.action==='pass'){b.classList.remove('primary');b.classList.add('pass')}
      b.onclick=()=>submit(a,a.index,v,b);
      if(category==='roll'||category==='point'){
        const path=v[v.role==='spare'||v.role==='both'&&v.ball===2?'spare':'open'];
        b.onmouseenter=b.onfocus=()=>preview(path?.[a.choice]);
        b.onmouseleave=b.onblur=()=>preview(null);
      }
    }
  }
  const restore=[...choice.querySelectorAll('button')].find(b=>b.dataset.key===held);
  if(previous&&v.revision===previous.revision&&v.session===previous.session&&restore)restore.focus();
  else{$('inside').scrollTop=0;$('inside').focus({preventScroll:true})}
}
$('close').onclick=()=>post('sunsetClose');
$('read').onclick=()=>post('sunsetAct',{refresh:true});
window.addEventListener('keydown',e=>{
  if(document.body.hidden||e.repeat)return;
  if(e.key==='Escape'){e.preventDefault();$('close').click();return}
  if(!['ArrowUp','ArrowLeft','ArrowDown','ArrowRight','Tab'].includes(e.key))return;
  e.preventDefault();
  const bs=[...choice.querySelectorAll('button'),$('read'),$('close')];
  const last=bs.indexOf(document.activeElement),back=e.shiftKey||/Up|Left/.test(e.key);
  bs[last<0?0:(last+(back?-1:1)+bs.length)%bs.length].focus();
});
window.addEventListener('message',({data:d})=>{
  if(d.type==='hide'){document.body.hidden=true;current=null;choice.replaceChildren();clue.replaceChildren();scene.replaceChildren();note.textContent=''}
  else if(d.type==='open'){document.body.hidden=false;note.textContent='Reading the saved card…';$('title').textContent='The Second Sunset';$('eyebrow').textContent='FREE PLAY'}
  else if(d.type==='view'&&!document.body.hidden)draw(d.data);
  else if(d.type==='retry'){note.textContent='Refresh to check your saved turn.';waiting=false}
});
