(() => {
  const card=document.getElementById('pl-blue')
  const write=(id,value)=>{document.getElementById('pb-'+id).textContent=value||''}
  const titles={offer:'An orange cat named Blue',search:'The family photo',ready:'One good match',
    checking:'On the line with Jules',filed:'Blue made it home'}
  let timer
  function close(){
    clearTimeout(timer)
    card.hidden=true
    card.className=''
    document.body.classList.remove('pb-active')
    for(const id of ['role','heading','line','note','action','caption','print','courier','baker'])write(id)
  }
  window.addEventListener('message',({data:m})=>{
    if(m?.type==='open'||m?.type==='hide'||(m?.data&&m.type!=='blue'&&['porch','corner','bell','mat','blue'].includes(m.type)))return close()
    if(m?.type!=='blue')return
    close()
    const v=m.data
    if(!document.body.hidden||!v?.practice||!Object.hasOwn(titles,v.stage))return
    const done=v.stage==='filed'
    card.classList.toggle('pb-compare',!!v.sightings)
    card.classList.toggle('pb-photo',done||!!v.photo&&!v.sightings)
    card.classList.toggle('pb-done',done)
    write('role',v.role)
    write('caption',v.sightings?'The courier saw a long white sock and a tilted blue tag. The baker saw white toes and a round brass tag.':
      done?'Blue wearing the sail tag':'A single white sock on the front leg')
    if(v.sightings){
      write('courier','Courier · Palmetto')
      write('baker','Baker · Sill')
    }
    write('print',done?'Back home · PL-01':'Our Blue')
    write('heading',v.sightings?'Two orange cats':titles[v.stage])
    write('line',v.line)
    write('note',v.note)
    if(v.actions?.length)write('action',v.actions.length===1?'Waiting? Face your friend to step back.':'Face your partner to choose  ·  /blue help')
    card.hidden=false
    document.body.classList.add('pb-active')
    timer=setTimeout(close,12250)
  })
})()
