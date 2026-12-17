shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
#include "res://surface_pool.gdshaderinc"
// The finish, road and karts share the same view. A ray can hit nearby
// tires, bunting or a post. Gaps keep the underlying canopy and skylight.
uniform sampler2D scene_tex:hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D scene_z:hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D pattern:repeat_enable, filter_linear_mipmap;
uniform sampler2D wakes:filter_nearest, repeat_enable;
uniform float wet;
uniform float clock;
varying vec3 site;
void vertex(){site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float disturbed(vec2 cell) {
	vec2 tile=floor(cell/256.);
	vec2 record=textureLod(wakes,(cell+.5)/256.,0.).rg;
	float age=clock-record.r;
	float strength=record.g-(tile.x+tile.y*256.);
	return age<.0 || age>1.53 || strength<=.0 || strength>=1. ? .0 :
		strength*(1.-smoothstep(.025,1.53,age));
}

float tire_wake(vec2 p){
	vec2 xy=p*8.-.5;
	vec2 it=floor(xy);
	vec2 f=fract(xy);
	return mix(mix(disturbed(it),disturbed(it+vec2(1.,0.)),f.x),
		mix(disturbed(it+vec2(0.,1.)),disturbed(it+1.),f.x),f.y);
}

// One expanding ring per irregularly offset drop. The ring shrinks
// away under minification rather than sparkling in the far road.
vec2 drops(vec2 p,float time){
	vec2 k=floor(p);
	vec3 a=fract(k.xyx*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	a=fract((a.xxy+a.yzz)*a.zyx);
	vec2 from_drop=fract(p)-.5+(a.xy-.5)*.28;
	float radius=length(from_drop);
	float age=fract(time*(.86+.44*a.x)+a.z);
	float offset=(radius-.32*age)*37.;
	float slope=offset*exp(-offset*offset*.46)*(1.-smoothstep(.15,.98,age));
	return from_drop*(slope/max(.023,radius));
}


float depth_at(sampler2D depth_tex,vec2 uv,mat4 inv){
 float d=textureLod(depth_tex,uv,0.).r*2.-1.;
 return -(inv[2][2]*d+inv[3][2])/(inv[2][3]*d+inv[3][3]);
}
vec3 trace(sampler2D levels,vec3 pos,vec3 ray,mat4 proj,mat4 inv){
 vec3 u=vec3(0.);
 float prev=.055;
 float dist=.14;
 for(int j=0;j<24;j++){
  vec3 p=pos+ray*dist;
  if(p.z>=-.12)break;
  vec4 clip=proj*vec4(p,1.);
  vec2 uv=clip.xy/clip.w*.5+.5;
  if(min(uv.x,uv.y)<.001||max(uv.x,uv.y)>.999)break;
  float dz=-p.z-depth_at(levels,uv,inv);
  if(dz>.0){
   float lo=prev,hi=dist;
   for(int k=0;k<4;k++){
    float mid=.5*(lo+hi);
    vec3 m=pos+ray*mid;
    vec4 c=proj*vec4(m,1.);
    uv=c.xy/c.w*.5+.5;
    dz=-m.z-depth_at(levels,uv,inv);
    if(dz<0.)lo=mid;else hi=mid;
   }
   // A large depth discontinuity is usually the back edge of an object.
   float trust=(1.-smoothstep(.075,.39,abs(dz)))*smoothstep(.066,.22,hi);
   trust*=smoothstep(.01,.12,min(min(uv.x,uv.y),min(1.-uv.x,1.-uv.y)));
   u=vec3(uv,trust*(1.-smoothstep(8.,18.,hi)));
   break;
  }
  prev=dist;
  dist=dist*1.185+.046;
  if(dist>18.)break;
 }
 return u;
}
void fragment(){
 vec3 bank=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
 float puddle=wet*smoothstep(.21,.83,standing_water(pattern,site,bank));
 puddle*=1.-smoothstep(15.,32.,-VERTEX.z);
 vec3 color=vec3(0.);float amount=0.;
 if(puddle>.028){
  float wake=tire_wake(site.xz);
  vec2 ripple=.034*drops(site.xz*1.81,clock);
  ripple+=wake*(textureLod(pattern,site.xz*.57,0.).rg-.5)*.18;
  vec3 n=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(ripple.x,0.,ripple.y));
  vec3 reflected=reflect(-VIEW,n);
  vec3 hit=trace(scene_z,VERTEX+.029*NORMAL,reflected,PROJECTION_MATRIX,INV_PROJECTION_MATRIX);
  if(hit.z>.001){
   vec2 texel=1./VIEWPORT_SIZE;
   vec2 blur=(.74+2.4*wake)*texel;
   color=textureLod(scene_tex,hit.xy,0.).rgb*.4;
   color+=textureLod(scene_tex,hit.xy+blur,0.).rgb*.15;
   color+=textureLod(scene_tex,hit.xy-blur,0.).rgb*.15;
   color+=textureLod(scene_tex,hit.xy+vec2(-blur.x,blur.y),0.).rgb*.15;
   color+=textureLod(scene_tex,hit.xy+vec2(blur.x,-blur.y),0.).rgb*.15;
   float grazing=pow(1.-clamp(dot(VIEW,n),.0,1.),3.);
   amount=puddle*hit.z*(.17+.47*grazing)*(1.-.74*wake);
  }
 }
 ALBEDO=color;
 ALPHA=amount;
}
