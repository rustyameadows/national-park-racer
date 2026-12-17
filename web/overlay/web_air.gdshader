shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D resolved_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float reach=.75;
uniform float strength=.95;
void vertex(){
 POSITION=vec4(VERTEX.xy,1.,1.);
}
vec3 point_at(vec2 uv,mat4 inv,float depth){
 // WebGL uses the GL -1..1 NDC depth range, even for reverse Z.
 vec4 v=inv*vec4(vec3(uv,depth)*2.-1.,1.);
 return v.xyz/max(v.w,1e-6);
}
void fragment(){
 mat4 inv=INV_PROJECTION_MATRIX;
 vec2 uv=SCREEN_UV;
 vec3 center=point_at(uv,inv,textureLod(resolved_depth,uv,0.).r);
 vec3 dx=dFdx(center),dy=dFdy(center);
 vec3 n=normalize(cross(dx,dy));
 if(n.z<0.)n=-n;
 float shade=0.;
 if(-center.z<65. && center.z<0.) {
  vec2 proj=abs(vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1]));
  float divisor=abs(PROJECTION_MATRIX[3][3])>.5?1.:-center.z;
  vec2 disk=proj*.5*reach/max(divisor,.1);
  disk*=min(1.,48./max(disk.x*VIEWPORT_SIZE.x,1.));
  float angle=6.2831853*fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
  vec2 dir=vec2(cos(angle),sin(angle));
  for(int i=0;i<16;i++){
   float radius=(float(i)+.95)/16.;
   vec2 at=uv+disk*dir*(.067+.93*radius*radius);
   vec3 offset=point_at(at,inv,textureLod(resolved_depth,at,0.).r)-center;
   float dist=length(offset);
   float horizon=(dot(n,offset)-.0016*reach)/max(dist,.00001);
   float near_weight=1.-smoothstep(.11*reach,reach,dist);
   shade+=max(0.,horizon-.095)*near_weight;
   dir=mat2(vec2(-.7373689,.6754903),vec2(-.6754903,-.7373689))*dir;
  }
  shade*=strength*(1.-smoothstep(30.,65.,-center.z))/16.;
 }
 ALBEDO=vec3(.026,.018,.012);
 ALPHA=clamp(shade,0.,.44);
}
