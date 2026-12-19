// Sample the posed character and vehicle with Embree. Only the occlusion is
// retained on the mesh. Direct and reflected light remain view-dependent.
#define main park_solver
#include "irradiance.cpp"
#undef main
int main(int argc,char**argv){
 auto dev=rtcNewDevice("threads=6");if(!dev)return 2;
 auto f=fopen(argv[1],"rb");auto out=fopen(argv[2],"wb");assert(f&&out);
 const int rays=112;
 for(int i=0;i<12;i++){
  unsigned header[2];if(fread(header,4,2,f)!=2)return 1;
  int n=header[0];
  std::vector<V> coords(n),normals(n);
  std::vector<uint8_t> visibility(n);
  scene=rtcNewScene(dev);
  auto g=rtcNewGeometry(dev,RTC_GEOMETRY_TYPE_TRIANGLE);
  auto data=rtcSetNewGeometryBuffer(g,RTC_BUFFER_TYPE_VERTEX,0,RTC_FORMAT_FLOAT3,sizeof(V),n);
  auto indices=rtcSetNewGeometryBuffer(g,RTC_BUFFER_TYPE_INDEX,0,RTC_FORMAT_UINT3,12,header[1]);
  if(fread(data,12,n,f)!=size_t(n))return 3;
  if(fread(normals.data(),12,n,f)!=size_t(n))return 3;
  if(fread(indices,12,header[1],f)!=header[1])return 4;
  rtcCommitGeometry(g);rtcAttachGeometry(scene,g);rtcReleaseGeometry(g);rtcCommitScene(scene);
  #pragma omp parallel for schedule(dynamic,256)
  for(int j=0;j<n;j++){
   V center=((V*)data)[j], normal=normals[j].unit();
   uint32_t seed=513245+j*187397u;
   float yaw=rnd(seed),sum=0;
   for(int k=0;k<rays;k++){
    auto d=hemi(normal,(k+.35f+.27f*rnd(seed))/rays,yaw+k*.61803398875f);
    RTCRayHit r={};r.ray=ray(center+normal*.0021f,d,1.25f,15);
    r.ray.tnear=.0024f;r.hit.geomID=RTC_INVALID_GEOMETRY_ID;
    rtcIntersect1(scene,&r);
    if(r.hit.geomID!=RTC_INVALID_GEOMETRY_ID){
     sum+=.79f*exp(-r.ray.tfar*3.6f)+.21f*exp(-r.ray.tfar*17.f);
    }
   }
   visibility[j]=static_cast<uint8_t>(.5f+255.f*sat(1.f-sum/rays));
  }
  fwrite(visibility.data(),1,n,out);
  rtcReleaseScene(scene);
 }
 rtcReleaseDevice(dev);fclose(out);fclose(f);
 return 0;
}
