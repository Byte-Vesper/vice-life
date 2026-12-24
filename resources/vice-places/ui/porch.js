(() => {
  const get=id=>document.getElementById("sd-"+id)
  const card=document.getElementById("sundial-visit")
  const spots={window:[44,71],sofa:[257,81],table:[298,76]}
  const caption={window:"by the window",sofa:"beside the sofa",table:"on the side table"}
  const hooks={lights:[49,34],bed:[168,44],high:[168,12]}
  const names={lights:"Window",bed:"Headboard",high:"Higher hook"}
  let expiry,countdown
  function reset(){
    clearTimeout(expiry)
    clearInterval(countdown)
    get("sample").setAttribute("visibility","hidden")
    get("sample").removeAttribute("transform")
    get("lamp").removeAttribute("transform")
  }
  function clear(){
    reset()
    card.hidden=true
    document.body.classList.remove("sd-visible")
    get("scene").setAttribute("hidden","")
    for(const id of ["badge","title","caption","choices","footer"])get(id).textContent=""
  }
  function hint(v,verb){
    const footer=get("footer")
    footer.replaceChildren()
    if(v.partner && v.target){
      const key=document.createElement("kbd")
      key.textContent=v.target
      footer.append("Face your partner within 4 m",document.createElement("br"),key,"  Target")
    }else{
      const cmd=document.createElement("strong")
      cmd.textContent="/porch "+verb
      footer.append(cmd)
    }
    if(v.actions.length>1)footer.append("   ·   /porch help")
  }
  window.addEventListener("message",({data:m})=>{
    if(m?.type==="open"||m?.type==="hide"||(m?.data&&["corner","bell","mat","blue"].includes(m.type)))return clear()
    if(m?.type!=="porch")return
    const v=m.data
    if(!document.body.hidden||!["room","offer"].includes(v?.state)||!Array.isArray(v.actions)||!v.actions.length)return clear()
    const offer=v.state==="offer",host=v.role==="host",spot=v.preview||v.spot
    if(!offer&&!Object.hasOwn(spots,spot))return clear()
    if(offer&&(!Number.isFinite(v.seconds)||v.seconds<=0))return clear()
    reset()
    get("scene").toggleAttribute("hidden",offer)
    const has=verb=>v.actions.includes(verb)
    function show(heading,line,verb){
      get("caption").textContent=heading
      get("choices").textContent=line
      hint(v,has(verb)?verb:v.actions[0])
    }
    get("title").textContent=offer?(host?"Waiting for ":"Visit ")+v.partner+(host?"":"?"):
      v.partner?(host?"Hosting ":"With ")+v.partner:"Room 8"
    if(offer){
      const end=performance.now()+v.seconds*1000
      function tick(){
        const s=Math.ceil((end-performance.now())/1000)
        if(s<=0)return clear()
        get("badge").textContent="One visit · "+s+"s"
      }
      tick()
      countdown=setInterval(tick,250)
      show(host?"Pass sent":"Visit once",
        host?"Your guest can join or stay outside. Withdraw the pass to cancel.":"No key is shared. Either of you can end the visit. Choose Stay outside to decline.",
        host?"close":"enter")
    }else{
      get("badge").textContent=host?"Your room":"One visit"
      get("lamp").setAttribute("transform","translate("+spots[spot].join(" ")+")")
      if(Object.hasOwn(hooks,v.sample)&&(host||v.shared)){
        const strand=get("sample")
        strand.setAttribute("visibility","visible")
        strand.setAttribute("transform","translate("+hooks[v.sample].join(" ")+")")
        get("badge").textContent=v.shared?"Shared":"Private"
        const line=!host?"You both see the lights. Only your host can move or return them.":
          v.shared?"Try another hook or return the lights. Your lamp stays in place.":
          has("share")?"Only you see the lights. Choose Show to share them with your guest.":
          "Try another hook or return the lights. Inviting a guest ends this preview."
        show("Café lights · "+names[v.sample],line,!host?"leave":has("share")?"share":"return")
      }else if(v.preview){
        show((v.suggested?"Suggestion":"Preview")+" · Lamp "+caption[spot],
          host?"Place the lamp here or cancel to keep its old spot.":"Your host decides whether to move the lamp.",
          host?"place":"leave")
      }else if(host){
        show("Lamp "+caption[spot],"Borrow café lights for a private preview or try a new spot for the lamp.","lights")
      }else{
        const next=v.actions.find(k=>Object.hasOwn(spots,k))
        show("Lamp "+caption[spot],next?"Suggest a new spot. Your host confirms the move.":"Enjoy the room. You can leave at any time.",next||"leave")
      }
    }
    document.body.classList.add("sd-visible")
    card.hidden=false
    expiry=setTimeout(clear,6250)
  })
})()
