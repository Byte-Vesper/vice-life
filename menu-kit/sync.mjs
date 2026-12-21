import fs from 'node:fs';
import assert from 'node:assert/strict';
for(const name of ['vice.css','keys.js']){
  const source=fs.readFileSync(new URL(name,import.meta.url));
  for(const resource of ['dealership','friends-wardrobe','coop-deliveries']){
    const target=new URL('../resources/'+resource+'/ui/'+name,import.meta.url);
    if(process.argv.includes('--write'))fs.writeFileSync(target,source);
    assert(source.equals(fs.readFileSync(target)),resource+' needs node menu-kit/sync.mjs --write');
  }
}
