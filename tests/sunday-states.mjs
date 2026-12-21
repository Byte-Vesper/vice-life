// Fictional counterparts for the paper counter. No private data or server calls.
const crew=[{name:'Morgan',role:'Desk',me:true},{name:'Riley',role:'Driver'}];
const entries=[
  {client:'Sunrise Bakery',service:'Crew',choice:'crew',gross:600,wage:0,net:600,each:750,desk:'Morgan',driver:'Riley'},
  {client:'Southside Credit Union',service:'Omar Vélez',choice:'hire',gross:600,wage:125,net:475,each:300,desk:'Riley',driver:'Morgan'},
  {client:'Pier Nine',service:'Regular shuttle',choice:'standard',gross:400,wage:0,net:400,each:750,desk:'Morgan',driver:'Riley'}
];
const a=(id,label,style='normal')=>({id,label,style});
const board={page:'sunday',phase:'board'};
export const sunday={...board,stamp:'sun-1',sunday:{step:'offer',trial:true,client:'Sunrise Bakery',result:'Clean return',share:750,
  request:'I start the ovens at five. Could you bring the spare key round before I open?',
  staff:'June Park',job:'Runner',promise:'June delivers the spare and brings back a signed key tag.',fallback:'Hold the key at Ellis’s counter for pickup.',
  crew,each:0,entries:[],count:0,till:0},objective:'Desk • Choose how to handle the request. The driver checks the handoff.',
  actions:[a('sunCrew','Do it ourselves · +$600','primary'),a('sunHire','Hire June Park · +$475'),a('sunStandard','Counter pickup · +$400'),a('sunSwap','Swap desk & driver'),a('sunPause','Leave counter · Keep filed calls')]};
export const sundayLedger={...board,stamp:'sun-7',sunday:{step:'project',trial:true,project:'phone',projectName:'Second phone line',cost:1200,
  detail:'Two offers beside the fan. Compare the bakery and the pier on the practice desk.',till:1475,pay:3600,each:1800,wages:125,count:3,
  crew:crew.map(({name,me},i)=>({name,me,signed:i===1})),entries},
  objective:'Review the price and vote. Changing the project clears every signature.',
  actions:[a('sunSign','Sign · Second phone line · $1200','primary'),a('sunPlan_bay','Covered inspection bay · $1200'),a('sunPlan_save','Save for a branch · $0'),
  ...entries.map((e,i)=>a('sunCompare'+(i+1),'Compare · '+e.client)),a('sunLobby','Other books'),a('sunExit','Back to dispatch')]};
