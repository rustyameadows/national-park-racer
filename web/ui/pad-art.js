'use strict';
// Manufacturer photos are presented at their own aspect ratios. These coordinates
// are in the source image, so the rings stay centered at every display size.
// Layout order: south, east, west, north, view, menu, L3, R3, up, down, left, right.
const PadArt=(()=>{
 const sn='art/pads/sn30.png';
 const units={
  xbox:{
   label:'Xbox Wireless Controller · Series X|S',
   face:['art/pads/xbox.jpg',1350,759,[148,13,1054,742]],
   points:[[924,295,38],[989,233,38],[858,229,38],[924,166,38],[605,228,27],[746,228,27],[428,230,62],[802,375,62],[548,337,26],[548,437,26],[498,387,26],[598,387,26]],
   edge:['art/pads/xbox-pair.jpg',1350,759,[36,14,1278,690]],
   pair:[768,167,42],usb:[676,223,54]
  },
  ps5:{
   label:'PlayStation 5 DualSense',
   face:['art/pads/dualsense.jpg',800,450,[139,45,522,366]],
   points:[[548,193,18],[583,158,18],[513,158,18],[548,123,18],[289,106,12],[511,106,12],[324,222,33],[476,222,33],[252,133,14],[252,182,14],[227,158,14],[276,158,14]],
   pair:[[289,106,19],[400,219,22]],
   edge:['art/pads/dualsense-usb.jpg',800,450,[49,37,702,398]],usb:[400,236,30]
  },
  ps4:{
   label:'PlayStation 4 DualShock 4',
   face:['art/pads/dualshock.jpg',800,450,[138,30,530,373]],
   points:[[554,191,18],[590,155,18],[518,155,18],[554,120,18],[303,106,13],[502,106,13],[325,221,33],[480,221,33],[251,130,14],[251,180,14],[226,155,14],[276,155,14]],
   pair:[[303,106,19],[403,224,22]],
   edge:['art/pads/dualshock-usb.jpg',800,450,[119,66,568,323]],usb:[402,299,26]
  },
  switch:{
   label:'Nintendo Switch Pro Controller',
   face:['art/pads/pro.jpg',526,398,[-9,-5,544,408]],
   points:[[309,118,18],[355,85,19],[289,87,18],[331,52,18],[190,62,13],[280,57,13],[113,89,25],[238,145,30],[157,135,11],[144,182,11],[130,158,11],[168,158,11]],
   edge:['art/pads/pro-pair.jpg',800,450,[43,-52,714,528]],pair:[442,23,17],usb:[400,23,25]
  },
  switch2:{
   label:'Nintendo Switch 2 Pro Controller',
   face:['art/pads/pro2.jpg',800,800,[-39,91,878,618]],
   points:[[606,345,37],[671,289,37],[541,289,37],[606,233,37],[303,227,24],[495,227,24],[183,289,56],[496,402,56],[283,362,21],[283,443,21],[243,402,21],[324,402,21]],
   edge:['art/pads/pro2-pair.jpg',800,800,[-27,157,854,484]],pair:[458,395,24],usb:[399,395,33]
  },
  bitdo:{
   label:'8BitDo SN30 Pro',
   // The manufacturer's plate includes three views side by side.
   face:[sn,1200,175,[386,-66,426,301]],
   points:[[715,99,17],[753,70,17],[678,70,17],[715,41,17],[570,69,14],[610,69,14],[541,126,27],[656,126,27],[482,47,11],[482,93,11],[458,70,11],[505,70,11]],
   edge:[sn,1200,175,[-10,-16,360,205]],pair:[193,90,10],usb:[170,90,13]
  }
 };
 const ids=[0,1,2,3,8,9,10,11,12,13,14,15];
 const ring=([x,y,r])=>'<g class="target" transform="translate('+x+' '+y+')"><circle class="echo" r="'+r+'"/><circle class="keyBorder" r="'+r+'"/><circle class="keyRing" r="'+r+'"/></g>';
 function indicator([x,y,r],index){
  const n=ids[index],stick=n===10||n===11;
  return '<g transform="translate('+x+' '+y+')" data-physical="'+n+'">'+
   '<circle class="press" r="'+r+'"/>'+(stick?
   '<g data-axis="'+(n-10)+'" data-reach="'+r*.84+'"><circle class="knob" r="'+r*.44+'"/></g>':'')+'</g>';
 }
 // Constrain the view within the original photograph as well as the
 // outer viewport. A very wide container otherwise exposes adjacent views.
 let serial=0;
 function photo(file,w,h,side){
  const image='<image width="'+w+'" height="'+h+'" href="'+file+'"/>';
  if(file!==sn)return image;
  const id='snView'+serial++;
  return '<defs><clipPath id="'+id+'"><rect x="'+(side?0:400)+'" width="'+(side?340:400)+'" height="175"/></clipPath></defs>'+
   '<g clip-path="url(#'+id+')">'+image+'</g>';
 }
 function draw(kind,mode='pick',start){
  const device=units[kind]||units[({ps:'ps5',hub:'xbox',generic:'bitdo'})[kind]]||units.bitdo;
  const live=mode==='live',usb=mode==='usb',bt=mode==='bt'&&kind!=='generic';
  const frontPair=bt&&Array.isArray(device.pair[0]);
  const side=usb||bt&&!frontPair;
  const [file,w,h,box]=side?device.edge:device.face;
  const title=device.label+(side?' · '+(usb?'USB port':'pairing button'):'');
  const marks=live?device.points.map(indicator).join(''):usb?ring(device.usb):
   frontPair?device.pair.map(ring).join(''):bt?ring(device.pair):'';
  const svg='<svg class="controllerArt" viewBox="'+box.join(' ')+'" role="img" aria-label="'+title+'">'+
   photo(file,w,h,side)+marks+'</svg>';
  if(live){
   // The shoulder switches sit behind the face. Keep their indicators
   // oriented to the player’s own left and right, even on rear-view photos.
   const caps=[6,4,5,7].map(n=>'<span data-physical="'+n+'">'+Legend.glyph(kind,n)+'</span>').join('');
   return '<div class="shoulderKeys" aria-hidden="true">'+caps+'</div>'+svg;
  }
  if(bt&&kind==='bitdo'&&start!=null){
   const [url,width,height,view]=device.face;
   return '<svg class="controllerArt" viewBox="398 -7 404 190" role="img" aria-label="8BitDo SN30 Pro startup buttons">'+photo(url,width,height,false)+
    [device.points[start],device.points[5]].map(ring).join('')+'</svg>'+svg;
  }
  return svg;
 }
 return {draw};
})();
