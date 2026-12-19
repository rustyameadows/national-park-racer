// USGS cross-sections through the hanging valley in metres above 1208 m.
const plunge=[-85, -68, -53, -38, -26, -20, -15, -11, -8, -6, -4, -2, 0, 2, 5, 8, 16, 26, 41],lateral=[-39, -28, -20, -14, -9, -5, -2, 1, 5, 8, 13, 19, 27, 39];
const rock=[
 [93, 84, 76, 58, 46, 44, 44, 45, 46, 47, 47, 49, 52, 59],
 [95, 64, 63, 62, 62, 63, 62, 62, 62, 62, 61, 62, 66, 68],
 [114, 94, 84, 63, 63, 64, 63, 63, 65, 66, 68, 70, 76, 81],
 [175, 131, 92, 63, 66, 64, 64, 65, 66, 68, 71, 73, 77, 89],
 [244, 212, 148, 91, 71, 69, 71, 72, 72, 73, 74, 76, 80, 87],
 [260, 191, 150, 96, 92, 88, 85, 83, 85, 85, 84, 80, 81, 87],
 [264, 226, 226, 118, 100, 101, 101, 101, 101, 100, 98, 101, 98, 94],
 [266, 257, 246, 222, 135, 118, 110, 106, 109, 109, 110, 116, 113, 109],
 [266, 259, 255, 251, 215, 182, 144, 133, 118, 121, 117, 120, 122, 118],
 [267, 260, 256, 255, 252, 215, 212, 180, 136, 130, 129, 131, 129, 124],
 [267, 260, 257, 255, 255, 251, 246, 237, 219, 155, 137, 140, 133, 130],
 [268, 260, 257, 256, 255, 256, 254, 244, 241, 240, 223, 147, 143, 135],
 [268, 261, 257, 256, 255, 255, 256, 251, 247, 246, 241, 175, 145, 137],
 [268, 261, 258, 256, 255, 255, 256, 257, 254, 253, 248, 243, 153, 151],
 [268, 261, 258, 255, 255, 255, 256, 257, 260, 261, 263, 260, 219, 166],
 [269, 262, 258, 256, 255, 255, 256, 258, 260, 262, 265, 268, 274, 219],
 [269, 262, 259, 257, 257, 257, 257, 258, 260, 262, 266, 270, 276, 284],
 [269, 263, 260, 258, 258, 258, 259, 260, 262, 264, 267, 271, 276, 283],
 [269, 264, 260, 259, 259, 259, 260, 261, 263, 265, 268, 272, 276, 284],
];
export function cliff(x,z,h){
 const e=x+4957,s=z-3042;
 const u=.645*e+.764*s,w=.645*s-.764*e;
 const span=Math.min(u+85,41-u,39-Math.abs(w));
 if(span<=0)return h;
 let i=1,j=1;
 while(plunge[i]<u)i++;
 while(lateral[j]<w)j++;
 const r=(u-plunge[i-1])/(plunge[i]-plunge[i-1]);
 const t=(w-lateral[j-1])/(lateral[j]-lateral[j-1]);
 const a=rock[i-1],b=rock[i];
 const lip=(a[j-1]*(1-t)+a[j]*t)*(1-r)+(b[j-1]*(1-t)+b[j]*t)*r;
 const fit=Math.min(1,span/15);
 return h+(lip-h)*fit*fit*(3-2*fit);
}

// Bridalveil Creek, main branch of the USGS NHD large-scale flowline.
// Fit the short plunge pool and the first turn to the one metre returns.
// Widths are art direction. Satellite classification also marked the deep
// shadow beside the cliff as water. Replace that false bank here.
const reach=[
 [-4990,3004,8.4],[-4998,3002,6.3],[-5007,2999,4.5],[-5018,2994,3.3],
 [-5024,2987,3.1],[-5031,2974,3.3],[-5043,2961,3.7],[-5054,2954,3.4],
 [-5063,2943,2.7],[-5071,2932,3.2],[-5076,2936,2.8],[-5087,2942,2.9],
 [-5124,2953,3.3],[-5168,2954,4.2],[-5205,2956,4.1],[-5232,2953,4.4],
 [-5245,2947,4.6],[-5300,2907,4.1],[-5324,2895,4.2],[-5349,2888,4.6],
 [-5373,2883,4.9],[-5423,2881,5.2],[-5441,2878,5.1],[-5460,2870,5.3],
 [-5489,2862,4.6],[-5547,2856,4.6],[-5595,2841,5],[-5605,2838,5.1],[-5611,2831,5.4]
];
const sections=reach.slice(1).map(([x,z,w],i)=>{
 const [ax,az,aw]=reach[i];
 return {x,z,ax,az,aw,w,dx:x-ax,dz:z-az,inverse:1/((x-ax)**2+(z-az)**2)};
});
export function course(x,z){
 let best=32;
 let i=0,j=sections.length-1;
 while(i+1<j){
  const k=i+j>>1;
  if(x<sections[k].x)i=k;else j=k;
 }
 for(let n=Math.max(0,i-2);n<=Math.min(sections.length-1,j+2);n++){
  const a=sections[n],u=x-a.ax,v=z-a.az;
  const r=Math.max(0,Math.min(1,(u*a.dx+v*a.dz)*a.inverse));
  const d=Math.sqrt((u-r*a.dx)**2+(v-r*a.dz)**2)-a.aw-r*(a.w-a.aw);
  best=Math.min(best,d);
 }
 return best;
}
export const withinCreek=(x,z)=>x> -5652&&x< -4930&&z>2780&&z<3054;
