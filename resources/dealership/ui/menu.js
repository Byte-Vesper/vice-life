'use strict';
const el=id=>document.getElementById(id), money=n=>'$'+Number(n).toLocaleString('en-US');
let state=null;
const post=async(name)=>{
  const response=await fetch(`https://${GetParentResourceName()}/${name}`,{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'});
  if(!response.ok)throw Error('Connection unavailable');
  return response.json();
};
function message(text){el('status').textContent=text;}
function render(){
  const list=el('cars');list.replaceChildren();
  if(!state||state.error){message(state?.error||'Loading catalog…');return;}
  el('dealer').textContent='Vice Life showroom';
  el('location').textContent=state.distance!=null?`Nearest default dealer is ${state.dealer}, ${state.distance} m away. Custom map markers may differ.`:'Browse vehicles and dealership reference prices.';
  el('balance').textContent=money(state.cash);el('garage').textContent='Server wallet';
  for(const car of state.cars){
    if(el('category').value&&car.category!==el('category').value)continue;
    if(!car.name.toLowerCase().includes(el('search').value.toLowerCase()))continue;
    const card=document.createElement('article');card.className='car';
    const title=document.createElement('h2');title.textContent=car.name;
    const cat=document.createElement('p');cat.textContent=car.category;
    const price=document.createElement('strong');price.textContent=money(car.price);
    const button=document.createElement('button');button.textContent='View details';
    button.onclick=()=>{
      el('confirm-title').textContent=car.name;
      el('confirm-info').textContent=`Reference price ${money(car.price)}. Your wallet is ${money(state.cash)}. ${state.cash>=car.price?'This reference price is within your balance.':'You need '+money(car.price-state.cash)+' more at this reference price.'}`;
      el('command').value='/buy '+car.name;
      el('confirm').hidden=false;el('cancel').focus();
    };
    card.append(title,cat,price,button);list.append(card);
  }
  if(!list.children.length)message('No vehicles match your filters.');
}
function apply(next){
  state=next;
  if(state&&!state.error&&(!Array.isArray(state.cars)||typeof state.cash!=='number'))state={error:'The server returned an invalid catalog. Refresh to retry.'};
  const category=el('category'),old=category.value;category.replaceChildren(new Option('All vehicles',''));
  for(const cat of [...new Set((state&&!state.error?state.cars:[]).map(c=>c.category))].sort())category.add(new Option(cat,cat));
  category.value=old;render();
}
function close(){el('panel').hidden=true;el('confirm').hidden=true;post('close').catch(()=>message('Could not release focus. Press Ctrl+Shift+F8.'));}
el('close').onclick=close;el('cancel').onclick=()=>{el('confirm').hidden=true;};
el('command').onclick=()=>el('command').select();
el('category').onchange=()=>{message('Menu purchasing is pending a supported purchase API.');render();};
el('search').oninput=el('category').onchange;
el('refresh').onclick=()=>{el('confirm').hidden=true;message('Refreshing…');post('refresh').catch(()=>message('Refresh failed. Try again.'));};
window.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();if(!el('confirm').hidden)el('cancel').click();else close();}});
window.addEventListener('message',({data})=>{
  if(data?.type==='dealer-close')el('panel').hidden=true;
  if(data?.type==='dealer-loading'){state=null;el('panel').hidden=false;el('confirm').hidden=true;el('balance').textContent='—';el('garage').textContent='';render();}
  if(data?.type==='dealer-state'){apply(data.state);if(state&&!state.error)message('Menu purchasing is pending a supported purchase API. Use vehicle details for the existing /buy command.');}
});
