// Offline diffuse lighting for a 2.5D park, with a second sheet for large rock shelves.
// Surface coordinates and ray distances below are in the original race units.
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
std::vector<unsigned> kind;
struct Sample{V p,n;float distance;int code;};
RTCRay ray(V p,V d,float far,unsigned mask){
 return {p.x,p.y,p.z,.012f,d.x,d.y,d.z,0.f,far,mask,0,0};
}
bool hit(V p,V d,float dist,Sample &h,unsigned mask=15){
 RTCRayHit r={};r.ray=ray(p,d,dist,mask);
 r.hit.geomID=RTC_INVALID_GEOMETRY_ID;
 rtcIntersect1(scene,&r);
 if(r.hit.geomID==RTC_INVALID_GEOMETRY_ID)return false;
 V n=V{r.hit.Ng_x,r.hit.Ng_y,r.hit.Ng_z}.unit();
 h={p+d*r.ray.tfar,n.dot(d)>0?n*(-1):n,r.ray.tfar,int(kind[r.hit.geomID])};
 return true;
}
bool open(V p,V d,float dist,unsigned mask=15){
 auto r=ray(p,d,dist,mask);rtcOccluded1(scene,&r);return r.tfar>=0;
}
V sun;
bool desert;
V albedo(int id){
 switch(id){
 case 1:return desert?V{.52,.31,.18}:V{.155,.114,.076};
 case 2:return desert?V{.55,.352,.223}:V{.135,.119,.1};
 case 3:return desert?V{.46,.277,.164}:V{.095,.077,.068};
 case 5:case 6:return {.28,.122,.047};
 default:return desert?V{.144,.185,.047}:V{.087,.163,.051};
 }
}
V sunL,skyL;
V irradiance(const Sample &h,uint32_t &rng,bool again){
 V p=h.p+h.n*.04f;
 float incidence=sat(h.n.dot(sun));
 V e=black;
 if(incidence>.001f && open(p,sun,400.f))e=sunL*incidence;
 V w=hemi(h.n,rnd(rng),rnd(rng));Sample h2;
 if(!hit(p,w,87,h2))e=e+skyL*(.55f+.45f*sat(w.y));
 else if(again)e=e+irradiance(h2,rng,false);
 return e*albedo(h.code);
}
struct Layer{V rgb;float sky,ao,height,direct,norm;};
Layer gather(Sample point,uint32_t &rng,int spp,float size){
 V n=point.n;
 V subtotal=black;
 float sky=0,occlusion=0,s=0;
 float yaw=rnd(rng);
 for(int i=0;i<spp;i++){
  V w=hemi(n,(i+rnd(rng))/spp,float(yaw+(float(i)+.16f*rnd(rng))*.61803398875f));
  Sample q;
  V start=point.p+n*.082f;
  if(hit(start,w,130.f,q)){
    float proximity=std::exp(-q.distance*.49f);
    occlusion+=proximity;
    subtotal=subtotal+irradiance(q,rng,true);
  }else sky++;
  if(i<12){
   V delta={rnd(rng)-.5f,rnd(rng)-.5f,rnd(rng)-.5f};
   V jitter=(delta-n*delta.dot(n))*(size*.82f);
   V dp=(sun+V{rnd(rng)-.5f,rnd(rng)-.5f,rnd(rng)-.5f}*.026f).unit();
   if(n.dot(dp)>0.f && open(start+jitter,dp,420.f))s+=1.f/12;
  }
 }
 return {subtotal*(1.f/spp),sky/spp,1-occlusion/spp,point.p.y,s,n.y};
}
int main(int argc,char**argv){
 int tag,N=argc>1?atoi(argv[1]):1024,spp=argc>2?atoi(argv[2]):48;
 float x0,z0,extent,low,high;
 if(scanf("%d %f %f %f %f %f %f %f %f",&tag,&sun.x,&sun.y,&sun.z,&x0,&z0,&extent,&low,&high)!=9)return 1;
 desert=tag;sunL=desert?V{2.51,1.705,1.115}:V{.392,.423,.394};skyL=desert?V{.417,.505,.696}:V{.517,.659,.779};
 auto tic=omp_get_wtime();
 auto dev=rtcNewDevice("threads=8");if(!dev)return 2;
 scene=rtcNewScene(dev);rtcSetSceneFlags(scene,RTC_SCENE_FLAG_ROBUST);
 auto f=fopen("surface.bin","rb");assert(f);
 int tot=0;
 for(;;){
  unsigned a[4];if(fread(a,4,4,f)!=4)break;
  auto g=rtcNewGeometry(dev,RTC_GEOMETRY_TYPE_TRIANGLE);
  auto v=rtcSetNewGeometryBuffer(g,RTC_BUFFER_TYPE_VERTEX,0,RTC_FORMAT_FLOAT3,12,a[0]);
  auto i=rtcSetNewGeometryBuffer(g,RTC_BUFFER_TYPE_INDEX,0,RTC_FORMAT_UINT3,12,a[1]);
  if(fread(v,12,a[0],f)!=a[0]||fread(i,12,a[1],f)!=a[1])return 3;
  rtcSetGeometryMask(g,a[2]);rtcCommitGeometry(g);
  auto id=rtcAttachGeometry(scene,g);rtcReleaseGeometry(g);kind.resize(id+1);kind[id]=a[3];tot+=a[1];
 }
 fclose(f);rtcCommitScene(scene);
 if(rtcGetDeviceError(dev)!=RTC_ERROR_NONE)return 4;
 fprintf(stderr,"Scene ready, %d triangles, %.2fs\n",tot,omp_get_wtime()-tic);
 std::vector<Layer> result(N*N*2);
 long long shelves=0;
 #pragma omp parallel for schedule(dynamic,1) reduction(+:shelves)
 for(int z=0;z<N;z++){
  if(z%128==0)fprintf(stderr,"row %d, %.2fs\n",z,omp_get_wtime()-tic);
  for(int x=0;x<N;x++){
   int id=z*N+x;uint32_t seed=0x4310a8e9u+id*71293u;
   Sample base,top;
   V p={x0+(x+.5f)*extent/N,high+8.f,z0+(z+.5f)*extent/N};
   if(!hit(p,up*(-1),high-low+24.f,base,1)){
    result[id]=result[id+N*N]={black,1,1,low,1,1};continue;
   }
   result[id]=gather(base,seed,spp,extent/N);
   if(hit(p,up*(-1),base.distance-.045f,top,2)){
     result[id+N*N]=gather(top,seed,spp,extent/N);
     shelves++;
   }else result[id+N*N]=result[id];
  }
 }
 f=fopen("field.f32","wb");assert(f);
 fwrite(result.data(),sizeof(Layer),result.size(),f);fclose(f);
 rtcReleaseScene(scene);rtcReleaseDevice(dev);
 fprintf(stderr,"Done %.2fs %d x %d x %d, %lld extra shelves\n",omp_get_wtime()-tic,N,N,spp,shelves);
}
