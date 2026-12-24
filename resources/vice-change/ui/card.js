(() => {
  const find=s=>document.querySelector(s)
  const write=(s,t)=>{find(s).textContent=t||''}
  const money=x=>Number.isSafeInteger(x)&&x>=0?'$'+x.toLocaleString('en-US'):'—'
  const card=find('aside')
  const titles={self:'Bank and pocket',bank:'Account only',price:'Check the tag',fit:'Sea-green overshirt',waiting:'One moment'}
  let timer
  function clear(){
    clearTimeout(timer)
    card.hidden=true
    for(const s of ['#bank','#cash','#total','#label','#hint','#price','#shop-name','#item','#fit','h1','p'])write(s)
    for(const s of ['#figures','#tag','figure'])find(s).hidden=true
    find('#coat').classList.add('off')
  }
  window.addEventListener('message',({data:m})=>{
    if(m?.type!=='change')return
    clear()
    const v=m.data
    card.classList.remove('sample','partial')
    if(!v||!Object.hasOwn(titles,v.kind))return
    card.classList.toggle('sample',v.practice===true)
    card.classList.toggle('partial',v.kind==='bank'||v.kind==='waiting')
    write('h1',v.practice&&v.kind==='self'?'Practice balance':titles[v.kind])
    write('#label',v.practice?'Practice':v.kind==='fit'?'Free fitting':v.kind==='price'?'Price only':'Private')
    write('p',v.note)
    if(v.kind==='bank'||v.kind==='self'){
      find('#figures').hidden=false
      write('#bank',money(v.bank))
      write('#cash',v.kind==='self'?money(v.cash):'Unavailable')
      find('#sum').hidden=v.kind!=='self'
      if(v.kind==='self'){
        const consistent=money(v.bank)!=='—'&&money(v.cash)!=='—'&&v.bank+v.cash===v.total
        write('#total',consistent?money(v.total):'—')
        if(!consistent){card.classList.add('partial');write('p','Balance incomplete. Check again before relying on this total.')}
      }
    }else if(v.kind==='price'&&!v.practice){
      const available=Number.isSafeInteger(v.price)&&v.price>=0&&v.price<=1000000000&&v.product&&v.store
      write('h1',available?v.product:'Price unavailable')
      write('#label','Price check')
      if(available){
        find('#tag').hidden=false
        write('#item','Lowest cash price');write('#price',money(v.price));write('#shop-name',v.store)
      }
    }else if(v.kind==='price'&&Number.isSafeInteger(v.price)){
      find('#tag').hidden=false
      write('#item','Sample price');write('#shop-name','Practice only');write('#price',money(v.price))
    }else if(v.kind==='fit'){
      find('figure').hidden=false
      find('#coat').classList.toggle('off',!!v.off)
      write('#fit',v.off?'Original shop form':'On the form · Free preview')
    }
    write('#hint',v.practice?'Sample funds':v.kind==='fit'?'/change fit · Toggle':'Read only')
    card.hidden=false
    timer=setTimeout(clear,v.kind==='fit'?20100:v.kind==='price'&&!v.practice&&v.price!=null?1650:3500)
  })
  window.addEventListener('pagehide',clear)
})()
