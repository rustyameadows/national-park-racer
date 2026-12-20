// Paint one kilometre of the 4 m terrain ring while it is still on the
// worker. Smoothing operates on cover, never on the physical shoreline.
const sage=[153,170,123],dune=[232,197,148],gully=[208,166,114];
const meadow=[197,205,149],pine=[113,165,134],stone=[220,199,167];
const lake=[93,172,183],snow=[239,242,231];
const clamp=x=>Math.max(0,Math.min(1,x));
export function shadeInset(grid,arid,district){
 const red=district==='VOGS';
 const clay=[234,183,136],juniper=[158,153,103],mesa=[205,118,72];
 const w=257,n=w*w;
 const {type,height,stone:mass,density}=grid;
 const rgba=new Uint8ClampedArray(n*4);
 for(let j=0,k=0;j<w;j++)for(let i=0;i<w;i++,k++){
  const c=type[k],x0=i?k-1:k,x1=i<w-1?k+1:k,z0=j?k-w:k,z1=j<w-1?k+w:k;
  const dx=(height[x1]-height[x0])*.125,dz=(height[z1]-height[z0])*.125;
  const lit=c===80?1:Math.min(1.19,Math.max(.52,(1+.57*dx+.46*dz)/Math.sqrt(1+1.3*(dx*dx+dz*dz))));
  const edge=clamp((mass[k]*4+mass[x0]+mass[x1]+mass[z0]+mass[z1])/(8*118));
  const leaves=clamp((density[k]*4+density[x0]+density[x1]+density[z0]+density[z1])/(8*195));
  const from=c===80?lake:c===70?snow:red?clay:arid?dune:c===60?stone:meadow;
  const to=red?juniper:arid?sage:pine;
  const ore=red?mesa:arid?gully:stone;
  const water=c===80||c===70;
  const woods=water?0:arid?leaves*.65:Math.min(1,leaves*.733+(c===10?.503:0));
  const exposure=water?0:edge*(1-woods*.85);
  for(let ch=0;ch<3;ch++)rgba[k*4+ch]=lit*((from[ch]*(1-woods)+to[ch]*woods)*(1-exposure)+ore[ch]*exposure);
  rgba[k*4+3]=255;
 }
 return rgba;
}
