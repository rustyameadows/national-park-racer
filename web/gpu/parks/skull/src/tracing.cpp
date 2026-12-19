#include <embree4/rtcore.h>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cassert>
#include <vector>
#include <chrono>
#include <algorithm>
#include <omp.h>
struct V{
 float x,y,z;
 V operator+(V b)const{return {x+b.x,y+b.y,z+b.z};}
 V operator-(V b)const{return {x-b.x,y-b.y,z-b.z};}
 V operator*(float k)const{return {k*x,k*y,k*z};}
 V operator*(V b)const{return {b.x*x,b.y*y,b.z*z};}
 float dot(V b)const{return x*b.x+y*b.y+z*b.z;}
 V cross(V b)const{return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x};}
 V unit()const{return *this*(1.f/sqrtf(std::max(dot(*this),1.e-20f)));}
};
const V up={0,1,0},black={0,0,0};
float sat(float a){return std::clamp(a,0.f,1.f);}
float rnd(uint32_t& x){x^=x<<13;x^=x>>17;x^=x<<5;return float(x>>8)*(1.f/16777216.f);}
V hemi(V n,float xi,float yy){
 float ang=yy*6.283185f;
 V u=n.cross(fabs(n.y)<.79f?up:V{1,0,0}).unit(),v=n.cross(u);
 return u*(sqrtf(xi)*cosf(ang))+v*(sqrtf(xi)*sinf(ang))+n*sqrtf(1.f-xi);
}
RTCScene scene;
RTCDevice dev;
struct Hit{V p,n;float distance;int key,id;float u,v;};
struct Coat{V tint;V* normals;};
std::vector<Coat> pigment;
extern "C" void start(){
 if(!dev)dev=rtcNewDevice("threads=5");
 if(scene)rtcReleaseScene(scene);
 pigment.clear();
 scene=rtcNewScene(dev);
 rtcSetSceneFlags(scene,RTC_SCENE_FLAG_ROBUST);
}
extern "C" int mesh(int nv,int nf,V *p,int *f,V *n,float r,float g,float b,unsigned mask){
 auto object=rtcNewGeometry(dev,RTC_GEOMETRY_TYPE_TRIANGLE);
 rtcSetSharedGeometryBuffer(object,RTC_BUFFER_TYPE_VERTEX,0,RTC_FORMAT_FLOAT3,p,0,12,nv);
 rtcSetSharedGeometryBuffer(object,RTC_BUFFER_TYPE_INDEX,0,RTC_FORMAT_UINT3,f,0,12,nf);
 rtcSetGeometryMask(object,mask);
 rtcCommitGeometry(object);
 auto i=rtcAttachGeometry(scene,object);rtcReleaseGeometry(object);
 pigment.push_back({{r,g,b},n});return i;
}
extern "C" void bake(){rtcCommitScene(scene);assert(rtcGetDeviceError(dev)==RTC_ERROR_NONE);}
inline RTCRay ray(V p,V d,float far,unsigned mask){
 return {p.x,p.y,p.z,.0018f,d.x,d.y,d.z,0.f,far,mask,0,0};
}
inline bool hit(V p,V dir,float far,Hit &h,unsigned mask=~0u,bool smooth=false){
 RTCRayHit r={};r.ray=ray(p,dir,far,mask);
 r.hit.geomID=RTC_INVALID_GEOMETRY_ID;
 rtcIntersect1(scene,&r);
 if(r.hit.geomID==RTC_INVALID_GEOMETRY_ID)return false;
 auto idx=r.hit.geomID;
 V n=V{r.hit.Ng_x,r.hit.Ng_y,r.hit.Ng_z}.unit();
 if(smooth&&pigment[idx].normals){
  auto tri=(int*)rtcGetGeometryBufferData(rtcGetGeometry(scene,idx),RTC_BUFFER_TYPE_INDEX,0)+3*r.hit.primID;
  V *a=pigment[idx].normals;
  n=(a[tri[0]]*(1.f-r.hit.u-r.hit.v)+a[tri[1]]*r.hit.u+a[tri[2]]*r.hit.v).unit();
 }
 h={p+dir*r.ray.tfar,n.dot(dir)>0?n*(-1.f):n,r.ray.tfar,(int)idx,(int)r.hit.primID,r.hit.u,r.hit.v};return true;
}
inline bool open(V p,V d,float dist,unsigned mask=~0u){
 auto r=ray(p,d,dist,mask);rtcOccluded1(scene,&r);return r.tfar>=0;
}
inline V sky(V dir){
 float h=sat(.24f+.79f*dir.y);
 return V{.69f,.728f,.842f}*(1.f-h)+V{.192f,.382f,.66f}*h;
}
extern "C" void render(int w,int h,int spp,V *params,unsigned char* out){
 V eye=params[0],front=(params[1]-eye).unit(),right=front.cross(up).unit(),top=right.cross(front);
 float f=.5f*w/tanf(params[3].x*.00872664626f);V sun=params[2].unit();
 #pragma omp parallel for schedule(dynamic,4)
 for(int j=0;j<h;j++){
  for(int i=0;i<w;i++){
   uint32_t seed=822347947*(j*w+i+137292u);rnd(seed);
   V col=black;
   V direction=(front*f+right*(i+.5f-w*.5f)+top*(h*.5f-j-.5f)).unit();Hit r;
   if(hit(eye,direction,2400.f,r,~0u,true)){
    V p=r.p+r.n*.014f;float k=sat(r.n.dot(sun));
    V mat=pigment[r.key].tint;
    float direct=k>0.f&&open(p,sun,1368.f)?k:0.f;
    float mix=0.f;V bounce=black;
    for(int t=0;t<spp;t++){
     V d=hemi(r.n,(float(t)+rnd(seed))/spp,rnd(seed));Hit h;
     if(hit(p,d,55.f,h)){
      V c=pigment[h.key].tint;
      float a=sat(h.n.dot(sun));
      float b=a>0.f&&open(h.p+h.n*.013f,sun,286.f)?a:0.f;
      float l=h.distance/(.536f+h.distance);
      bounce=bounce+c*(V{1.547f,1.119f,.76f}*b+V{.162f,.194f,.249f}*(.32f+.66f*l));
      mix+=.25f+.75f*l;
     }else{
      bounce=bounce+sky(d)*.839f;mix+=1.f;
     }
    }
    col=mat*(V{2.47f,1.806f,1.34f}*direct+bounce*(1.f/spp))*(.6f+.4f*mix/spp);
    float haze=1.f-expf(-std::max(0.f,r.distance-25.f)*.0019f);
    col=col*(1.f-haze)+V{.35f,.398f,.62f}*haze;
   }else col=sky(direction)*1.58f;
   float grain=.024f*(rnd(seed)-.5f);
   for(int t=0;t<3;t++){
    float x=(&col.x)[t];
    out[(j*w+i)*3+t]=uint8_t(255.f*sat(grain+powf(sat((x*(2.21f*x+.285f))/(x*(2.12f*x+.83f)+.244f)),1.f/2.2f)));
   }
  }
 }
}

