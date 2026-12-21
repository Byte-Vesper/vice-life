import {family,southside,openingDay} from './yard-states.mjs';
const a=(id,label,style='normal')=>({id,label,style});
export const dispatch={phase:'board',stamp:'dispatch-001',admin:true,order:1,award:250,badge:{rank:'Contractor',points:750,floor:500,goal:1500,nextRank:'Specialist'},
  objective:'Choose a call, then invite a partner or go solo.',receipt:{id:'D-1',order:3},
  actions:[a('sunday','Sundays Off · Mari’s desk'),a('yard','Southside · Offers & owner’s desk'),a('other','View 002 · The Lunch Box'),
    a('third','View 003 · Paid in Full'),a('fourth','004 · Specialist preview'),a('fifth','005 · Walk-through'),a('sixth','006 · Night practice'),a('locker','Crew locker · 5'),a('pair_2_3','Invite Riley','primary'),a('solo','Take call solo')]};
export const partners={...family,stamp:'four',yard:{...family.yard,members:[...family.yard.members,{name:'Parker',pledge:0,signed:false},{name:'Jordan',pledge:0,signed:true}]}};
export const ballot={...openingDay,stamp:'ballot',yard:{...openingDay.yard,held:0,leg:undefined,project:'Covered inspection bay',cost:1200,till:1475,detail:'Unlock Ellis’s mismatched classics at the counter.',members:southside.yard.members.map(m=>({...m,voted:m.me}))},
  actions:[a('yStopPlan','Cancel project · Release hold'),a('yHome','Owner’s desk'),a('yList','Other envelopes'),a('yExit','Back to dispatch')]};
export const job={...southside,stamp:'job',yard:{...southside.yard,step:'job',job:4,call:'Before the ovens',client:'Sunrise Bakery',pay:1500,request:'A spare key is due before the first batch. The receipt says Vega, side gate.',staff:'June Park',proof:'June • Vega signed at the side gate.',regular:'Leave it at the counter',lead:'Morgan'},
  actions:[a('yHelp_pair_2_3','Invite for this job · Riley'),a('yCrew','Handle the favor · +$600','primary'),a('yHire','Hire June Park · +$475'),a('yRegular','Leave it at the counter · +$400'),a('yCancel','Cancel job · No pay'),a('yList','Other envelopes'),a('yExit','Back to dispatch')]};
