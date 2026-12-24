(() => {
  const card=document.getElementById('pm-card')
  const write=(id,text)=>{document.getElementById('pm-'+id).textContent=text||''}
  const titles={offer:'Meet Pockets',helper:'One walk with Pockets',mat:'Find a quiet spot',
    home:'Pockets is home',clinic:'Palm Street Clinic',walk:'One lead, one walk',
    hold:'Resting with Jules',refuge:'Back at Porchlight'}
  let timeout
  function close(){
    clearTimeout(timeout)
    card.hidden=true
    card.className=''
    document.body.classList.remove('pm-active')
    for(const id of ['id','where','title','line','note','choices'])write(id)
  }
  window.addEventListener('message',({data:m})=>{
    if(m?.type==='open'||m?.type==='hide'||(m?.data&&m.type!=='mat'&&['porch','corner','bell','mat','blue'].includes(m.type)))return close()
    if(m?.type!=='mat')return
    close()
    const v=m.data
    if(!document.body.hidden||!v?.practice||!Object.hasOwn(titles,v.stage))return
    const rain=v.weather==='rain'
    const first=v.greeting==='first',second=v.greeting==='second'
    card.classList.toggle('pm-wet',rain)
    card.classList.toggle('pm-first',first)
    card.classList.toggle('pm-second',second)
    const offset=v.stage==='home'&&!v.greeting?(v.spot==='bench'?-66:62):0
    document.getElementById('pm-dog').setAttribute('transform','translate('+offset+' 0)')
    write('id',v.number?'Pockets · '+v.number:'Pockets')
    write('where',v.weather?v.site+'   ·   '+(rain?'Rainy evening':'Bright morning'):'One ear up · Sandy coat')
    write('title',first?'One blue slipper':second?'The other slipper':titles[v.stage])
    write('line',v.line)
    write('note',v.note)
    if(v.actions?.length&&!v.greeting)write('choices',v.paired?'Face your partner to choose   ·   /pockets help':'/pockets '+v.actions.map(a=>a.id).join('  ·  '))
    card.hidden=false
    document.body.classList.add('pm-active')
    timeout=setTimeout(close,12250)
  })
})()
