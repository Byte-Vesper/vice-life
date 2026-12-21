// Browser-only samples. These names, amounts and signatures are fictional.
const a=(id,label,style='normal')=>({id,label,style});
const board={page:'yard',phase:'board'};
const crew=[{name:'Morgan',me:true,pledge:6250,signed:false},{name:'Riley',pledge:5750,signed:true}];
const common={name:'Twin Palms',price:12000,members:crew,book:1,trial:true};
export const family={...board,stamp:'paper-y1',yard:{...common,step:'offer',terms:4,charge:6250,balance:12000,after:5750,total:12000},
  objective:'Review the final split. The last signature transfers all paper contributions and issues the deed.',
  actions:[a('ySign','Sign my copy · $6250','primary'),a('yHalf','Pledge $6,000'),a('yLess','−$250'),a('yZero','Pledge $0'),a('yMore','+$250'),
    a('yRoster','Name & proposed owners'),a('yDecline','Decline…'),a('yList','Other envelopes'),a('yExit','Back to dispatch')]};
export const southside={...board,stamp:'paper-y2',yard:{...common,step:'desk',deed:9,balance:7550,members:crew.map(m=>({...m,signed:true})),
  held:0,till:1475,built:[],count:3,slips:[
  {number:3,name:'Last ferry',net:400,crew:2,pay:750,fee:400,service:'regular'},
  {number:2,name:'The release copy',net:475,crew:2,pay:300,fee:600,wage:125,staff:'Omar Vélez',service:'hire'},
  {number:1,name:'Before the ovens',net:600,crew:2,pay:750,fee:600,service:'crew'}]},
  objective:'Mari • The counter is yours. Take a paper call or decide what to build next.',
  actions:[a('yTake1','Before the ovens · $1500 crew','primary'),a('yProjects','Projects & branches'),a('yDeed','Read signed deed'),a('yList','Other envelopes'),a('yExit','Back to dispatch')]};
export const openingDay={...board,stamp:'paper-y3',yard:{...southside.yard,step:'projects',till:5075,held:4800,project:'Citrus Junction',leg:1,cost:4800,detail:'The tower reads 17. The road to 71 doubles back.',
  catalog:[{name:'Second phone line',cost:1200,built:true},{name:'Covered inspection bay',cost:1200},{name:'Pier Nine',cost:4800},{name:'Citrus Junction',cost:4800}]},
  objective:'Opening Day • The price is held. Cancel to release it in full.',
  actions:[a('yGate1','Shed 17'),a('yGate2','Shed 71'),a('yStopPlan','Cancel project · Release hold'),a('yHome','Owner’s desk'),a('yList','Other envelopes'),a('yExit','Back to dispatch')]};
