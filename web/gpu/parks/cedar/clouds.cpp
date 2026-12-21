// Volumetric studies for the regional drives. The driver sees the whole sky as one
// continuous field. Only optical weights travel in the bundle. Sky colour,
// colour temperature, rain and glare are still computed by the renderer.
// Use a right-handed local camera for each bank of clouds, looking toward
// its centre. World y is up, azimuth 0 is north, pi/2 is east.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>
using std::max;
using std::min;
constexpr float Pi=3.141592654f, Tau=6.283185307f;
inline float rad(float x){return x*(Pi/180);}
inline float sat(float x){return min(1.f,max(x,0.f));}
inline float ease(float x){return x*x*(3-2*x);}
inline float mix(float a,float b,float x){return a+x*(b-a);}
inline float sq(float x){return x*x;}
struct V{
 float x,y,z;
 V operator+(V b)const{return {x+b.x,y+b.y,z+b.z};}
 V operator-(V b)const{return {x-b.x,y-b.y,z-b.z};}
 V operator*(float f)const{return {x*f,y*f,z*f};}
};
inline float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
inline V normal(V a){return a*(1/std::sqrt(dot(a,a)));}
inline uint32_t scramble(uint32_t n){
 n^=n>>16;n*=0x8355c583u;n^=n>>13;n*=0x846ca68bu;n^=n>>16;return n;
}
struct Random{
 uint32_t n;
 float get(){n+=0xaddca443u;return (scramble(n)>>8)*5.96046447754e-8f;}
 float between(float a,float b){return mix(a,b,get());}
};
constexpr int N=64,B=N-1;
float table[N*N*N];
inline float noise(V v){
 auto ix=int(v.x),iy=int(v.y),iz=int(v.z);
 float a=ease(v.x-ix),b=ease(v.y-iy),c=ease(v.z-iz);
 int x0=ix&B,x1=(ix+1)&B,y0=N*(iy&B),y1=N*((iy+1)&B),z0=N*N*(iz&B),z1=N*N*((iz+1)&B);
 auto row=[=](int k){return mix(table[k+x0],table[k+x1],a);};
 return mix(mix(row(z0+y0),row(z0+y1),b),mix(row(z1+y0),row(z1+y1),b),c);
}
inline float turbulent(V p){
 V a=p*3.73f+V{11,7,13};
 V b=V{a.z-a.y*.13f,a.x+a.z*.07f,a.y+a.x*.13f}*2.179f;
 return noise(a)+.579f*noise(b)+.324f*noise(a*4.137f)+.178f*noise(b*4.271f)+.087f*noise(a*17.19f)+.044f*noise(b*17.63f);
}
struct Cloud{
 // Compass bearing, elevation of cloud base, apparent half span (degrees),
 // lift of the tallest updraft, offset of its centre, falloff and seed.
 float bearing,altitude,width,rise,offset,thick;uint32_t seed;
};
struct Pixel{float opacity,lit,glow;};
constexpr Cloud banks[]={
 { 15,  4.6,17,.38,-.35,.71,42},{ 53,3.1,11,.44,.36,.68,143},{ 82,4.3,21,.66,-.27,.73,376},
 {124, 4.2,14,.59, .49,.8, 81},{147,4.7,15,.64,.23,.72,141},{173,3.1,19,.35,-.26,.76,77},
 {210, 5.8,17,.65,-.22,.79, 96},{261,4.2,22,.65,-.37,.67,321},{311,5.,22,.41,-.21,.61,22},
 {340, 4.2,13,.5, .08,.73, 241},
 { 26, 10.6,15, .77,-.2,1., 713},{43, 14.2,5,.41,-.4,.94,84},
 { 62, 11., 9, .51, .36,1., 302},{102,13.3,24, .97, .15,1., 513},{133,16.1,6,.395,.25,1.,75},
 {155, 11.5,19, .73, .35,.95, 912},{199,14.5,16, .67,.23,.99,721},{227,13,9,.49,-.19,.9,419},
 {244, 12.,14,.616,-.43,1., 519},{280,16,9,.409,-.11,.99,114},{322,11,18, .864,-.26,1.,317},
 {351,19.5,5,.55,.16,1.,31},
 { 44, 31.,11,.38,.07,1.,3176},{79,27.,7,.375,.42,.98,3247},{139,30,17,.65,-.41,1.,732},
 {181,27.6,11,.51,.13,.98,442},{290,35.,16,.68,.35,1.,98},{333,41,8,.41,.29,.89,818}
};
// Distance to a soft union of rising bubbles. Sample into a lattice at
// low resolution, then perturb the interface at the ray-march resolution.
struct Bubble{V centre,inv;float r;};
constexpr int U=126,H=72,D=82;
struct Shape{
 float field[U*H*D];
 V origin;
 static constexpr float grid=46.f;
 Shape(Cloud c){
  Random r{c.seed};
  origin={float(7+(c.seed*13)%31),float(6+(c.seed*3)%18),float(6+(c.seed*27)%42)};
  std::fill_n(field,U*H*D,-1.f);
  auto add=[&](V ctr,float w,float h,float d){
   V inv={1/w,1/h,1/d};
   float k=min(w,min(h,d));
   V p=ctr*grid+V{U*.5f,10,D*.5f};
   float border=1.f+min(1.f,.237f/k);
   int x0=max(0,int(p.x-border*grid*w)),x1=min(U,int(p.x+border*grid*w+2));
   int y0=max(0,int(p.y-border*grid*h)),y1=min(H,int(p.y+border*grid*h+2));
   int z0=max(0,int(p.z-border*grid*d)),z1=min(D,int(p.z+border*grid*d+2));
   for(int z=z0;z<z1;z++)for(int y=y0;y<y1;y++){
    float yz=sq((y-p.y)*inv.y/grid)+sq((z-p.z)*inv.z/grid);
    for(int x=x0;x<x1;x++){
     auto& old=field[(z*H+y)*U+x];
     float dis=k*(1.f-std::sqrt(yz+sq((x-p.x)*inv.x/grid)));
     float t=max(.0f,.027f-std::abs(old-dis));
     old=max(old,dis)+9.259f*t*t;
    }
   }
  };
  for(int j=0;j<18;j++){
   const float x=(j+.45f)/9-1,z=r.between(-.26f,.26f);
   const float form=std::exp(-sq((x-c.offset)/.395f));
   float span=(.27f+.74f*form)*r.between(.59f,1.16f);
   float top=c.rise*span;
   float ry=.527f*top,rx=r.between(.091f,.152f)+.095f*span;
   V ctr={x,.474f*top,z};
   add(ctr,rx,ry,rx*1.46f);
   for(int k=0;k<7;k++){
    float a=Tau*r.get();
    float b=r.between(.06f,1.41f);
    V offset={rx*std::cos(a)*std::cos(b),ry*std::sin(b),rx*std::sin(a)*std::cos(b)};
    float s=rx*r.between(.18f,.583f);
    add(ctr+offset,s,s*r.between(.621f,1.25f),s*1.33f);
   }
  }
 }
 inline float sample(V p)const{
  V q=p*grid+V{U*.5f,10,D*.5f};
  if(q.x<0||q.x>=U-1||q.y<0||q.y>=H-1||q.z<0||q.z>=D-1)return -1;
  int x=q.x,y=q.y,z=q.z;
  float a=q.x-x,b=q.y-y,c=q.z-z;
  auto f=field+(z*H+y)*U+x;
  auto row=[=](int s){return mix(f[s],f[s+1],a);};
  return mix(mix(row(0),row(U),b),mix(row(U*H),row(U*H+U),b),c);
 }
 inline float density(V p)const{
  float d=sample(p);
  if(d<-.135f)return 0;
  const V q=p+origin;
  float t=turbulent(q);
  d=min(d+.095f*t,p.y+.034f+.021f*t);
  return ease(sat(d*15.1f+.271f));
 }
};
void build(std::vector<Pixel>& out,int W,Cloud c,V light){
 Shape s(c);
 float yaw=rad(c.bearing);

 V right={std::cos(yaw),0,std::sin(yaw)},front={right.z,0,-right.x};
 V sol={dot(light,right),light.y,dot(light,front)};
 const float length=1/std::tan(rad(c.width));
 const float base=length*std::tan(rad(c.altitude));
 const float fac=W/Tau;
 int l=int(fac*(yaw-std::atan(1.39f/(length-.94f)))),r=int(fac*(yaw+std::atan(1.39f/(length-.94f))))+1;
 int rows=W/4;
 #pragma omp parallel for schedule(dynamic, 4)
 for(int y=0;y<rows;y++){
  float angle=(y+.5f)/fac;
  if(angle>std::atan2(base+1.42f,length-.92f))continue;
  for(int x=l;x<=r;x++){
   float theta=(x+.5f)/fac-yaw;
   V dir={std::tan(theta),std::tan(angle)/std::cos(theta),1};
   V start={dir.x*length,dir.y*length-base,0};
   if(start.y+.91f*dir.y<-.162f||start.y-.91f*dir.y>1.28f)continue;
   auto& pixel=out[y*W+(x+W)%W];
   unsigned hash=scramble((x+W)+19997*y+c.seed);
   const float step=.0092f;
   float t=-.846f+step*((hash&65535)*1.5258789e-5f),trans=1.f,lit=0,glow=0;
   while(t<.846f&&trans>.009f){
    V q=start+dir*t;
    const float delta=s.sample(q);
    if(delta<-.152f){t+=.063f;continue;}
    const float vol=s.density(q);
    t+=step;
    if(vol<.003f)continue;
    float scatter=trans*(1.f-std::exp(-vol*(step*32)));
    trans-=scatter;
    float a=.008f,h=.012f,thick=.0f;
    for(int k=0;k<11;k++){
     thick+=s.density(q+sol*a)*h;
     if(thick>.395f)break;
     a+=h;h*=1.32f;
    }
    float direct=.706f*std::exp(-thick*19.f)+.294f*std::exp(-thick*3.6f);
    float altitude=sat(q.y/(.76f*c.rise+.029f)+.08f);
    float above=s.density(q+V{0,.083f,0})*.53f+s.density(q+V{0,.2f,0})*.31f+s.density(q+V{0,.432f,0})*.16f;
    lit+=scatter*direct;
    glow+=scatter*(.206f+.539f*altitude+.255f*(1.f-above));
   }
   pixel={1.f-trans*(1.f-pixel.opacity),lit*c.thick+pixel.lit*trans,glow+pixel.glow*trans};
  }
 }
}
int main(int argc,char **argv){
 if(argc!=3&&argc!=4)return 1;
 int w=std::atoi(argv[1]);if(w%4||w<128||w>12288)return 1;
 for(unsigned i=0;i<N*N*N;i++)table[i]=(scramble(i+1153)>>8)*1.19209289551e-7f-1.f;
 std::vector<Pixel> image(w*w/4);
 if(argc==4){
  // A custom list is already in final angular coordinates. Match the
  // direct light in the volume to each region's world-space sun.
  FILE *file=std::fopen(argv[3],"r");
  if(!file)return 1;
  V light{};Cloud b{};
  if(std::fscanf(file,"%f%f%f",&light.x,&light.y,&light.z)!=3)return 1;
  if(light.y<=0)return 1;
  for(;;){
   int k=std::fscanf(file,"%f%f%f%f%f%f%u",&b.bearing,&b.altitude,&b.width,&b.rise,&b.offset,&b.thick,&b.seed);
   if(k==EOF)break;
   if(k!=7||b.width<.1f||b.width>27.f||b.altitude<0||b.altitude>60||b.rise<=0||b.rise>1.1f)return 1;
   build(image,w,b,normal(light));
  }
  std::fclose(file);
 }else for(auto b:banks){
  if(b.altitude<7){b.width*=.858f;b.rise*=.86f;b.thick*=.71f;}
  else if(b.altitude<22){b.width*=.736f;b.altitude+=2.94f;b.rise*=.883f;}
  else {b.altitude+=6;b.width*=.74f;}
  build(image,w,b,normal(V{.88f,.825f,.72f}));
 }
 FILE *fp=std::fopen(argv[2],"wb");
 if(!fp)return 1;
 for(auto v:image)for(float f:{v.opacity,v.lit,v.glow})std::fputc(std::lround(sat(f)*255.f),fp);
 return std::fclose(fp);
}
