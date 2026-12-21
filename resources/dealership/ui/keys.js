// Shared by three independently installable resources. Native form fields keep their keys.
(() => {
  const panel=document.getElementById('panel');
  window.addEventListener('keydown',event=>{
    if(panel.hidden||event.defaultPrevented||event.isComposing||event.altKey||event.ctrlKey||event.metaKey)return;
    const dialog=panel.querySelector('[role="dialog"]:not([hidden])');
    const area=dialog||panel;
    const buttons=[...area.querySelectorAll('button:enabled,input:enabled,select:enabled')].filter(b=>b.getClientRects().length);
    if(!buttons.length)return;
    const current=document.activeElement;
    if(event.key==='Tab'&&dialog){
      const next=buttons.indexOf(current)+(event.shiftKey?-1:1);
      event.preventDefault();buttons[(next+buttons.length)%buttons.length].focus();return;
    }
    if(!['ArrowUp','ArrowDown','ArrowLeft','ArrowRight'].includes(event.key))return;
    if(current?.matches('input,select,textarea,[contenteditable=true]'))return;
    event.preventDefault();
    if(!buttons.includes(current)){buttons[0].focus();return;}
    const vertical=['ArrowDown','ArrowUp'].includes(event.key);
    const sign=['ArrowUp','ArrowLeft'].includes(event.key)?-1:1;
    const point=b=>{const r=b.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]};
    const [x,y]=point(current);
    let best,lowest=Infinity;
    for(const button of buttons){
      const [left,top]=point(button);
      const delta=sign*(vertical?top-y:left-x),cross=Math.abs(vertical?left-x:top-y);
      if(delta<3||(!vertical&&cross>18))continue;
      const score=delta+cross*(vertical?.32:2);
      if(score<lowest){best=button;lowest=score;}
    }
    (best||buttons[(buttons.indexOf(current)+sign+buttons.length)%buttons.length]).focus();
  });
})();
