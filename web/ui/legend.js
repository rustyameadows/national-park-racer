'use strict';
// Button indices here are physical positions. Only the legend for an action
// follows its remap. In particular, the face of the tester stays put.
const Legend=(()=>{
 const names={
  xbox:['A','B','X','Y','LB','RB','LT','RT','View','Menu','LS','RS'],
  switch:['B','A','Y','X','L','R','ZL','ZR','−','+','Left click','Right click'],
  ps5:['Cross','Circle','Square','Triangle','L1','R1','L2','R2','Create','Options','L3','R3'],
  ps4:['Cross','Circle','Square','Triangle','L1','R1','L2','R2','Share','Options','L3','R3'],
  bitdo:['B','A','Y','X','L','R','L2','R2','Select','Start','L3','R3'],
  generic:['Bottom','Right','Left','Top','Left bumper','Right bumper','Left trigger','Right trigger','Select','Start','L3','R3']
 };
 names.switch2=names.switch;
 const types={xbox:0,hub:0,switch:1,switch2:1,bitdo:1,ps:2,ps5:2,ps4:2,generic:3};
 const tail=['D-pad up','D-pad down','D-pad left','D-pad right','Left stick','Right stick'];
 function name(f,i){
  return i>=12?tail[i-12]:(names[f]||names[f==='ps'?'ps5':'xbox'])[i];
 }
 const symbol=(f,i)=>{
  if(f==='bitdo'){
   if(i===6||i===7)return symbol('ps5',i);
   if(i===8||i===9)return symbol('ps5',i===8?22:23);
   if(i===18)return symbol('switch',19);
  }
  if(f==='switch2'&&i===18)return symbol('switch',20);
  const pos=f==='ps4'&&[8,9,18].includes(i)?({8:20,9:21,18:19})[i]:i;
  return String.fromCharCode(0xe100+32*(types[f]??3)+pos);
 };
 const physical=(pad,i)=>pad?.map[i]??i;
 const text=(pad,i)=>name(pad?.family||'xbox',physical(pad,i));
 function glyph(f,i){
  const label=i===18?Pads.families[f]:name(f,i);
  // Generic devices have no guaranteed legends on the shoulders.
  if(f==='generic'&&i>=4&&i<10||f==='bitdo'&&(i===8||i===9))return '<b class="wordKey">'+label+'</b>';
  return '<i class="padGlyph" role="img" aria-label="'+label+'" title="'+label+'">'+symbol(f,i)+'</i>';
 }
 function key(pad,i){
  if(pad&&i<16&&!pad.available[physical(pad,i)])return '<span class="noKey" title="Unavailable">–</span>';
  return glyph(pad?.family||'xbox',physical(pad,i));
 }
 function engine(pad){
  if(!pad)return '';
  return Array.from({length:18},(_,i)=>{
   const pos=physical(pad,i);
   if(i<16&&!pad.available[pos])return '–';
   if(pad.family==='generic'&&pos>=4&&pos<10)return ['L','R',symbol('xbox',6),symbol('xbox',7),'−','+'][pos-4];
   return symbol(pad.family,pos);
  }).join('');
 }
 return {name,symbol,key,glyph,text,engine};
})();
