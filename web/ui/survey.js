'use strict';
// Decode the same byte planes stored by meshcodec.py. JS does the integer
// prefix sums in typed arrays. Godot imports the resulting float buffers.
function parkTerrain(){
 const blocks=new Map();
 function load(bytes){
  const h=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
  if(h.getUint32(0,true)!==0x32474250)throw Error('Unknown survey format');
  const length=h.getUint32(4,true),stub=bytes.slice(8,8+length);
  let p=8+length;
  while(p<bytes.length){
   const id=h.getUint32(p,true),kind=h.getUint8(p+4),tiles=h.getUint16(p+5,true);
   const side=h.getUint32(p+7,true),size=h.getUint32(p+11,true);
   p+=15;
   const grid=kind===2?Math.ceil(side/4):side;
   const expected=tiles*(kind===0?side*8+side*side*4:kind===3?side*side*3:grid*grid*10);
   if(!tiles||!side||kind>3||(kind===3&&tiles!==1)||size!==expected||p+size>bytes.length||blocks.has(id))throw Error('Invalid terrain patch');
   blocks.set(id,{kind,tiles,side,grid,body:bytes.subarray(p,p+size)});
   p+=size;
  }
  return stub;
 }
 async function unpack(buffer){
  const stream=new Blob([buffer]).stream().pipeThrough(new DecompressionStream('gzip'));
  return load(new Uint8Array(await new Response(stream).arrayBuffer()));
 }
 function take(id){
  const record=blocks.get(id);
  if(!record)throw Error('Missing terrain patch '+id);
  blocks.delete(id);
  const {kind,tiles,side,grid,body}=record;
  const n=tiles*side*side;
  if(kind===3){
   // Exact RGB relief for the original trail map. Keep the channel
   // accumulation separate from the final green restoration.
   const rgb=new Uint8Array(n*3);
   for(const channel of [1,0,2]){
    const vertical=new Uint8Array(side);
    for(let y=0;y<side;y++){
     let v=0;
     for(let x=0;x<side;x++){
      const i=y*side+x;
      vertical[x]+=body[channel*n+i];
      v+=vertical[x];
      rgb[3*i+channel]=v+(channel===1?0:rgb[3*i+1]);
     }
    }
   }
   return rgb;
  }
  if(kind===0){
   const out=new Uint32Array(n*3);
   const axes=new DataView(body.buffer,body.byteOffset,tiles*side*8);
   const east=tiles*side*4,base=2*east;
   let v=0;
   for(let t=0;t<tiles;t++){
    const row=t*side;
    for(let z=0;z<side;z++){
     const north=axes.getUint32(east+4*(row+z),true);
     let h=0;
     for(let x=0;x<side;x++,v++){
      const s=base+v;
      h=(h+(body[s]|body[s+n]<<8|body[s+n*2]<<16|body[s+n*3]<<24))|0;
      out[3*v]=axes.getUint32(4*(row+x),true);
      out[3*v+1]=h;
      out[3*v+2]=north;
     }
    }
   }
   return new Uint8Array(out.buffer);
  }
  const m=grid*grid*tiles,colors=kind===2?8:255;
  const out=new Float32Array(n*7);
  for(let channel=0;channel<7;channel++){
   const normal=channel<3,s=m*(normal?2*channel:channel+3);
   const offset=normal?channel:(3*n+channel-3);
   for(let t=0;t<tiles;t++){
    for(let y=0;y<grid;y++){
     let prior=0;
     const row=s+(t*grid+y)*grid;
     for(let x=0;x<grid;x++){
      const i=row+x;
      if(normal)prior=((prior+(body[i]|body[i+m]<<8))<<16)>>16;
      else prior=(prior+body[i])&255;
      const value=normal?prior/2048:prior/colors;
      const stride=normal?3:4;
      if(kind===1){
       out[offset+((t*grid+y)*grid+x)*stride]=value;
      }else{
       const endY=Math.min(y*4+4,side),endX=Math.min(x*4+4,side);
       for(let j=y*4;j<endY;j++){
        const start=offset+((t*side+j)*side)*stride;
        for(let k=x*4;k<endX;k++)out[start+k*stride]=value;
       }
      }
     }
    }
   }
  }
  return new Uint8Array(out.buffer);
 }
 return {take,load,unpack,has:id=>blocks.has(id),remaining:()=>blocks.size};
}
if(typeof module!=='undefined'&&module.exports)module.exports=parkTerrain;
