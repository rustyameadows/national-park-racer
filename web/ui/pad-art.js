'use strict';
// Drawing coordinates belong to the illustration. The browser's physical
// buttons are mapped separately in gamepad.js, before we draw any highlights.
const PadArt=(()=>{
 // Positions on the face: south, east, west, north, view, menu, L3, R3,
 // then D-pad up, down, left and right. An optional fourth value is y radius.
 const faceIds=[0,1,2,3,8,9,10,11,12,13,14,15];
 const face=(file,points,box)=>({file,points,ids:faceIds,box});
 // Looking at the port or back, the player's left button is on the right.
 // The first point in each pair therefore has the larger x coordinate.
 const edge=(file,box,points,size)=>({file,box,points,size,ids:[4,5,6,7]});
 const back=(file,box,points,size)=>({file,box,points,size,ids:[6,7]});
 const xboxKeys=[[1126,396,54],[1220,300,54],[1032,298,54],[1125,203,53],
  [664,292,36],[871,292,36],[408,295,94],[943,510,94],
  [581,454,31],[581,603,31],[505,529,31],[654,529,31]];
 const units={
  xbox:{
   label:'Xbox Wireless Controller',
   front:face('art/pads/xbox-front.webp',xboxKeys),
   top:edge('art/pads/xbox-top.webp',[0,85,1536,852],
    [[1225,285,94,48],[313,285,94,48],[1228,468,78,94],[307,468,78,94]]),
   back:back('art/pads/xbox-back.webp',null,[[1173,101,86,49],[363,101,86,49]]),
   pair:[874,257,50],usb:[763,327,76,49]
  },
  ps5:{
   label:'PlayStation 5 DualSense',
   front:face('art/pads/ps5-front.webp',[
    [1204,400,52],[1303,301,52],[1104,301,52],[1204,202,52],
    [441,154,25,39],[1093,154,25,39],[550,501,95],[982,501,95],
    [332,225,39],[332,375,39],[257,300,39],[407,300,39]]),
   top:edge('art/pads/ps5-top.webp',[0,125,1536,688],
    [[1233,477,76,55],[304,477,76,55],[1233,635,68,76],[304,635,68,76]]),
   back:back('art/pads/ps5-back.webp',[103,-12,1466,966],
    [[1248,107,77,51],[424,107,77,51]],[1672,941]),
   chord:[[441,154,56],[768,488,60]],usb:[768,483,72,46]
  },
  ps4:{
   label:'PlayStation 4 DualShock 4',
   front:face('art/pads/ps4-front.webp',[
    [1215,398,51],[1314,300,51],[1116,300,51],[1215,201,51],
    [485,158,26,42],[1051,158,26,42],[544,507,94],[990,507,94],
    [325,226,39],[325,370,39],[253,298,39],[397,298,39]]),
   top:edge('art/pads/ps4-top.webp',[0,144,1536,675],
    [[1258,491,72,42],[278,491,72,42],[1258,639,64,79],[278,639,64,79]]),
   back:back('art/pads/ps4-back.webp',null,[[1191,116,72,37],[345,116,72,37]]),
   chord:[[485,158,60],[767,507,63]],usb:[768,680,74,48]
  },
  switch:{
   label:'Nintendo Switch Pro Controller',
   front:face('art/pads/switch-front.webp',[
    [1124,394,54],[1216,299,54],[1031,298,54],[1123,205,54],
    [606,198,36],[929,198,36],[407,295,96],[943,507,96],
    [570,415,35],[570,560,35],[499,488,35],[642,488,35]],[35,-15,1466,1054]),
   top:edge('art/pads/switch-top.webp',[-25,145,1586,730],
    [[1215,365,85,29],[321,365,85,29],[1232,494,72,57],[304,494,72,57]]),
   back:back('art/pads/switch-back.webp',[0,-29,1536,1075],
    [[1175,137,90,42],[361,137,90,42]]),
   pair:[896,433,47],usb:[769,433,74,48]
  },
  switch2:{
   label:'Nintendo Switch 2 Pro Controller',
   front:face('art/pads/switch2-front.webp',[
    [1146,401,57],[1247,305,57],[1044,305,57],[1146,209,57],
    [595,203,36],[938,203,36],[383,298,95],[938,506,95],
    [562,424,35],[562,576,35],[488,499,35],[637,499,35]]),
   top:edge('art/pads/switch2-top.webp',[-30,186,1596,668],
    [[1186,440,126,44],[350,440,126,44],[1190,590,111,60],[346,590,111,60]]),
   back:back('art/pads/switch2-back.webp',[-30,130,1314,990],
    [[988,269,78,32],[266,269,78,32]],[1254,1254]),
   usb:[767,532,72,48]
  },
  bitdo:{
   label:'8BitDo SN30 Pro',
   front:face('art/pads/bitdo-front.webp',[
    [1208,554,64],[1338,444,64],[1065,444,64],[1205,335,64],
    [660,436,60,25],[810,436,60,25],[548,662,100],[974,662,100],
    [331,361,37],[331,524,37],[247,442,37],[418,442,37]],[-15,138,1566,744]),
   top:edge('art/pads/bitdo-top.webp',[85,100,2002,518],
    [[1639,371,148,34],[533,371,148,34],[1639,496,148,36],[533,496,148,36]],[2172,724]),
   back:back('art/pads/bitdo-back.webp',[19,154,1498,692],
    [[1165,221,84,19],[371,221,84,19]]),
   pair:[1233,369,63],usb:[1094,369,93,60]
  }
 };
 // Unknown layouts have no dependable printed letters or pairing location.
 units.generic={label:'Example controller',front:face('art/pads/generic-front.webp',xboxKeys),
  top:units.xbox.top,back:units.xbox.back};
 const unit=kind=>units[kind]||units[{ps:'ps5',hub:'switch2'}[kind]]||units.generic;
 const label=kind=>unit(kind).label;
 const views={front:'Front',top:'Top',back:'Back'};
 const oval=(cls,r,h=r)=>'<ellipse class="'+cls+'" rx="'+r+'" ry="'+h+'"/>';
 function ring([x,y,r,h]){
  return '<g class="target" transform="translate('+x+' '+y+')">'+oval('echo',r,h)+
   oval('keyBorder',r,h)+oval('keyRing',r,h)+'</g>';
 }
 function indicator([x,y,r,h],n,kind){
  // A printed legend makes a pressed shoulder unambiguous on a reversed view.
  if(n>=4&&n<=7){
   const key=kind==='generic'?(n%2?'R':'L'):Legend.name(kind,n);
   return '<g transform="translate('+x+' '+y+')" data-physical="'+n+'" class="shoulderMark">'+
    '<rect class="press" x="-53" y="-34" width="106" height="68" rx="21"/>'+
    '<text y="15" text-anchor="middle">'+key+'</text></g>';
  }
  const stick=n===10||n===11;
  return '<g transform="translate('+x+' '+y+')" data-physical="'+n+'">'+
   oval('pressBorder',r,h)+oval('press',r,h)+(stick?
   '<g data-axis="'+(n-10)+'" data-reach="'+r*.62+'"><circle class="knob" r="'+r*.31+'"/></g>':'')+'</g>';
 }
 function first(kind,mode){
  return mode==='usb'||mode==='bt'&&unit(kind).pair?'top':'front';
 }
 function illustration(kind,view,mode,start){
  const device=unit(kind),{file,box,points,ids,size=[1536,1024]}=device[view];
  const [w,h]=size;
  let targets=[],marks='';
  if(mode==='live')marks=points.map((point,i)=>indicator(point,ids[i],kind)).join('');
  if(mode==='usb'&&view==='top'&&device.usb)targets=[device.usb];
  if(mode==='bt'){
   if(view==='top'&&device.pair)targets=[device.pair];
   if(view==='front'&&device.chord)targets=device.chord;
   if(view==='front'&&kind==='bitdo'&&start!=null){
    const [x,y,r]=points[start];
    targets=[[x,y,r+22],[810,436,83,49]];
   }
  }
  const title=device.label+' · '+views[view];
  return '<svg class="controllerArt" data-view="'+view+'" viewBox="'+(box||[0,0,w,h]).join(' ')+
   '" role="img" aria-label="'+title+'"><image width="'+w+'" height="'+h+'" href="'+file+'"/>'+
   marks+targets.map(ring).join('')+'</svg>';
 }
 function draw(kind,mode='pick',start){
  const svg=illustration(kind,first(kind,mode),mode,start);
  if(mode==='live'){
   const caps=[6,4,5,7].map(n=>'<span data-physical="'+n+'">'+Legend.glyph(kind,n)+'</span>').join('');
   return '<span class="shoulderKeys" aria-hidden="true">'+caps+'</span>'+svg;
  }
  if(mode==='bt'&&kind==='bitdo'&&start!=null)return illustration(kind,'front',mode,start)+svg;
  return svg;
 }
 return {draw,label,first,illustration,views};
})();
