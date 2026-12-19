#define main previousLightMain
#include "irradiance.cpp"
#undef main
// Floor and cliff vertices integrate the local tangent hemisphere. Thin
// vegetation uses upward visibility and a small clearance to avoid its cards.
struct Post{V position,normal;float weight;};
int main(int argc,char **argv){
 auto t=omp_get_wtime();int spp=argc>1?atoi(argv[1]):48;
 auto dev=rtcNewDevice("threads=6");if(!dev)return 2;
 scene=rtcNewScene(dev);rtcSetSceneFlags(scene,RTC_SCENE_FLAG_ROBUST);
 auto f=fopen("surface.bin","rb");assert(f);
 for(;;){
  unsigned a[4];if(fread(a,4,4,f)!=4)break;
  auto g=rtcNewGeometry(dev,RTC_GEOMETRY_TYPE_TRIANGLE);
  auto v=rtcSetNewGeometryBuffer(g,RTC_BUFFER_TYPE_VERTEX,0,RTC_FORMAT_FLOAT3,12,a[0]);
  auto i=rtcSetNewGeometryBuffer(g,RTC_BUFFER_TYPE_INDEX,0,RTC_FORMAT_UINT3,12,a[1]);
  if(fread(v,12,a[0],f)!=a[0]||fread(i,12,a[1],f)!=a[1])return 3;
  rtcSetGeometryMask(g,a[2]);rtcCommitGeometry(g);
  auto id=rtcAttachGeometry(scene,g);rtcReleaseGeometry(g);kind.resize(id+1);kind[id]=a[3];
 }
 fclose(f);rtcCommitScene(scene);if(rtcGetDeviceError(dev)!=RTC_ERROR_NONE)return 4;
 f=fopen("expose.bin","rb");auto out=fopen("exposed.dat","wb");assert(f&&out);
 std::vector<Post> batch(262144);std::vector<uint8_t> result(batch.size());
 int total=0;
 for(;;){
  int count=fread(batch.data(),sizeof(Post),batch.size(),f);if(!count)break;
  #pragma omp parallel for schedule(dynamic,512)
  for(int i=0;i<count;i++){
   auto p=batch[i];float f=fabs(p.weight);
   if(f<=.001){result[i]=255;continue;}
   bool canopy=p.weight<0;
   V normal=p.normal;if(normal.dot(normal)<.1)normal=up;
   V x=p.position+normal*(canopy?.131f:.047f);
   V u=normal.cross(fabs(normal.y)<.76f?up:V{0,0,1}).unit(),v=normal.cross(u);
   int n=canopy?spp*2/3:spp;
   float close=0,ambient=0;
   for(int k=0;k<n;k++){
    float a=6.28318531f*(k*.6180339f+.732f);float l=(k+.5f)/n;
    V direction=normal*sqrtf(1-l)+(u*cosf(a)+v*sinf(a))*sqrtf(l);
    Sample h;
    if(hit(x,direction,96,h,15)){
     float influence=std::max(.0f,h.distance-(canopy?.1f:.022f));
     if(canopy&&h.code>=4&&influence<.083f)influence+=.98f;
     close+=1.f/(1.f+influence*.857f);
     ambient+=1.f/(1.f+influence*.048f);
    }
   }
   unsigned a=unsigned(std::lround(15*sat(1-f*close/n)));
   unsigned b=unsigned(std::lround(15*sat(1-f*ambient/n)));
   result[i]=a+(b<<4);
  }
  fwrite(result.data(),1,count,out);
  if(total%1048576==0)fprintf(stderr,"%d • %.1fs\n",total+count,omp_get_wtime()-t);
  total+=count;
 }
 fclose(f);fclose(out);rtcReleaseScene(scene);rtcReleaseDevice(dev);
 fprintf(stderr,"Finished %d in %.2fs\n",total,omp_get_wtime()-t);return 0;
}
