// Source for both the native renderer and the reader's type specifications.
// Each recipe has a family, variation axes and an optional optical size adjustment.
const sans=(wght,wdth=100,scale=1)=>({family:'Sans',axes:{wght,wdth},scale});
const trail=(wght,wdth=100,scale=1)=>({family:'Trail',axes:{wght,wdth},scale});
const card=(wght,wdth=100,ARCH=0,scale=1)=>({family:'Postcard',axes:{wght,wdth,ARCH},scale});
const book=(wght,opsz,scale=1)=>({family:'Serif',axes:{wght,opsz},scale});
const italic=(wght,opsz,scale=1)=>({family:'Italic',axes:{wght,opsz},scale});

export const editions={
  current:{title:'Current',label:'Current',cuts:{}},
  a:{title:'Trail signs',label:'A',cuts:{
    body:sans(625,98), key:sans(755,96), nav:sans(720,99),
    heading:trail(775,100), destination:trail(780,103), name:trail(735,98),
    button:trail(750,99), desk:trail(740,93,.975), split:trail(740,93,.975), option:sans(625), value:sans(770,99),
    subhead:trail(735,98), stop:sans(765,96), description:sans(560,99),
    map:sans(730,96), mapTitle:trail(735,95), region:italic(655,16),
    hud:sans(685,98), lap:trail(735,98), rank:trail(800,97), clock:sans(765,96), speed:trail(775,101,.925),
    letterTitle:trail(740), letter:book(455,16,1.06), signature:sans(680), case:trail(710,98)
  }},
  b:{title:'Travel print',label:'B',cuts:{
    body:sans(635,98), key:trail(720,96), nav:trail(700,97),
    heading:card(800,100,20,.92), destination:card(835,99,24,.92), name:italic(720,32),
    button:card(735,94,0,.91), desk:card(705,88,0,.774), split:card(705,88,0,.689), option:sans(590), value:trail(735,98),
    subhead:italic(730,22), stop:trail(705,97), description:book(535,22,.945),
    map:sans(720,96), mapTitle:sans(800,100), region:italic(585,14),
    hud:sans(700,98), lap:trail(750,98), rank:card(745,99,0,.895), clock:trail(770,96), speed:card(685,97,0,.855),
    letterTitle:book(715,36), letter:italic(490,17,1.065), signature:book(670,16,1.03), case:book(705,20)
  }}
};

// Detail windows use the original Metal/SwiftUI pixel space. They are views
// into the full images, so a different crop never needs a separate export.
const detail=(id,title,role,rect,current='Lato Heavy Italic')=>({id,title,role,rect,current});
export const samples=[
  {id:'desk',title:'Desk',key:'desk',plate:'desk',
    note:'The illustrated logo stays the same. A uses Trail for the six actions. B sets them in Postcard capitals. Both keep the smaller captions in Sans.',
    details:[
      detail('actions','Race and Split screen','desk',[252,1588,1138,371]),
      detail('controls','Settings and Controls','desk',[2450,1618,1132,330]),
      detail('trips','Road trips','desk',[2873,1390,761,234]),
      detail('keys','Keyboard prompts','key',[2520,1951,1110,184],'Lato Black')
    ]},
  {id:'race-setup',title:'Race setup',key:'race-setup',plate:'race-setup',
    note:'A uses Trail for Joshua Tree and Start race, with Sans for the settings. B uses Postcard for the course and button, Trail for selected values and Serif Italic for Maple.',
    details:[
      detail('course','Course name','destination',[382,954,1100,449]),
      detail('heading','Page title','heading',[265,69,1440,240]),
      detail('options','Selected values','value',[2024,302,1522,303]),
      detail('start','Start race','button',[2001,1664,1556,248])
    ]},
  {id:'itinerary',title:'Itinerary',key:'itinerary',plate:'trip-06',
    note:'A pairs a Trail title with Sans for the four stops. B pairs a Postcard title with Trail stop names and a Serif description. Both use Sans for park and state labels.',
    details:[
      detail('title','Trip title','destination',[286,5,1390,267]),
      detail('description','Trip description','description',[2465,295,1068,310],'Lato Black'),
      detail('list','Stop names','stop',[2477,601,1006,454],'Lato Black'),
      detail('map','Peaks of Otter map label','mapTitle',[1582,770,819,275],'Lato Black')
    ]},
  {id:'race',title:'Race HUD',key:'race',plate:'race',
    note:'At 0:03.98, Maple is drafting at 48 mph. A uses Trail for speed and position, with Sans on the clock. B puts Postcard on the gauge and position, with Trail on the clock.',
    details:[
      detail('speed','Speedometer','speed',[3160,1457,680,703]),
      detail('position','Position and lap','rank',[20,26,732,280]),
      detail('timer','Race clock','clock',[3189,2,650,290]),
      detail('keys','Driving prompts','key',[935,1902,1970,235],'Lato Black')
    ]},
  {id:'fieldbook',title:'Fieldbook',key:'cases',plate:'letters',
    note:'In Lost & Found, A pairs Trail case names with an upright Serif letter. B uses Serif for the case names and Serif Italic for Emmy’s letter.',
    details:[
      detail('letter','Letter text','letter',[1492,583,2010,670],'System Serif Italic'),
      detail('heading','Fieldbook title','heading',[224,43,991,273]),
      detail('cases','Case names','case',[259,446,1162,567]),
      detail('tabs','Fieldbook tabs','nav',[1742,74,1652,214],'Lato Black')
    ]}
];
export const studyURL=sample=>'/interface/type-study/'+(sample.id===samples[0].id?'':sample.id+'/');
export const studyImage=(sample,edition)=>'type-study/'+sample.plate+'-'+edition;
