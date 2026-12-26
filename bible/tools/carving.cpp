// Sample the two original functions behind the Skull Rock sculpture.
// Surface nets keep this study small enough to turn in a local web page.
// The game itself bakes its own meshes, surface detail and material.
#include "../../web/gpu/parks/skull/art/skull.cpp"
#include <cassert>
#include <vector>

namespace {
struct Point {float x,y,z;};
Point operator+(Point a,Point b){return {a.x+b.x,a.y+b.y,a.z+b.z};}
Point operator-(Point a,Point b){return {a.x-b.x,a.y-b.y,a.z-b.z};}
Point operator*(Point a,float b){return {a.x*b,a.y*b,a.z*b};}
float dot(Point a,Point b){return a.x*b.x+a.y*b.y+a.z*b.z;}
Point normal(Point a){return a*(1.f/std::sqrt(std::max(.000001f,dot(a,a))));}

// Little-endian positions in mm, signed unit normals and ambient visibility.
struct Vertex {
 int16_t x,y,z;
 int8_t nx,ny,nz;
 uint8_t visibility;
};
static_assert(sizeof(Vertex)==10);
constexpr float step=.09f;
constexpr int nx=138,ny=167,nz=116;
constexpr int stride[]={1,nx,nx*ny};
constexpr Point offset={-5.65f,-1.95f,-5.f};
Point point(int k){
 return offset+Point{float(k%nx),float(k/nx%ny),float(k/(nx*ny))}*step;
}

void emit(bool cut) {
 auto field=[&](Point p){
   auto a=section(p.y);
   return cut?shape(p.x,p.y,p.z,a):skin(p.x,p.y,p.z,a);
 };
 std::vector<float> values(nx*ny*nz);
 for(int i=0;i<int(values.size());i++)values[i]=field(point(i));
 std::vector<int> cells(values.size(),-1);
 std::vector<Vertex> vertices;
 std::vector<uint32_t> indices;
 for(int z=0;z<nz-1;z++)for(int y=0;y<ny-1;y++)for(int x=0;x<nx-1;x++){
   int k=x+nx*(y+ny*z);
   int corners[8]={k,k+1,k+nx,k+nx+1,k+nx*ny,k+nx*ny+1,k+nx*ny+nx,k+nx*ny+nx+1};
   int mask=0;
   for(int j=0;j<8;j++)if(values[corners[j]]<0)mask|=1<<j;
   if(mask==0||mask==255)continue;
   Point p={};int count=0;
   for(int axis=0;axis<3;axis++)for(int j=0;j<8;j++){
     if(j&(1<<axis))continue;
     int i=corners[j],other=i+stride[axis];
     float a=values[i],b=values[other];
     if((a<0)==(b<0))continue;
     p=p+point(i)+(point(other)-point(i))*(a/(a-b));count++;
   }
   assert(count);
   p=p*(1.f/count);
   auto slope=[&](Point d){return field(p+d)-field(p-d);};
   Point n=normal({slope({.042f,0,0}),slope({0,.042f,0}),slope({0,0,.042f})});
   // Sample outward in a hemisphere. In the carved hollows the overhang
   // hides part of the sky even when the normal points toward the light.
   float ao=0,weight=0;
   for(int j=0;j<32;j++){
     float h=1.f-(j+.5f)/16.f,r=std::sqrt(1-h*h),a=j*2.3999632f;
     Point v={r*std::cos(a),h,r*std::sin(a)};
     float w=dot(v,n);
     if(w<=0)continue;
     float visible=1;
     for(float t:{.22f,.5f,.93f,1.6f,2.6f}){
       float f=field(p+v*t);
       visible=std::min(visible,sat(f/(w*t*.72f)+.055f));
     }
     ao+=visible*w;weight+=w;
   }
   auto mm=[](float v){return int16_t(std::lround(v*1000));};
   auto unit=[](float v){return int8_t(std::lround(v*127));};
   cells[k]=int(vertices.size());
   vertices.push_back({mm(p.x),mm(p.y),mm(p.z),unit(n.x),unit(n.y),unit(n.z),uint8_t(255*sat(ao/weight))});
   for(int axis=0;axis<3;axis++){
     if((values[k]<0)==(values[k+stride[axis]]<0))continue;
     int u=stride[(axis+1)%3],v=stride[(axis+2)%3];
     if(values[k]<0)std::swap(u,v);
     for(int at:{k,k-u,k-u-v,k,k-u-v,k-v}){
       assert(at>=0&&cells[at]>=0);
       indices.push_back(uint32_t(cells[at]));
     }
   }
 }
 uint32_t size[]={uint32_t(vertices.size()),uint32_t(indices.size())};
 std::fprintf(stderr,"%s: %u vertices, %u triangles\n",cut?"Carved":"Base",size[0],size[1]/3);
 std::fwrite(size,sizeof(size),1,stdout);
 std::fwrite(vertices.data(),sizeof(Vertex),vertices.size(),stdout);
 if(vertices.size()%2)std::fwrite("\0\0",1,2,stdout);
 std::fwrite(indices.data(),sizeof(uint32_t),indices.size(),stdout);
}
}
int main(){
 std::fwrite("PB01",1,4,stdout);emit(false);emit(true);
 return std::ferror(stdout)?1:0;
}
