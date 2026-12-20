// The start area keeps its original ground outside these connected footprints.
// The same signed distance controls replacement plants, the light pass,
// wheel contacts and the shader. The stream can move between them.
export function valleyGap(x,z){
 return Math.min(
  Math.max(Math.abs(x-768),Math.abs(z+64))-100,
  Math.max(Math.abs(x-833)-262,Math.abs(z+344)-202),
  Math.max(Math.abs(x-749)-32,Math.abs(z+560)-36),
  Math.max(Math.abs(x-918)-65,Math.abs(z+96)-112));
}
export function valleyPage(x,z){
 return x>=384&&x<=1088&&z>=-704&&z<=192&&(x<1088||z<=-128);
}
export function valleyPlot(x,z,cx,cz){
 return Math.max(valleyGap(x,z),Math.max(Math.abs(x-cx),Math.abs(z-cz))-100);
}
