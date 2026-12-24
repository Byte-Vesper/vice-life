(() => {
  const card=document.getElementById('corner-pie')
  const get=id=>document.getElementById('cr-'+id)
  const labels={invite:'Supper for two',corner:'First cut',middle:'Tray locked',label:'Change of plans',box:'Dani’s box',done:'Order complete'}
  const inks={
    Peppers:'<path d="M-8 2Q-3-10 4-6T7 3Q2-1-5 6Z" fill="#c63822" stroke="#9d301b"/><path d="M-4 0Q-1-5 3-4" fill="none" stroke="#ff9870" stroke-width="2"/>',
    Basil:'<path d="M-9 5Q-9-8 8-6Q9 7-9 5Z" fill="#347249" stroke="#225938"/><path d="M-9 5L4-3" stroke="#a5c263" stroke-width="1.5"/>',
    Mushrooms:'<path d="M-3-2H3L4 7H-4Z" fill="#fff3c5" stroke="#845634"/><path d="M-9 1C-8-11 8-11 9 1Q0 3-9 1Z" fill="#a06242" stroke="#78482d"/><path d="M-6-2L-2-5" stroke="#ffd195" stroke-width="2"/>',
    Corn:'<g fill="#ffdf3d" stroke="#b96a1a"><rect x="-8" y="-7" width="8" height="8" rx="3"/><rect x="1" y="-5" width="8" height="8" rx="3"/><rect x="-5" y="2" width="8" height="8" rx="3"/></g>'
  }
  // Only static drawing fragments and numeric coordinates enter the SVG.
  function piece(letter,topping,v){
    const cell=document.createElement('div')
    const cut=letter===v.della?'Della':letter===v.dani?'Dani':''
    cell.className='cr-piece'+(letter===v.hot?' cr-hot':'')+(cut?' cr-cut':'')
    cell.setAttribute('aria-label',[letter,topping,letter===v.hot?'hot':'',cut].filter(Boolean).join(' '))
    const paint=[[44,13,32],[66,28,-19],[83,12,72],[40,36,-43],[88,37,16]]
      .map(([x,y,r])=>'<g transform="translate('+x+' '+y+') rotate('+(r+letter.charCodeAt(0)%4*24)+')">'+inks[topping]+'</g>').join('')
    cell.innerHTML='<svg viewBox="0 0 100 50" aria-hidden="true"><rect width="100" height="50" rx="5" fill="#d58335"/><rect x="3" y="3" width="94" height="44" rx="6" fill="#ffcc73" stroke="#bd5b23"/><path fill="#ffeb9d" d="M6 9Q19 4 32 10T57 7T94 10V39Q75 34 60 43T23 39L7 43Z"/><g fill="#b54e23"><circle cx="28" cy="11" r="2"/><circle cx="55" cy="30" r="2"/><circle cx="73" cy="9" r="2"/><circle cx="22" cy="38" r="2"/><circle cx="79" cy="35" r="1.5"/></g>'+paint+'</svg>'
    const marker=document.createElement('span')
    marker.textContent=letter
    cell.append(marker)
    if(cut){
      const name=document.createElement('em')
      name.textContent=cut;cell.append(name)
    }
    return cell
  }
  function order(a,b){
    const r=document.createElement('div')
    r.className='cr-order'
    for(const text of [a,b]){
      const field=document.createElement('span')
      field.textContent=text;r.append(field)
    }
    get('notes').append(r)
  }
  let timeout
  function clear(){
    clearTimeout(timeout)
    card.hidden=true
    document.body.classList.remove('cr-visible')
    for(const el of card.querySelectorAll('[id]'))el.replaceChildren()
  }
  window.addEventListener('message',({data:m})=>{
    if(m?.type==='open'||m?.type==='hide'||(m?.data&&m.type!=='corner'&&['porch','corner','bell','mat','blue'].includes(m.type)))return clear()
    if(m?.type!=='corner')return
    clear()
    const v=m.data
    if(!document.body.hidden||!v?.practice||!Object.hasOwn(labels,v.stage))return
    get('title').textContent='Save me a corner'
    get('role').textContent=v.recipe+' pie · '+v.role
    get('step').textContent=labels[v.stage]
    get('oven').textContent=v.hot?'Hot spot '+v.hot:v.pickup==='counter'?'Public counter':v.pickup==='visit'?'One visit':''
    get('tray').hidden=!v.hot
    if(v.hot){
      if(!Array.isArray(v.toppings)||v.toppings.length!==2||!v.toppings.every(t=>Object.hasOwn(inks,t)))return
      for(const [i,letters] of ['ABC','DEF'].entries()){
        const row=document.createElement('div')
        row.className='cr-row'
        for(const l of letters)row.append(piece(l,v.toppings[i],v))
        get('tray').append(row)
      }
      order('ABC · '+v.toppings[0],'DEF · '+v.toppings[1])
      if(Array.isArray(v.orders)){
        order('Della · Crisp corner',v.orders[0])
        order('Dani · Soft middle',v.orders[1])
      }else order('Order tickets','With your partner')
    }else if(v.stage==='box'){
      order('Della','Plate served')
      order('Dani · '+v.box,v.topping+' to go')
    }else if(v.receipt){
      order('Della · '+v.receipt.plate,'Plate served')
      order('Dani · '+v.receipt.box,v.receipt.returned?'Back with cook':'Box collected')
    }else if(v.stage==='invite'){
      order('Practice ingredients',v.recipe==='Market'?'$12 · Cook pays':'Pantry · Free')
    }
    const verbs=Array.isArray(v.actions)?v.actions.map(a=>a.id):[]
    get('line').textContent=v.feedback||v.line
    get('line').classList.toggle('cr-error',!!v.feedback)
    const intro=v.paired&&verbs.length?'Face your partner':v.assist?'Rosa can help':''
    const help=verbs.length?'/corner '+verbs.join(' · '):''
    get('hint').textContent=[intro,help].filter(Boolean).join('  •  ')
    get('total').textContent=Number.isInteger(v.left)?'Practice · $'+v.left+' left':'Practice only'
    get('id').textContent='Ticket '+v.number
    document.body.classList.add('cr-visible')
    card.hidden=false
    timeout=setTimeout(clear,v.receipt?10250:6250)
  })
})()
