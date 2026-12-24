(() => {
  const card=document.getElementById('bell-book')
  const get=id=>document.getElementById('bg-'+id)
  const labels={offer:'Find Domino',water:'Read the water',line:'Work the line',miss:'Cast again for free',sketch:'Domino · Three black dots',filed:'Sketch filed'}
  const signed=n=>n>0?'+'+n:String(n).replace('-','−')
  const span=(parent,text)=>{
    const node=document.createElement('span')
    node.textContent=text;parent.append(node)
    return node
  }
  let timeout
  function clear(){
    clearTimeout(timeout)
    card.hidden=true
    document.body.classList.remove('bg-visible')
    for(const n of card.querySelectorAll('div[id],span[id]'))n.replaceChildren()
    card.classList.remove('bg-catch','bg-skiff','bg-domino')
  }
  window.addEventListener('message',({data:m})=>{
    if(m?.type==='open'||m?.type==='hide'||(m?.data&&m.type!=='bell'&&['porch','corner','bell','mat','blue'].includes(m.type)))return clear()
    if(m?.type!=='bell')return
    clear()
    const v=m.data
    if(!document.body.hidden||!v?.practice||!Object.hasOwn(labels,v.stage))return
    const boat=v.route==='skiff'
    card.classList.toggle('bg-skiff',boat)
    card.classList.toggle('bg-catch',!!v.page||v.stage==='sketch')
    card.classList.toggle('bg-domino',v.page?.name==='Domino'||v.stage==='sketch')
    get('place').textContent=boat?'Button Key · First light':'Public pier · Sunset'
    get('id').textContent=v.id
    get('role').textContent=v.role
    get('caption').textContent=v.page?v.page.name+' · '+v.page.spot:
      v.stage==='line'?v.spot+' · Move '+v.step+' of 3':labels[v.stage]
    if(Array.isArray(v.spots))for(const s of v.spots){
      const row=document.createElement('div')
      row.className='bg-spot'
      span(row,s.place);span(row,s.sign)
      get('spots').append(row)
    }
    if(Number.isInteger(v.tension)){
      const log=Array.isArray(v.trail)?v.trail:[]
      const history=[2,...log.map(x=>x.result)].map(signedNumber=>String(signedNumber).replace('-','−')).join(' → ')
      get('pull').textContent='Tension '+history+(v.stage==='line'?(v.pull==null?'   ·   Awaiting call':'   ·   Pull '+signed(v.pull)):'')
      for(let i=0;i<=4;i++){
        const selected=Math.min(4,Math.max(0,v.tension))===i
        const mark=span(get('meter'),i===0?'Slack':i===4?'Slip':i)
        if(selected)mark.className=i===0||i===4?'bg-miss':'bg-current'
      }
    }
    get('line').textContent=v.line
    const actions=Array.isArray(v.actions)?v.actions:[]
    if(actions.length){
      const names=actions.map(a=>a.id)
      const help=names.map(id=>({give:'give −1',reel:'reel +1',hold:'hold 0'}[id]||id)).join(' · ')
      get('actions').textContent=(v.paired?'Face partner   •   ':'')+'/bell '+help
    }
    const status={checking:'Ivy checking',aboard:v.seats+'/2 aboard',moored:'Moored'}
    get('status').textContent=v.hull?v.hull+' · '+status[v.status]:v.page?(v.page.copy?'Gus’s copy':'Private sketch'):'Gus’s book'
    card.hidden=false;document.body.classList.add('bg-visible')
    timeout=setTimeout(clear,v.page?12250:6250)
  })
})()