// Vertices carry a short-range sky aperture. Use the same stratified sequence on
// shared boundary vertices, even where the terrain tessellation rate changes.
extern "C" void aperture(int nv,int rays,const V *p,const V *n,float *ink){
 #pragma omp parallel for schedule(dynamic,128)
 for(int i=0;i<nv;i++){
  V v=p[i],axis=n[i];V org=v+axis*.015f;
  uint32_t seed=18358867u^((int)(v.x*35)*374761393u)^((int)(v.z*33)*263391601u);
  float azimuth=rnd(seed);float t=0.f;
  for(int r=0;r<rays;r++){
   V dir=hemi(axis,(r+.47f)/rays,azimuth+r*.6180339f);
   Hit h;
   if(!hit(org,dir,14.f,h,7))t+=1.f;
   else t+=.722f*h.distance/(1.96f+h.distance);
  }
  ink[i*4+3]=sat(.026f+.974f*t/rays);
 }
}
extern "C" void height_grid(int w,int h,float x0,float z0,float step,float* dest){
 #pragma omp parallel for schedule(dynamic,4)
 for(int j=0;j<h;j++)for(int i=0;i<w;i++){
  Hit hit0;
  float y=-100.f;
  if(hit({x0+i*step,131.f,z0+j*step},{0,-1,0},186.f,hit0,2|4))y=hit0.p.y;
  dest[j*w+i]=y;
 }
}
extern "C" void skylight(int s,int rays,V* params,uint8_t* out){
 V origin=params[0],sun=params[1].unit();float side=params[2].x,height=params[2].y;
 #pragma omp parallel for schedule(dynamic,4)
 for(int j=0;j<s;j++)for(int i=0;i<s;i++){
  V p=origin+V{side*(i+.5f)/s,117.f,side*(j+.5f)/s};
  Hit lo,hi;
  if(!hit(p,{0,-1,0},156.f,lo,1))continue;
  if(!hit(p,{0,-1,0},156.f,hi,7))hi=lo;
  int slot=j*s*2+i;
  uint32_t seed=31337u+1779787u*slot;
  uint8_t *x=out+(slot+2*s*s)*4;
  x[0]=uint8_t(255*sat((lo.p.y-origin.y)/height)+.5);
  x[1]=uint8_t(255*sat((hi.p.y-origin.y+2.21f)/height)+.5);
  for(int level=0;level<=1;level++){
   uint8_t *a=out+4*(slot+level*s);
   V org=(level?hi.p:lo.p)+up*(level?1.956f:.311f);
   float sky=0.f,occl=0.f;
   V bounce=black;float az=rnd(seed);
   for(int k=0;k<rays;k++){
    float phase=k*.6180339f+az;
    float y=(k+.5f)*(2.f/rays)-1.f, r=sqrtf(1.f-y*y);
    V d={cosf(6.283185f*phase)*r,y,sinf(6.283185f*phase)*r};Hit g;
    if(hit(org,d,32.f,g,7)){
     float a=std::max(0.f,g.n.dot(sun));
     float solar=(a>0.f&&open(g.p+g.n*.024f,sun,175.f,7))?a:0.f;
     float soft=g.distance/(.82f+g.distance);
     V lift=pigment[g.key].tint;
     bounce=bounce+lift*(V{2.48f,1.89f,1.31f}*solar+V{.187f,.221f,.28f}*(.27f+.73f*soft));
     occl+=.065f+.935f*soft;
    }else{
     sky+=1.f;occl+=1.f;
    }
   }
   bounce=bounce*(1.f/rays);
   a[0]=uint8_t(sat(sqrtf(bounce.x*1.32f))*255.f+.5f);
   a[1]=uint8_t(sat(sqrtf(bounce.y*1.75f))*255.f+.5f);
   a[2]=uint8_t(sat(sqrtf(bounce.z*2.2f))*255.f+.5f);
   a[3]=uint8_t(sat(sky*2.141f/rays)*255.f+.5f);
   if(!level){
    x[2]=uint8_t(sat(occl*1.42f/rays)*255.f+.5f);
    x[3]=open(org,sun,164.f,7)?255:0;
   }
  }
 }
}
