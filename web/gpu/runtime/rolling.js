// Each wheel has its own pose in the animation packet. Express the point
// below the hub in the same sprung frame that the ground shader uses.
// This also removes the scale difference between Explore, races and Studio.
// The four values per racer precede the forty pickup transforms, which
// remain the last records of each camera packet.
export const wheelStates=4*12;
export const groundIndex=(frame,slot)=>frame.length-480-wheelStates+slot*4;
export const supportOffset=304;
export const stainOffset=supportOffset+12*4*4;
export const brakeOffset=stainOffset+12*4;
export const apronOffset=brakeOffset+12;
export const gateOffset=apronOffset+4*8;
export const globalFloats=gateOffset+8;
export function supports(out,frame,slot,info){
 const b=32+16*slot;
 const scale2=frame[b]**2+frame[b+4]**2+frame[b+8]**2;
 if(scale2<1e-8)return;
 const inv=1/scale2;
 for(let i=0;i<4;i++){
  const t=220+12*info.tires[i],d=supportOffset+slot*16+i*4;
  const x=frame[t+3]-frame[b+3],y=frame[t+7]-frame[b+7],z=frame[t+11]-frame[b+11];
  const [radius,band]=info.contact[i];
  const lift=radius*Math.sqrt(inv*(frame[t+1]**2+frame[t+5]**2+frame[t+9]**2));
  out[d]=(x*frame[b]+y*frame[b+4]+z*frame[b+8])*inv;
  out[d+1]=(x*frame[b+1]+y*frame[b+5]+z*frame[b+9])*inv-lift;
  out[d+2]=(x*frame[b+2]+y*frame[b+6]+z*frame[b+10])*inv;
  out[d+3]=band*Math.sqrt(inv*(frame[t]**2+frame[t+4]**2+frame[t+8]**2));
 }
}

// Soil on the running band changes over distance. A water crossing washes
// it off. A stopped kart can drip dry without picking up soil. Explore's
// surface numbers come from Rover._refresh_surface. Races supply weather
// and player ford depth. Studio keeps the original dry materials.
export function coating(out,slot,dt,speed,surface,air,rain,snow,ford,reset){
 const i=stainOffset+4*slot;
 const grounded=air<.094;
 const travel=grounded?Math.abs(speed)*dt:0;
 const water=grounded&&(surface===4||ford>.018);
 const wet=water?1:rain;
 const loose=surface===0||surface===1||surface===6;
 const dirt=water||snow?0:loose?(surface===6?.623:.91):.058;
 const ice=water?0:snow*(loose?.94:.73);
 // Exponential response keeps the visual state stable at 30, 60 or 120 Hz.
 const approach=(a,b,t)=>b+(a-b)*Math.exp(-t);
 out[i]=reset?dirt*.45:approach(out[i],dirt,travel*(water?.98:loose?.33:.045)+(water?dt*2.:0.));
 out[i+1]=reset?wet:approach(out[i+1],wet,wet>out[i+1]?dt*8.:dt*.059+travel*.064);
 out[i+2]=reset?ice*.47:approach(out[i+2],ice,water?travel+dt*3.:travel*.325);
 out[i+3]=air;
}
