// A dedicated geometry worker. Terrain requests finish atomically. The thread
// never sees a GPU device, game state, keyboard or network credentials.
import {trackBed,bridgeBeds,pavedAreas,shadePads} from './mojave-forms.js';
import {valleyPage} from './valley.js';
import {pitchGrades} from './campgrounds.js';
import {groveGrades} from './mariposa.js';
import {shadeInset} from './inset.js';
import {pullouts,pointParking,ridgeParking,solParking} from './pullouts.js';
import {foundation} from './boulevard.js';
import {landing,abutment,west,bank} from './mora.js';
import {pointGrade,apron as pointApron} from './glacier.js';
import {arrivals,landingY} from './arrivals.js';
import {junction} from './pass.js';
import {apron} from './garden.js';
import {lighting} from './insolation.js';
import {heights,read,lookout,arrival,atView,finish} from './keys.js';
import {cliff,course,withinCreek} from './bridalveil.js';
import {cut,inArea,terrace,covered,turnout} from './wawona.js';
import {berm} from './headlands.js';
import {Banks,waterCell} from './water.js';
import {ledge} from './hurricane.js';
import {solGrades,fallsCut,solPad,woodsPaths} from './solduc.js';
import {profileRidge,slopeApron} from './ridge-profile.js';
import {plant,nursery} from './understory.js';
import {clamp,smooth,unpack,bilinear,District,radius,W,span,maskSide,tile,roadWidth} from './land.js';

