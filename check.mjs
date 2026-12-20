import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {execFileSync} from 'node:child_process';
const root=fileURLToPath(new URL('.',import.meta.url)), mod='resources/coop-repo/';
const read=f=>fs.readFileSync(path.join(root,f),'utf8');
const lib=name=>read(mod+name+'.luau'), test=name=>read('tests/'+name+'.luau');
const wrap=src=>'do\n'+src+'\nend';
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'suncoast-'));
const run=(cmd,args)=>execFileSync(cmd,args,{stdio:['ignore','ignore','inherit']});
try {
  for(const file of fs.readdirSync(path.join(root,mod)).filter(n=>n.endsWith('.luau'))){
    const code=read(mod+file);
    if(/call\s*\(\s*["']online["']/.test(code))throw Error('Live wallet use is disabled');
    if(!file.startsWith('field') && /\b(spawn_car|remove_object|set_car_looks)\b/.test(code))throw Error('Vehicle operations must stay in the field adapter');
    run(process.env.LUAU_COMPILE||'luau-compile',['--null',path.join(root,mod,file)]);
  }
  run(process.execPath,['--check',path.join(root,mod,'ui/board.js')]);
  const engine=lib('case'),server=wrap(lib('server')),adapter=lib('field-server');
  const field=[engine,lib('field'),lib('shift'),test('field-checks'),adapter];
  const suites={
    case:[engine,test('case-checks')],
    walkthrough:[engine,test('walkthrough-checks')],
    server:[engine,test('server-fixture'),server,test('server-checks'),server,test('restart-checks')],
    field:[...field,test('field-event-checks')],
    shift:[...field,test('shift-checks'),adapter,test('shift-reload-checks')],
    client:[test('client-fixture'),lib('client'),test('client-checks')]
  };
  for(const [name,code] of Object.entries(suites)){
    const f=path.join(tmp,name+'.luau');
    fs.writeFileSync(f,code.join('\n'));
    execFileSync(process.env.LUAU||'luau',[f],{stdio:'inherit'});
  }
  console.log('All six offline suites passed.');
}finally{
  for(const f of fs.readdirSync(tmp)) if(/^[a-z]+\.luau$/.test(f)) fs.unlinkSync(path.join(tmp,f));
  fs.rmdirSync(tmp);
}
