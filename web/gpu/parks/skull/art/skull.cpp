// North-west face. Local x follows the ledge to the viewer's right,
// z runs into the rock. Heights above 1316 m, distances in metres.
// The envelope follows field sections. Cavities are sculpted from photos.
// This code has no input from elevation scans.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstdint>
static inline float sq(float x){return x*x;}
static inline float sat(float x){return std::min(1.f,std::max(0.f,x));}
static inline float smooth(float x){x=sat(x);return x*x*(3.f-2.f*x);}
static inline float blend(float x,float y,float t){return x+(y-x)*t;}
inline float low(float a,float b,float r){
 float k=std::max(0.f,r-std::abs(a-b));
 return std::min(a,b)-.25f*k*k/r;
}
inline float high(float a,float b,float r){return -low(-a,-b,r);}
inline float oval(float a,float b,float c,float x,float y,float z){
 return (sqrtf(sq(a/x)+sq(b/y)+sq(c/z))-1.f)*std::min(x,std::min(y,z));
}
inline float flake(float x,float y,float z,float a,float b,float c){
 float u=x/a,v=y/b,w=z/c;
 float v1=sqrtf(sq(sq(u))+sq(sq(v))+sq(sq(w)));
 return (sqrtf(v1)-1.f)*std::min(a,std::min(b,c));
}
// Ledge steps, tilted brow, blunt dome. Left/right and fore/aft extents
// are independent so that the crown leans over the left socket.
struct Ring{float y,left,right,front,back,box;};
static constexpr Ring rings[]={
 {-1.8f,-3.86f,4.89f,-2.85f,3.65f,.29f},
 {1.48f,-4.52f,5.25f,-3.45f,3.73f,.33f},
 {2.65f,-4.41f,5.12f,-3.41f,3.71f,.34f},
 {3.44f,-4.22f,4.94f,-3.43f,3.74f,.24f},
 {4.26f,-4.05f,4.71f,-3.28f,3.66f,.27f},
 {4.86f,-3.76f,4.54f,-3.21f,3.49f,.22f},
 {5.62f,-3.44f,4.43f,-3.06f,3.35f,.24f},
 {6.28f,-3.25f,4.22f,-3.03f,3.15f,.27f},
 {7.05f,-3.12f,3.99f,-3.09f,2.92f,.29f},
 {7.58f,-3.17f,3.78f,-3.15f,2.65f,.32f},
 {8.35f,-3.13f,3.43f,-3.02f,2.47f,.32f},
 {9.17f,-3.01f,3.04f,-2.65f,2.24f,.25f},
 {10.06f,-2.76f,2.64f,-2.21f,2.08f,.30f},
 {10.67f,-2.53f,2.13f,-1.84f,1.88f,.34f},
 {11.24f,-2.30f,1.55f,-1.45f,1.54f,.30f},
 {11.65f,-1.86f,.99f,-.99f,1.32f,.19f},
 {11.89f,-1.41f,.43f,-.59f,1.04f,.135f},
 {12.04f,-1.09f,-.02f,-.32f,.84f,.04f},
 {12.08f,-.87f,-.51f,-.04f,.46f,0.f},
 {12.12f,-.71f,-.67f,.165f,.205f,0.f}
};
static Ring section(float y){
 constexpr int count=int(sizeof(rings)/sizeof(Ring));
 int i=0;
 while(i<count-2&&y>rings[i+1].y)i++;
 const auto p=rings[std::max(0,i-1)],a=rings[i],b=rings[i+1],q=rings[std::min(count-1,i+2)];
 float step=b.y-a.y;
 float t=sat((y-a.y)/step);
 auto F=[&](float Ring::* f){
  float l=(b.*f-p.*f)*step/(b.y-p.y),r=(q.*f-a.*f)*step/(q.y-a.y);
  return blend(a.*f,b.*f,smooth(t))+t*(1-t)*((1.f-t)*l-t*r);
 };
 return {y,F(&Ring::left),F(&Ring::right),F(&Ring::front),F(&Ring::back),F(&Ring::box)};
}
static float skin(float x,float y,float z,Ring a){
 float cx=.5f*(a.left+a.right),cz=.5f*(a.front+a.back);
 float rx=std::max(.01f,a.right-cx),rz=std::max(.01f,a.back-cz);
 float u=(x-cx)/rx,v=(z-cz)/rz;
 float p=sqrtf(u*u+v*v),pf=sqrtf(sqrtf(sq(u*u)+sq(v*v)));
 float e=blend(p,pf,a.box);
 float form=(e-1.f)*std::min(rx,rz);
 // The crown slopes to one shoulder and has a very shallow split on top.
 form+=.058f*std::sin(x*1.136f+z*.43f+y*.61f)
       +.031f*std::sin(z*2.73f-x*.535f)*std::cos(x*1.22f+y*1.31f);
 float d=high(form,y-12.043f,.091f);
 d=high(d,-y-1.448f,.352f);
 return d;
}
static float shape(float x,float y,float z,Ring a){
 float d=skin(x,y,z,a);
 float rearFade=1.f-smooth((z+.48f)*1.97f);float orig=d;
 if(d>1.46f||z>.1f||y>9.f)return d;
 // Shift the scallops down the shoulder. Narrow the middle shelf, cut an overhang beneath.
 y+=.624f*smooth((y-.95f)*.67f);
 float v=z+3.f;
 // Exfoliation lobes underneath. A seam runs diagonally to the chin.
 float lower=oval(x+2.18f,y-2.13f+.292f*(x+2.f),v-.93f,2.141f,1.88f,1.142f);
 d=low(d,lower,.41f);
 float brow=oval(x+1.153f,y-7.54f+.062f*(x+.9f),v-.782f,1.781f,1.109f,.877f);
 d=low(d,brow,.258f);
 float bridge=oval(x-.858f-.173f*(6.32f-y),y-5.305f,v-.229f,1.154f,2.282f,.456f);
 d=low(d,bridge,.366f);
 float cheek=oval(x-2.651f+.213f*(4.2f-y),y-4.003f+.61f*(x-2.47f),v-.226f,1.36f,1.14f,.875f);
 d=low(d,cheek,.442f);
 float ledge=oval(x+2.041f,y-4.227f+.247f*(x+2.13f),v-.856f,1.715f,1.102f,.971f);
 d=low(d,ledge,.44f);
 d=low(d,oval(x-2.97f,y-5.82f,v-1.88f,1.47f,2.78f,1.48f),.72f);
 // Long blind recess on the left. Its shelf flattens then lifts towards
 // the tiny bore and the larger notch breaking the side silhouette.
 float yy=y-6.074f+.049f*(x+1.13f);
 float t=x+1.281f+.057f*yy;
 float left=oval(t,yy,v-.123f,1.827f,1.028f,1.909f);
 left=low(left,flake(t+.47f,yy-.039f,v-.31f,1.436f,.932f,1.607f),.238f);
 left=low(left,oval(t+.794f,yy-.77f+.267f*(t+1.111f),v-.355f,.702f,.724f,1.288f),.377f);
 left=high(left,5.086f-y-.052f*t+.094f*v,.152f);
 float window=oval(x+2.589f,y-6.438f+.382f*(z+1.789f),z+1.262f,1.38f,.632f,.843f);
 left=low(left,window,.29f);
 left=low(left,oval(x+2.468f,y-6.685f,z+1.746f,.897f,.535f,.867f),.233f);
 left=low(left,oval(x+2.264f,y-5.802f,z+.847f,.266f,.417f,.578f),.151f);
 // The rounder recess turns toward the western approach and falls away below.
 float x2=x-2.775f+.148f*(y-6.193f);
 float z2=v-.426f+.282f*(x-2.74f);
 float right=oval(x2,y-6.085f+.038f*x2,z2,1.226f,.99f,1.479f);
 right=low(right,flake(x2+.056f,y-6.042f,z2-.083f,.998f,.752f,1.234f),.269f);
 right=low(right,oval(x-3.942f+.372f*(y-4.396f),y-4.39f,v-.293f,.696f,1.922f,1.115f),.491f);
 right=low(right,oval(x2+.144f,y-5.963f,z2-.969f,.878f,.78f,.836f),.289f);
 // The low, rising notches are offset. The little side pocket almost
 // disappears in a three-quarter view, as in the field photographs.
 float n=x-2.273f+.218f*(y-3.f);
 float nose=oval(n,y-3.16f,v+.121f,.78f,1.104f,.818f);
 nose=low(nose,oval(n-.717f,y-2.396f,v+.164f,.59f,.796f,.98f),.261f);
 nose=low(nose,oval(n-.732f,y-2.862f,v+.437f,.27f,.534f,.781f),.144f);
 nose=low(nose,oval(n+.107f,y-3.748f,v+.508f,.789f,1.014f,.626f),.129f);
 nose=high(nose,1.686f-y+.036f*n,.198f);
 // Narrow ledges chip on planes. Preserve a softened lip in silhouette.
 float rough=.026f*sinf(y*5.74f+x*2.742f+z*.824f)*sinf(x*3.422f-z*4.411f)+.012f*sinf(12.92f*y+2.214f*z+3.18f*x);
 d=high(d,-left+rough,.271f);
 d=high(d,-right+rough,.477f);
 d=high(d,-nose+1.22f*rough,.267f);
 float slash=std::abs(y-3.934f+.953f*(x+.59f)-.147f*v+.096f*sinf(x*3.4f)+.031f*cosf(x*9.7f));
 float seam=std::max(slash-.018f,v+.238f-.042f*sinf(3.7f*x));
 seam=high(seam,std::abs(x+.562f)-1.353f,.15f);
 d=high(d,-seam,.069f);
 float line=std::abs(y-1.604f+.344f*(x+2.621f)+.095f*sinf(x*2.42f));
 d=high(d,-std::max(std::max(line-.021f,v+.345f),x+.714f),.093f);
 return blend(orig,d,rearFade);
}
extern "C" void carve(float* a,int w,int h,int dep,float step,float ox,float oy,float oz){
 #pragma omp parallel for schedule(dynamic,2)
 for(int j=0;j<h;j++){
  float y=oy+j*step;auto sec=section(y);
  for(int i=0;i<w;i++){
   float x=ox+i*step;
   for(int k=0;k<dep;k++){
    float z=oz+k*step;
    a[(i*h+j)*dep+k]=shape(x,y,z,sec);
   }
  }
 }
}