export class Field extends District {
 constructor(meta,vertical,paths,rim,visit,scale){
  super(meta,vertical,paths,meta.regionOnly?rim:null);
  if(meta.code==='YOSE')groveGrades(this);
  if(meta.code==='OLYM'){profileRidge(this);solGrades(this)}
  this.pages=new Map();this.rim=new Float32Array(rim.buffer);
  this.home=visit;this.scale=scale;this.datum=meta.utm[2];
 }
 // Derive both the physical grade and the painted edge from the centreline.
 // On switchbacks choose the nearest segment, never their average.
 trace(x,z){
  const a=new Uint8Array(maskSide**2*4);
  new Uint32Array(a.buffer).fill(0xff0000ff);
  // Independent distances to highway, access road and dirt lane. Keep
  // them at one metre in level one of the same texture. Level zero keeps
  // the full precision for the double yellow lines and the tyre contacts.
  const junctions=new Uint8Array(maskSide*maskSide);
  const sq=new Float32Array(maskSide*maskSide).fill(1024);
  const priority=this.meta.stage?new Uint8Array(maskSide*maskSide):null;
  const fall=new Float32Array(maskSide*maskSide);
  const r=span*.5,w=maskSide;
  const offx=x-r,offz=z-r;
  for(const e of this.nearby(x,z,r+12)){
   if(!e.kind||this.meta.code==='YOSE'&&covered(e))continue;
   const kind=e.forest||e.kind===1&&this.meta.code==='OLYM'&&this.meta.names[e.name]==='Hurricane Hill Nature Trail'?2:e.kind;
   const trail=kind===1;
   const reach=trail?3:10;
   let ax=e.x,az=e.z,bx=ax+e.dx,bz=az+e.dz;
   if(Math.min(ax,bx)>x+r+reach||Math.max(ax,bx)<x-r-reach||Math.min(az,bz)>z+r+reach||Math.max(az,bz)<z-r-reach)continue;
   const n=Math.max(1,Math.ceil(Math.sqrt(1/e.inv)/6));
   let h0=0,h1=0;
   const bed=t=>{
    if(e.deck)return e.deck[0]+(e.deck[1]-e.deck[0])*t-this.datum;
    if(e.joinAltitude!==undefined&&t>=1)return e.joinAltitude-this.datum;
    const u=ax+e.dx*t,v=az+e.dz*t;
    // Road grading follows the DEM along the centreline. A short, symmetric
    // filter keeps a taxiing kart off the slope of a road cut or ditch.
    return this.y(u,v)*.52+.12*(this.y(u+5,v)+this.y(u-5,v)+this.y(u,v-5)+this.y(u,v+5));
   };
   if(!trail)h0=bed(0);
   for(let part=0;part<n;part++){
    const t=part/n,xx=ax+t*e.dx,zz=az+t*e.dz,dx=e.dx/n,dz=e.dz/n;
    if(!trail)h1=bed((part+1)/n);
    const left=Math.max(0,Math.floor((Math.min(xx,xx+dx)-reach-offx)*2));
    const right=Math.min(w-1,Math.ceil((Math.max(xx,xx+dx)+reach-offx)*2));
    const top=Math.max(0,Math.floor((Math.min(zz,zz+dz)-reach-offz)*2));
    const bottom=Math.min(w-1,Math.ceil((Math.max(zz,zz+dz)+reach-offz)*2));
    for(let j=top;j<=bottom;j++)for(let i=left;i<=right;i++){
     const px=i*.5+offx-xx,pz=j*.5+offz-zz;
     const s=clamp((px*dx+pz*dz)*e.inv*n*n,0,1);
     const d=(px-dx*s)**2+(pz-dz*s)**2;
     if(d>reach*reach)continue;
     const k=j*w+i,l=k*4;
     const gap=Math.sqrt(d);
     if(e.forest)a[l+3]=Math.min(Math.round(gap*8),a[l+3]);
     if(trail){a[l+3]=Math.min(Math.round(gap*8),a[l+3]);continue}
     if(kind!==2&&((i|j)&1)===0&&gap<7.96){
      const h=j*w+2*i+6-kind;
      junctions[h]=Math.max(junctions[h],255-Math.round(gap*32));
     }
     // A gravel spur ending on the centreline must not cut a triangular
     // notch out of the main road. Within either road's width, prefer
     // the higher class. Outside both, grade the nearest shoulder.
     const prior=a[l+1]&7;
     if(priority){
      if(priority[k]&&(!e.stage||gap>=6.48))continue;
      if(e.stage&&gap<6.48){
       if(priority[k]&&d>=sq[k])continue;
       priority[k]=1;
      }
     }
     if(!priority?.[k]){
      if(prior===kind){if(d>=sq[k])continue}
      else if(prior){
       const existing=sq[k]<roadWidth(prior)**2,incoming=gap<roadWidth(kind);
       if(existing?(!incoming||prior>kind):(!incoming&&d>sq[k]))continue;
      }
     }
     sq[k]=d;
     // Preserve the signed distance across the centre line. A half-metre
     // texel may cover both painted stripes and a sliver of road.
     const sign=(px*dz-pz*dx)<0?-1:1;
     const signed=4096+sign*Math.min(4095,Math.round(gap*384));
     if(this.meta.flares)a[l+2]=e.widen?Math.round(24*(e.widen[0]+(e.widen[1]-e.widen[0])*(part+s)/n)):0;
     a[l]=signed>>5;a[l+1]=kind+((signed&31)<<3);fall[k]=h0+(h1-h0)*s;
    }
    h0=h1;
   }
  }
  if(this.meta.code==='JOTR'){arrival(x,z,a);apron(x,z,a);pullouts(x,z,a);arrivals(x,z,a,this,fall)}
  if(this.meta.code==='YOSE'){turnout(x,z,a);junction(x,z,a);pointParking(x,z,a)}
  if(this.meta.code==='OLYM')landing(x,z,a,this,fall);
  if(this.meta.courts)pavedAreas(this.meta.courts,a,offx,offz,w,priority);
  this.road=a;this.bed=fall;this.junctions=junctions;
 }
 // Secondary map for long views from ridges and straight roads. Only
 // repaint this when a new half-kilometre district comes into range.
 // Each channel stores sub-pixel coverage over a two-metre square.
 approach(x,z,width){
  const r=width,w=width;
  const a=new Uint8Array(w*w*4);
  for(const e of this.nearby(x,z,r+6)){
   if(e.kind<4||!Number.isFinite(e.inv)||this.meta.code==='YOSE'&&covered(e))continue;
   const {dx,dz}=e,ox=e.x-(x-r),oz=e.z-(z-r);
   const u0=Math.max(0,Math.floor((Math.min(ox,ox+dx)-6)/2));
   const u1=Math.min(w-1,Math.ceil((Math.max(ox,ox+dx)+6)/2));
   const v0=Math.max(0,Math.floor((Math.min(oz,oz+dz)-6)/2));
   const v1=Math.min(w-1,Math.ceil((Math.max(oz,oz+dz)+6)/2));
   const half=roadWidth(e.kind)+(e.widen?.[0]||0),channel=e.kind===4?1:0;
   for(let j=v0;j<=v1;j++)for(let i=u0;i<=u1;i++){
    const u=i*2-ox,v=j*2-oz,t=clamp((u*dx+v*dz)*e.inv,0,1);
    const d=Math.sqrt((u-dx*t)**2+(v-dz*t)**2);
    if(d>half+1.04)continue;
    const pos=4*(j*w+i)+channel;
    a[pos]=Math.max(a[pos],Math.round(255*(1-smooth(half-1.,half+1.,d))));
   }
  }
  lighting(this,x,z,w,a);
  return a;
 }
 relief(x,z,old){
  // Overlap always carries identical measurements from the same lattice.
  // Select the sheet furthest from its skirt, independent of request order.
  let sheet,margin=0;
  for(const g of this.cuts){
   const a=x-g.x,b=z-g.z;
   const edge=Math.min(a,b,g.width-a-1,g.height-b-1);
   if(edge>margin){sheet=g;margin=edge;if(edge>=g.skirt)break}
  }
  if(!sheet)return old;
  return old+(read(sheet,x,z)-old)*smooth(1,sheet.skirt,margin);
 }
 y(x,z){
  const ux=(x-this.x0)*.125,vz=(z-this.z0)*.125;
  const ix=Math.floor(ux/256),iz=Math.floor(vz/256);
  const page=this.pages.get(iz*this.width+ix);
  const h=!page||ix<0||ix>=this.width?this.baseY(x,z):bilinear(page.q,257,ux-ix*256,vz-iz*256);
  let primary=this.precision?lookout(this.precision,x,z,h):h;
  if(this.cuts)primary=this.relief(x,z,primary);
  if(this.meta.code==='JOTR')primary=foundation(x,z,primary);
  if(this.alpine)for(const grid of this.alpine)primary=lookout(grid,x,z,primary);
  return (this.beachSurvey?lookout(this.beachSurvey,x,z,primary):primary)-this.datum;
 }
 rimY(x,z,h){
  const a=this.home,dx=x-a[0],dz=z-a[1],n=a[2];
  const dist=Math.max(-dx,-dz,dx-n,dz-n);
  if(dist>55||dist< -12)return h;
  const side=dist===-dz?0:dist===dz-n?1:dist===-dx?2:3;
  const f=clamp(side<2?dx:dz,0,n-.00001),k=Math.floor(f);
  const i=side*(n+1)+k;
  const value=this.rim[i]+(this.rim[i+1]-this.rim[i])*(f-k);
  return value+(h-value)*smooth(0,55,dist);
 }
 sample(x,z,dx,dz){
  const distance=Math.max(Math.abs(dx),Math.abs(dz));
  const ux=(x-this.x0)*.125,vz=(z-this.z0)*.125;
  const ix=Math.floor(ux/256),iz=Math.floor(vz/256);
  const local=ix>=0&&ix<this.width?this.pages.get(iz*this.width+ix):null;
  const stride=this.base.width;
  const bx=clamp(ux/16,0,stride-1.00001),bz=clamp(vz/16,0,this.base.q.length/stride-1.00001);
  const distant=bilinear(this.base.q,stride,bx,bz);
  let h=distant;
  let c=this.base.c[Math.round(bz)*stride+Math.round(bx)];
  let habitat=.0,stone=.0;
  if(this.mountains&&distance>4536){
   // A vista needs real topography well beyond the playable boundary.
   // End the UTM tangent plane with the drop of a spherical horizon.
   const background=read(this.mountains,x,z);
   const curvature=(dx*dx+dz*dz)/12742000;
   h+=(background-curvature-h)*smooth(4536,11008,distance);
   if(this.meta.pacific){
    if(distance>9136&&background<.55)c=80;
    else if(distance>9136&&(c===80||c===0))c=background<1310?10:60;
   }else if(x>0&&z>39000&&background< -65)c=80;
  }
  // Keep the valley skyline through Half Dome when looking east out of
  // the Wawona portal. These two extra horizon pages are still optional.
  const panorama=this.meta.code==='YOSE'&&x> -6250&&x<8770&&z> -6120&&z<7392;
  if(distance>826&&(distance<7632||panorama&&distance<16400)){
   const ex=Math.floor(ux/1024),ez=Math.floor(vz/1024);
   const hill=ex>=0&&ex<this.width/4?this.pages.get('v'+(ez*this.width/4+ex)):null;
   if(hill){
    const tx=ux/4-ex*256,tz=vz/4-ez*256;
    const i=Math.round(tz)*257+Math.round(tx);
    const fade=panorama?smooth(13536,16400,distance):smooth(4736,7632,distance);
    h+=(bilinear(hill.q,257,tx,tz)-h)*(1-fade);
    if(fade<.65)c=hill.c[i];
    habitat=(hill.cover[i]&15)*(1-fade)/15;
    stone=(hill.cover[i]>>4)*(1-fade)/15;
   }
  }
  if(local&&distance<2020){
   const tx=ux-ix*256,tz=vz-iz*256;
   const close=bilinear(local.q,257,tx,tz);
   const q=Math.round(tz)*257+Math.round(tx);
   const fade=smooth(1000,2020,distance);
   h=close+(h-close)*fade;
   if(fade<.5)c=local.c[q];
   habitat=((local.cover[q]&15)/15)*(1-fade)+habitat*fade;
   stone=((local.cover[q]>>4)/15)*(1-fade)+stone*fade;
  }
  if(this.shore&&distance<=256){
   const value=waterCell(this.shore,dx,dz);
   if(value===2)c=80;
   if(value===1&&c===80)c=60;
  }
  // Outside the western extent of WorldCover, nodata is open sea.
  if(c===0&&this.meta.pacific&&x<this.pacific(z)-64)c=80;
  // Across the intertidal strip the national DEM has a sharp step to
  // water. Feather it into the surveyed beach, keeping every hillside
  // and the landward extent of the forest in their original positions.
  if(this.meta.pacific&&x< -53050&&z> -9664&&z< -9145){
   const band=this.pacific(z),shore=x-band;
   const blend=smooth(-9664,-9619,z)*(1-smooth(-9225,-9145,z));
   const drift=x-berm(z);
   if(drift<19){
    const slope=Math.max(0,shore);
    const ripple=.094*Math.sin(shore*.32+z*.124)+.109*Math.sin(z*.251+drift*.316);
    const bound=3.76+.057*drift;
    const run=Math.min(1.87,slope*.112)+.014*Math.max(0,slope-13.)+.13*Math.sin(z*.108);
    const height=Math.max(run,bound)+ripple;
    const grade=-1/3+height*smooth(0,7,slope);
    const fit=blend*(1.-smooth(-5.,19.,drift));
    h+=(grade-h)*fit;
    if(fit>.5){c=shore<=0?80:60;habitat=0;stone=0}
    else if(c===80&&shore>12&&blend>.5)c=60;
   }
  }
  if(this.precision)h=lookout(this.precision,x,z,h);
  if(this.alpine&&distance<3584)for(const grid of this.alpine)h=lookout(grid,x,z,h);
  if(this.beachSurvey){
   h=lookout(this.beachSurvey,x,z,h);
   // On the road service map, the estuary and the open Pacific can be
   // only one pixel apart at the parking loop. Keep the gravel bar dry.
   if(x< -52556&&z> -7516&&z< -6980){
    const shore=x-this.pacific(z),m=smooth(-7516,-7450,z)*(1-smooth(-7062,-6980,z));
    if(shore<10)h+=(Math.max(.02,1.16+shore*.131)-h)*(1-smooth(-1,10,shore))*m;
    if(m>.5&&x< -52570){
     if(shore<=0)c=80;
     else if(shore<42||c===80&&h>2.6){c=60;stone=0;habitat=0}
    }
   }
  }
  // The land-cover mask cuts across the high rock faces at the
  // Quillayute mouth. Their bare walls rise above the tide line. Keep
  // the water material on the ocean, even on a far 32 m ring.
  if(this.meta.pacific&&x> -53930&&x< -53012&&z> -6480&&z< -5350){
   if(h>3.81&&c===80){c=60;stone=.96;habitat=0}
   if(h>7.71&&z< -6200){c=60;stone=.84;habitat*=.18}
   if(h<3.01)c=80;
  }
  if(this.cuts){
   if(distance<300)h+=(this.relief(x,z,h)-h)*(1-smooth(182,300,distance));
   else if(distance>6400)h-=(dx*dx+dz*dz)/12742000;
  }
  if(this.meta.code==='JOTR')h=foundation(x,z,h,distance);
  h-=this.datum;
  if(distance<256){
   const k=(dz*2+512)*1024+dx*2+512;
   const kind=this.road[k*4+1]&7;
   if(kind===3){c=50;habitat=0;stone=0}
   else if(kind){
    const d=Math.abs(32*(this.road[k*4]-128)+(this.road[k*4+1]>>3))/384,road=roadWidth(kind)+(this.meta.flares?this.road[k*4+2]/24:0);
    // Fit the measured road surface and a narrow gravel verge before
    // dropping to water. A snapped shore vertex must not pull the painted
    // edge of the road below the lake, even when the two lines coincide.
    const fit=(1-smooth(road+.48,road+(this.meta.flares?3.28:5.25),d))*(1-smooth(188,255,distance))*
     (this.precision?smooth(112,179,Math.max(Math.abs(x+1395),Math.abs(z-9750))):1);
    h+=(this.bed[k]-h)*fit;
    if(d<=road+.34)c=50;
    else if(c===80&&d<=road+(kind===6?2.21:1.54))c=60;
   }
  }
  if(this.meta.code==='JOTR'&&distance<512)h=landingY(x,z,h+this.datum)-this.datum;
  if(this.alpine&&distance<292)h=ledge(x,z,h+this.datum)-this.datum;
  if(this.precision&&atView(x,z))h=finish(h,x,z);
  if(this.meta.code==='YOSE'&&inArea(x,z)){
   h=cut(x,z,h);
   if(x> -7706&&terrace(x,z)<.68){c=50;habitat=0;stone=0}
  }
  if(this.meta.code==='YOSE'&&x> -5060&&x< -4860&&z>2930&&z<3130)h=cliff(x,z,h);
  if(this.meta.code==='YOSE'&&withinCreek(x,z)){
   const d=course(x,z);
   if(d<0&&c!==50)c=80;
   else if(c===80&&x> -5067&&z>2968)c=60;
  }
  if(this.meta.code==='YOSE'&&x>1151&&x<1582&&z>1659&&z<2740){
   h=pointGrade(x,z,h+this.datum)-this.datum;
   if(x>1556&&x<1575&&z>1824&&z<1840&&Math.hypot(x-1565,z-1832)<8.5){c=60;habitat=0;stone=.9}
   if(pointApron(x,z)){c=50;habitat=0;stone=0}
  }
  if(this.precision?.name==='mora'&&Math.abs(x+51248)<116&&Math.abs(z+7342)<122){
   const t=Math.abs(west(x,z)),s=Math.abs(bank(x,z));
   if(t<83&&s<10)h=abutment(x,z,h+this.datum)-this.datum;
   if(h+this.datum<2.62)c=80;
   else if(c===80&&h+this.datum>3.13)c=60;
   if(t>=34.1&&s<4.31&&t<45)c=50;
  }
  if(this.precision?.name==='solduc')h=solPad(x,z,h+this.datum)-this.datum;
  if(this.precision?.name==='solduc'&&Math.abs(x-8546)<78&&Math.abs(z+9754)<49){
   h=fallsCut(x,z,h+this.datum)-this.datum;
   if(h+this.datum<599.33){c=60;habitat=0;stone=.85}
  }
  if(!this.meta.regionOnly)h=this.rimY(x,z,h);
  if(this.siteRim){
   const ex=x-9264,ez=z-1480;
   const border=Math.max(-ex,-ez,ex-1344,ez-1216);
   if(border> -12&&border<52){
    const start=border===-ez?0:border===ez-1216?1345:border===-ex?2690:3907;
    const f=start<2690?clamp(ex,0,1344):clamp(ez,0,1216);
    const y=this.siteRim[start+f];h=y+(h-y)*smooth(0,52,border);
   }
  }
  this.cover=c;this.density=habitat;this.stone=stone;
  return h;
 }
 build(x,z){
  if(this.meta.regionOnly)this.cuts=Array.from(this.pages.values()).filter(g=>g.skirt);
  this.precision=this.pages.get('lookout')||this.pages.get('garden')||this.pages.get('twin')||this.pages.get('tioga')||this.pages.get('mora')||this.pages.get('glacier')||this.pages.get('solduc')||this.pages.get('mariposa');
  if(this.precision?.name==='solduc'||this.precision?.name==='mariposa')slopeApron(this,this.precision);
  this.beachSurvey=this.pages.get('rialto');
  this.alpine=null;
  if(this.meta.pacific&&x>27600){
   const grids=['hurricane','hillrise','ridgecenter','hillsummit'].map(k=>this.pages.get(k)).filter(Boolean);
   for(const grid of grids)slopeApron(this,grid);
   if(grids.length)this.alpine=grids;
  }
  this.mountains=this.pages.get('skyline')||this.pages.get('strait');
  this.trace(x,z);
  this.shore=this.banks?.draw(x,z);
  const N=radius*2;
  // Nested rings on a fixed global grid. Vertices on the outer seam are
  // interpolated onto the NEXT ring, so LOD changes have no open seams.
  const levels=this.meta.regionOnly?[1,4,8,16,32,64,128,256,512]:this.mountains?(this.meta.pacific?[1,4,16,32,64,128,256,512,1024]:[1,4,16,64,128,256,512,1024]):
   this.meta.code==='JOTR'?[1,4,16,64,256]:[1,4,16,32,64,128,256];
  const count=levels.reduce((n,step,i)=>n+64-(i?(8*levels[i-1]/step)**2:0),0);
  const vb=new Uint8Array(count*(tile+1)**2*32);
  const floats=new Float32Array(vb.buffer),snorm=new Int8Array(vb.buffer);
  const blocks=[],grids=[];
  for(const step of levels){
   const height=new Float32Array(W*W),type=new Uint8Array(W*W),density=new Uint8Array(W*W),stone=new Uint8Array(W*W);
   for(let j=0,k=0;j<W;j++)for(let i=0;i<W;i++,k++){
    const dx=(i-radius)*step,dz=(j-radius)*step;
    height[k]=this.sample(x+dx,z+dz,dx,dz);type[k]=this.cover;density[k]=Math.round(this.density*255);stone[k]=Math.round(this.stone*127);
   }
   grids.push({step,height,type,density,stone});
  }
  if(this.meta.code==='JOTR')pitchGrades(this,x,z,grids);
  // The tyres still use the measured surface. Recess only the visual
  // copy under a fixed sculpt, so a changing clipmap never fills in an
  // undercut or bridges two adjacent towers.
  const alt=grids[0].height;
  if(this.meta.code==='AMBO')shadePads(this.kit?.fixtures,x,z,alt,radius);
  const tracks=trackBed(this.meta.tracks,grids,x,z,radius);
  const spans=bridgeBeds(this.meta.spans,alt,x,z,radius,this.meta.stage);
  if(this.faces){
   // Keep real ground for all instance roots. Recessing the render
   // copy must not bury the vegetation under an authored ledge.
   for(let i=0;i<3;i++)grids[i].support=grids[i].height.slice();
   grids[0].height=alt.slice();
   for(const [px,pz,rx,rz,foot,rim] of this.faces){
    const floor=foot-this.datum;
    for(const {height,step} of grids){
     const u=px-x,v=pz-z;
     if(Math.abs(u)>rx+step*radius||Math.abs(v)>rz+step*radius)continue;
     const x0=Math.max(0,Math.ceil((u-rx)/step)+radius),x1=Math.min(N,Math.floor((u+rx)/step)+radius);
     const z0=Math.max(0,Math.ceil((v-rz)/step)+radius),z1=Math.min(N,Math.floor((v+rz)/step)+radius);
     for(let j=z0;j<=z1;j++)for(let i=x0;i<=x1;i++){
      const k=j*W+i;
      const rise=height[k]-floor;
      if(rise<=9.)continue;
      const w=Math.min(rx-Math.abs((i-radius)*step-u),rz-Math.abs((j-radius)*step-v));
      height[k]-=Math.min(107,(rise-9)*.87)*smooth(rim*.59,rim+7,w)*smooth(9,24,rise);
     }
    }
   }
  }
  if(this.skyline){
   // The permanent rim takes over outside the local road network.
   // Submerge only the coarse rolling rings. The same outer horizon
   // comes back into view beyond the last measured vista cell.
   for(const {height,step} of grids){
    if(step<16)continue;
    for(let j=0;j<=N;j++)for(let i=0;i<=N;i++){
     const dx=(i-radius)*step,dz=(j-radius)*step;
     const w=Math.max(Math.abs(dx),Math.abs(dz));
     if(w<1412)continue;
     const border=this.meta.code==='VOGS'?32768-Math.max(Math.abs(x+dx+4096),Math.abs(z+dz-12288)):
       40960-Math.max(Math.abs(x+dx),Math.abs(z+dz));
     height[j*W+i]-=602*smooth(1412,2910,w)*smooth(1600,3280,border);
    }
   }
  }
  // Resolve a level from the water interior before fitting the bank. Broad
  // lakes carry one level. A descending river keeps its longitudinal grade.
  const pool=[];
  const fine=grids[0].type;
  for(let j=2;j<N;j+=4)for(let i=2;i<N;i+=4){
   const k=i+j*W;
   if(fine[k]===80&&fine[k-2]===80&&fine[k+2]===80&&fine[k-2*W]===80&&fine[k+2*W]===80)pool.push(alt[k]);
  }
  let waterLevel;
  if(pool.length>=150){
   pool.sort((a,b)=>a-b);
   const low=pool[Math.floor(pool.length*.23)],median=pool[Math.floor(pool.length*.51)];
   if(Math.abs(median-low)<.396)waterLevel=low;
  }
  if(Number.isFinite(waterLevel))for(const {type,height,step} of grids){
   for(let k=0;k<height.length;k++){
    if(type[k]!==80||Math.abs(height[k]-waterLevel)>4.7)continue;
    const x=(k%W-radius)*step,z=(Math.floor(k/W)-radius)*step;
    const m=Math.max(Math.abs(x),Math.abs(z));
    height[k]+=(waterLevel-height[k])*(1.-smooth(320.,920.,m));
   }
  }
  // Shore data used by the tires and the shader comes from the same cells.
  if(!this.meta.flares)for(let j=0;j<2*N;j++)for(let i=0;i<2*N;i++){
   const k=(Math.floor(j*.5))*W+Math.floor(i*.5);
   const f=(i&1)*.5,g=(j&1)*.5;
   const w=(fine[k]===80)*(1-f)*(1-g)+(fine[k+1]===80)*f*(1-g)+(fine[k+W]===80)*(1-f)*g+(fine[k+W+1]===80)*f*g;
   const to=((j+256)*1024+i+256)*4;
   this.road[to+2]=Math.round(w*255);
  }
  let v=0;
  for(let level=0;level<grids.length;level++){
   const {step,height,type,density,stone}=grids[level];
   const wide=grids[level+1];
   const ratio=wide?step/wide.step:0,lower=level?radius*levels[level-1]/step:0;
   const surf=this.meta.pacific&&Array.from({length:W},(_,j)=>this.pacific(z+(j-radius)*step));
   if(wide)for(let j=0;j<W;j++)for(let i=0;i<W;i++){
    const d=Math.max(Math.abs(i-radius),Math.abs(j-radius));
    if(d<radius-18)continue;
    const k=j*W+i,qx=radius+(i-radius)*ratio,qz=radius+(j-radius)*ratio;
    height[k]+=(bilinear(wide.height,W,qx,qz)-height[k])*smooth(radius-18,radius,d);
   }
   for(let bz=0;bz<N;bz+=tile)for(let bx=0;bx<N;bx+=tile){
    if(level&&bx>=radius-lower&&bx<radius+lower&&bz>=radius-lower&&bz<radius+lower)continue;
    let lo=1e6,hi=-1e6;
    const first=v,scale=this.scale;
    for(let j=bz;j<=bz+tile;j++)for(let i=bx;i<=bx+tile;i++){
     const dx=(i-radius)*step,dz=(j-radius)*step;
     const k=j*W+i,h=height[k];
     const face=type[k];
     const nx=height[i>0?k-1:k]-height[i<N?k+1:k];
     const nz=height[j>0?k-W:k]-height[j<N?k+W:k];
     const ny=2*step,inv=127/Math.sqrt(nx*nx+ny*ny+nz*nz);
     const w=v*8,a=v*32;
     floats[w]=(x+dx)*scale;floats[w+1]=h*scale;floats[w+2]=(z+dz)*scale;
     snorm[a+12]=Math.round(nx*inv);snorm[a+13]=Math.round(ny*inv);snorm[a+14]=Math.round(nz*inv);
     snorm[a+15]=stone[k];
     vb[a+16]=face===10?255:0;vb[a+17]=face===30||face===40||face===90?255:face===20?105:0;
     vb[a+18]=face===80?255:0;vb[a+19]=face===70?255:0;
     floats[w+5]=face===60?1:0;floats[w+6]=density[k]/255;
     vb[a+28]=33;
     // Terrain has no instance. Use the spare tag for signed metres on
     // the Pacific shore with 1/16 m precision and no extra vertex bytes.
     if(surf){
      const tide=clamp(Math.round((x+dx-surf[j])*16)+32768,0,65535);
      vb[a+30]=tide&255;vb[a+31]=tide>>8;
     }else if(this.meta.code==='YOSE'&&step<=16&&withinCreek(x+dx,z+dz)){
      const bed=32768+Math.round(course(x+dx,z+dz)*16);
      vb[a+30]=bed&255;vb[a+31]=bed>>8;
     }
     lo=Math.min(lo,h);hi=Math.max(hi,h);v++;
    }
    const e=step*tile*.5;
    blocks.push([first,level,(x+(bx-radius)*step+e)*scale,(hi+lo)*.5*scale,(z+(bz-radius)*step+e)*scale,e*scale,(hi-lo)*.5*scale+.11,e*scale]);
   }
  }
  if(v*32!==vb.byteLength)throw Error('Terrain ring mismatch');
  const mask=this.road,junctions=this.junctions;this.junctions=null;this.road=null;this.bed=null;
  // Keep the finished rise of the road underneath these worn turnouts.
  // Only the asphalt mask and planting exclusion extend into the bays.
  if(this.meta.code==='OLYM'){ridgeParking(x,z,mask);solParking(x,z,mask,junctions)}
  const bridge=this.precision?.name==='mora'&&Math.abs(x+51248)<201&&Math.abs(z+7342)<201?this.datum:0;
  const falls=this.precision?.name==='solduc'?this.datum:0;
  if(falls)woodsPaths(x,z,mask);
  // Use a narrow road profile only while grading the path. Hand back the
  // original soil, forest pigment, skid response and wheel sounds.
  if(falls)for(let k=0;k<mask.length;k+=4){
   if((mask[k+1]&7)===2){mask[k]=255;mask[k+1]=0}
  }
  const patch={vb,blocks,alt,mask,spans,tracks,courts:!!this.meta.courts,flares:!!this.meta.flares,junctions,x,z,type:fine,bridge,falls,grove:this.precision?.name==='mariposa',inset:shadeInset(grids[1],this.meta.code==='JOTR',this.meta.code),garden:this.precision?.name==='garden'};
  // Beyond the contact grid, the campground silhouettes still have to
  // sit on the same slope as their props. Reuse the existing 4 m ring.
  if(this.meta.code==='JOTR'&&valleyPage(x,z))patch.valleyBed=grids[1].height;
  if(Number.isFinite(waterLevel))patch.level=waterLevel*this.scale;
  // Root distant trunks and granite feet on the very same triangles
  // shown on screen, including the overlap of two resolutions.
  if(this.kit){
   this.surface=grids;
   patch.vegetation=plant(this,patch);
   this.surface=null;
  }
  return patch;
 }
}

