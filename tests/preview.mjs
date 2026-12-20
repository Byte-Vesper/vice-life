import http from 'node:http';
import fs from 'node:fs';
const root=new URL('../resources/coop-repo/ui/',import.meta.url)
const variants={
  board:{phase:'board',objective:'Choose a partner or take the call solo. Start on foot.',actions:[{id:'pair_2_1',label:'Invite Riley',style:'primary'},{id:'solo',label:'Take call solo'}]},
  survey:{phase:'survey',number:1,revision:3,target:{x:1},bay:{x:45},objective:'Both check the lot and approve on foot. Stand at blue for dispatch.',members:[{name:'Morgan',role:'driver',me:true},{name:'Riley',role:'spotter',ready:true}],last:'Riley approved the current fee, roles and lot.',actions:[{id:'ready',label:'Approve terms v3',style:'primary'},{id:'target',label:'Move pickup here'},{id:'bay',label:'Move return bay here'},{id:'turn',label:'Mark optional wide turn'},{id:'swap',label:'Swap starting roles'},{id:'check',label:'Check pickup clearance'},{id:'cancel',label:'Cancel call for free',style:'danger'}]},
  search:{phase:'search',number:1,role:'spotter',object:42,target:{x:1},objective:'Spotter • Compare the sightings with order 27. Pin a lead.',last:'Mari • One Dominator assigned. Check both screens for duplicates. Use the report cards for plate digits. No passengers on this run.',actions:[{id:'photo',label:'Read painted-plane report'},{id:'pin',label:'Pin rear lot for both'},{id:'inspect',label:'Check plate on foot',style:'primary'},{id:'hint',label:'Ask Mari for a hint'},{id:'cancel',label:'Cancel call for free',style:'danger'}]},
  complete:{phase:'complete',actions:[{id:'pair_2_1',label:'Invite Riley',style:'primary'},{id:'solo',label:'Take call solo'}],objective:'Choose a partner or take the call solo. Start on foot.',receipt:{id:7,total:1400,base:1250,rush:150,route:'Wide',seconds:289,search:41,hints:0,shares:[{amount:700,name:'Morgan',role:'driver',credits:['Signed for pickup','Delivered the Dominator']},{amount:700,name:'Riley',role:'spotter',credits:['Cleared plate 72','Matched plate 27','Called the route']}]}}
}
const srv=http.createServer((req,res)=>{
  const url=new URL(req.url,'http://localhost')
  if(req.method==='POST'&&['/act','/close'].includes(url.pathname)){res.writeHead(200,{'Content-Type':'application/json'});res.end('{"ok":true}');return}
  if(url.pathname==='/'){
    const state=variants[url.searchParams.get('stage')]||variants.board
    res.writeHead(200,{'Content-Type':'text/html;charset=utf-8','Cache-Control':'no-store'})
    res.end(fs.readFileSync(new URL('index.html',root),'utf8').replace('</body>','<style>body{background:#15272e}</style><script>addEventListener("load",()=>postMessage('+JSON.stringify({type:url.searchParams.has('hud')?'state':'open',data:state})+',location.origin))</script></body>'))
    return
  }
  if(['/board.css','/board.js'].includes(url.pathname)){
    res.writeHead(200,{'Content-Type':url.pathname.endsWith('.js')?'text/javascript':'text/css','Cache-Control':'no-store'})
    res.end(fs.readFileSync(new URL(url.pathname.slice(1),root)));return
  }
  res.writeHead(404);res.end()
})
srv.listen(0,'127.0.0.1',()=>console.log('http://127.0.0.1:'+srv.address().port+'/'))