let field;
if(typeof self!=='undefined'&&typeof document==='undefined')self.onmessage=event=>{
 const {action,id,meta,vertical,paths,rim,visit,scale,x,z,keep,pages}=event.data;
 try{
  if(action==='nursery'){
   field.layers=Object.fromEntries(event.data.data.heights.map(a=>[a.name,a]));
   field.faces=event.data.data.faces;
   field.kit=nursery(event.data.data);field.skyline=event.data.data.skyline;
   if(event.data.data.banks)field.banks=new Banks(event.data.data.banks);
   return;
  }
  if(action==='art'){field.siteRim=event.data.edge;return}
  if(action==='start'){
   field=new Field(meta,vertical,paths,rim,visit,scale);
  }else{
   for(const key of field.pages.keys())if(!keep.includes(key))field.pages.delete(key);
   for(const [key,bytes] of pages){
    const spec=field.layers?.[key];
    field.pages.set(key,spec?heights(spec,bytes):unpack(bytes,257));
   }
   const start=performance.now(),patch=field.build(x,z);
   const parts=[patch.vb.buffer,patch.alt.buffer,patch.mask.buffer,patch.junctions.buffer,patch.type.buffer,patch.inset.buffer];
   if(patch.valleyBed)parts.push(patch.valleyBed.buffer);
   if(patch.vegetation)for(const a of Object.values(patch.vegetation))parts.push(a.buffer);
   if(event.data.longRoad){
    const [u,v,n,final]=event.data.longRoad;
    patch.approach=field.approach(u,v,n);patch.overview=[u,v,n,final];
    parts.push(patch.approach.buffer);
   }
   self.postMessage({id,patch,ms:Math.round(performance.now()-start)},parts);
  }
 }catch(e){self.postMessage({id,error:e.message+' '+e.stack})}
};
