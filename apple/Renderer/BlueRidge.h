#pragma once
// Survey metres, X east and Z south, with a separate riverbed under each
// deck. Frame.viewProjection carries the race scale for both eyes.
struct RidgeOut {
    float4 position [[position]];
    float3 p;
    half3 normal, color;
    float2 uv;
    half seed, edge;
    uint material [[flat]];
};
struct RidgeVertex {
    packed_float3 p;
    char4 n;
    uchar4 color;
    packed_float2 uv;
    ushort2 kind;
};
struct RidgeObject { float4 a,b,c,tint; };

static inline uint ridgePixel(const device ushort* field,int2 ij,int4 shape,int step) {
    ij=clamp(ij,int2(0),shape.zw-1);
    int k=ij.x+ij.y*shape.z;
    return step==32 ? uint(field[k]) | 0xff0000u : (uint(field[2*k]) | (uint(field[2*k+1])<<16));
}
static inline float ridgeY(const device ushort* field,int2 ij,int4 shape,int pitch) {
    return float(int(ridgePixel(field,ij,shape,pitch)&65535)-32768)*.0625f;
}
// One distance for all LOD levels, including shadow cameras. See
// RidgeDraws.feature. Distances to a rectangle and to the eye are both
// 1-Lipschitz, so uniformly refining a parent tile covers every child.
static inline float ridgeDistance(float2 pos,float2 eye,bool volcanic) {
    float2 d=abs(pos-eye);
    float distance=max(d.x,d.y);
    if (!volcanic) return distance;
    float2 cone=abs(pos+float2(5360,7080))-float2(687,364);
    float2 pit=abs(pos+float2(5181,4873))-float2(138,117);
    float2 rim=abs(pos+float2(8220,6660))-float2(1400,1200);
    float2 shore=abs(pos-float2(9470,6870))-float2(1177,710);
    float near=min(max(cone.x,cone.y),max(pit.x,pit.y));
    float far=min(max(rim.x,rim.y),max(shore.x,shore.y));
    return min(distance,min(max(distance*.302f,near),max(distance*.512f,far)));
}
// Sparse 128 m detail pages. Match RidgeGround.Relief's row-major
// prefix and triangle diagonal. Zero is an unrefined cell.
static inline float ridgeTriangle(float a,float b,float c,float d,float2 st) {
    return st.x+st.y<=1 ? a+(b-a)*st.x+(c-a)*st.y : d+(c-d)*(1-st.x)+(b-d)*(1-st.y);
}
static inline float ridgeDetail(float2 local,int4 shape,const device short* extra) {
    int2 dims=(shape.zw-1)>>5,cell=int2(local)>>7;
    if (any(local<0.f) || any(cell>=dims)) return 0.f;
    int page=int(extra[cell.y*dims.x+cell.x])-1;
    if (page<0) return 0.f;
    int2 at=int2(local)&127;
    int k=dims.x*dims.y+16641*page+129*at.y+at.x;
    return ridgeTriangle(extra[k],extra[k+1],extra[k+129],extra[k+130],fract(local))/64.f;
}
static inline float ridgeFine(float2 xz,int4 shape,const device ushort* field,const device short* extra) {
    float2 local=xz-float2(shape.xy),grid=local*.25f;
    int2 ij=int2(floor(grid));
    float a=ridgeY(field,ij,shape,4),b=ridgeY(field,ij+int2(1,0),shape,4);
    float c=ridgeY(field,ij+int2(0,1),shape,4),d=ridgeY(field,ij+1,shape,4);
    return ridgeTriangle(a,b,c,d,fract(grid))+ridgeDetail(local,shape,extra);
}
// Big Bend carries 65 × 65 posts at 2 m, over 16 m parent triangles.
// CPU contact in RidgeGround uses the same diagonal, datum and residuals.
static inline int bendPage(float2 local,int4 shape,const device short* extra) {
    int2 dims=(shape.zw-1)>>3,cell=int2(local)>>7;
    if (any(local<0.f) || any(cell>=dims)) return -1;
    int page=int(extra[cell.y*dims.x+cell.x])-1;
    if (page<0) return -1;
    int2 at=(int2(local)&127)>>1;
    return page*4225+65*at.y+at.x;
}
static inline float ridgeSample(float2 xz,int4 shape,const device ushort* field,const device short* extra,int pitch,
                                bool atPost=false) {
    if (pitch!=16) return ridgeFine(xz,shape,field,extra);
    float2 local=xz-float2(shape.xy),st=local*.0625f;
    int2 ij=int2(floor(st));
    float a=ridgeY(field,ij,shape,16),b=ridgeY(field,ij+int2(1,0),shape,16);
    float c=ridgeY(field,ij+int2(0,1),shape,16),d=ridgeY(field,ij+1,shape,16);
    float y=ridgeTriangle(a,b,c,d,fract(st));
    int k=bendPage(local,shape,extra);
    if (k<0) return y;
    int2 dims=(shape.zw-1)>>3;
    k+=dims.x*dims.y;
    // Vertex and normal queries are on whole 2 m posts. Model skirts
    // still interpolate the residual at arbitrary positions.
    if (atPost) return y+float(extra[k])*.015625f;
    return y+ridgeTriangle(extra[k],extra[k+1],extra[k+65],extra[k+66],fract(local*.5f))*.015625f;
}
// The surveyed Colorado ranges from 716 to 851 m above sea level.
// Keep its 16 m relief even from the overlooks. Parent vertices on the
// 32 m perimeter must still meet the outer sheet exactly.
static inline float riverDetail(float ratio,float y,int2 point,int4 bounds) {
    float inner=1.f-smoothstep(-1235.f,-1175.f,y);
    int2 edge=min(point-bounds.xy,bounds.zw-point);
    float keep=inner*smoothstep(0.f,128.f,float(min(edge.x,edge.y)));
    return mix(ratio,min(ratio,92.f),keep);
}
// Match RidgeDraws.landscape. A second shoulder in the distance curve
// resolves the bends below the rim while leaving the far sheet alone.
// Both slopes are <= 1, including through the transition.
static inline float surveyDistance(float d,int pitch,constant Frame& f) {
    if (pitch!=16) return d;
    if (f.race.x!=-23.f) return d*.54f;
    float gorge=saturate(max(f.eye.z-8600.f,-f.eye.z-31400.f)*.0007f);
    return .54f*d-(.169f+.149f*gorge)*min(d,1290.f);
}

static inline float3 ridgePoint(uint id,int4 tile,int4 shape,const device ushort* field,constant Frame& f,
                                thread int2& ij,thread uint& pixel,const device short* extra,int4 bounds) {
    int2 uv=int2(id%33,id/33);
    int2 xz=tile.xy+uv*tile.z;
    ij=(xz-shape.xy)/tile.w;
    pixel=ridgePixel(field,ij,shape,tile.w);
    float h=float(int(pixel&65535)-32768)*.0625f;
    if (tile.z<tile.w) {
        float2 point=float2(xz);
        h=ridgeSample(point,shape,field,extra,tile.w,true);
        float2 offset=float2((uv & 1)*int2(1,-1)*tile.z);
        float ratio=surveyDistance(ridgeDistance(point,f.eye.xz,tile.w==4),tile.w,f)/float(tile.z);
        if (ratio>93.f && any(offset!=0.f)) {
            float parent=.5f*(ridgeSample(point+offset,shape,field,extra,tile.w,true)+ridgeSample(point-offset,shape,field,extra,tile.w,true));
            h=mix(h,parent,smoothstep(93.f,118.f,ratio));
        }
    } else if (tile.z<(tile.w==32 ? 128:32)) {
        // Odd vertices slide onto the two incident parent endpoints. The
        // diagonal agrees with the chassis sampler when both axes are odd.
        int2 offset=(uv & 1)*int2(1,-1)*(tile.z/tile.w);
        float dist=surveyDistance(ridgeDistance(float2(xz),f.eye.xz,tile.w==4 && f.race.x<=-11.f),tile.w,f)/float(tile.z);
        if (f.race.x==-16.f && tile.z==16 && tile.w==16) dist=riverDetail(dist,h,xz,bounds);
        // Keep the shared 32 m posts fixed on every side of the local
        // survey even as the camera crosses the far side of the park.
        if (tile.w==32) {
            int2 seam=max(bounds.xy-xz,xz-bounds.zw);
            dist=min(dist,float(max(seam.x,seam.y))/float(tile.z));
        }
        if (dist>93.f && any(offset!=0)) {
            float parent=.5f*(ridgeY(field,ij+offset,shape,tile.w)+ridgeY(field,ij-offset,shape,tile.w));
            h=mix(h,parent,smoothstep(93.f,118.f,dist));
        }
    }
    // Hawaiʻi spans sea level to more than 4,000 m. The distant
    // sheet uses quarter-metres and the close surface retains 1/16 m.
    if (tile.w==32 && f.race.x<=-9.f && f.race.x>=-12.f) h*=4.f;
    // Washington and the Sierra use eighth-metres to retain high peaks.
    if (tile.w==32 && f.race.x<=-24.f) h*=2.f;
    return float3(float(xz.x),h,float(xz.y));
}
vertex RidgeOut ridgeHeight(uint id [[vertex_id]],uint group [[instance_id]],const device ushort* field [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],constant int4* tiles [[buffer(2)]],constant int4& shape [[buffer(3)]],
                            const device short* extra [[buffer(5)]],constant int4& bounds [[buffer(6)]],
                            constant int& attributes [[buffer(7)]]) {
    int4 t=tiles[group];
    int2 ij; uint pixel;
    float3 p=ridgePoint(id,t,shape,field,f,ij,pixel,extra,bounds);
    int w=t.w, k=max(1,t.z/t.w);
    int2 x=int2(k,0),z=x.yx;
    float dx=ridgeY(field,ij-x,shape,w)-ridgeY(field,ij+x,shape,w);
    float dz=ridgeY(field,ij-z,shape,w)-ridgeY(field,ij+z,shape,w);
    if (w==32 && f.race.x<=-9.f && f.race.x>=-12.f) { dx*=4.f; dz*=4.f; }
    if (w==32 && f.race.x<=-24.f) { dx*=2.f; dz*=2.f; }
    if (t.z<w) {
        float2 sx=float2(t.z,0),sz=sx.yx;
        dx=ridgeSample(p.xz-sx,shape,field,extra,w,true)-ridgeSample(p.xz+sx,shape,field,extra,w,true);
        dz=ridgeSample(p.xz-sz,shape,field,extra,w,true)-ridgeSample(p.xz+sz,shape,field,extra,w,true);
        float ratio=surveyDistance(ridgeDistance(p.xz,f.eye.xz,w==4),w,f)/float(t.z);
        if (ratio>93.f) {
            float weight=smoothstep(93.f,118.f,ratio);
            dx=mix(dx,.5f*(ridgeSample(p.xz-2*sx,shape,field,extra,w,true)-ridgeSample(p.xz+2*sx,shape,field,extra,w,true)),weight);
            dz=mix(dz,.5f*(ridgeSample(p.xz-2*sz,shape,field,extra,w,true)-ridgeSample(p.xz+2*sz,shape,field,extra,w,true)),weight);
        }
    } else if ((w==16 || (w==4 && f.race.x<=-11.f)) && t.z<32) {
        float ratio=surveyDistance(ridgeDistance(p.xz,f.eye.xz,w==4),w,f)/float(t.z);
        if (f.race.x==-16.f && t.z==16 && w==16)
            ratio=riverDetail(ratio,float(int(pixel&65535)-32768)*.0625f,int2(p.xz),bounds);
        if (ratio>93.f) {
            float weight=smoothstep(93.f,118.f,ratio);
            dx=mix(dx,.5f*(ridgeY(field,ij-2*x,shape,w)-ridgeY(field,ij+2*x,shape,w)),weight);
            dz=mix(dz,.5f*(ridgeY(field,ij-2*z,shape,w)-ridgeY(field,ij+2*z,shape,w)),weight);
        }
    }
    if (w==16 && t.z<=16) {
        int data=bendPage(p.xz-float2(shape.xy),shape,extra);
        if (data>=0) pixel=(uint(ushort(extra[attributes+data]))<<16)|(pixel&65535u);
    }
    uint tag=pixel>>24;
    half trees=w==32 && f.race.x<=-13.f ? 0.h:half((pixel>>21)&7)/7.h;
    half shade=w==32 ? 0.h:half((pixel>>16)&31)/31.h;
    return {landscapeClip(f,p),p,half3(normalize(float3(dx,2*t.z,dz))),half3(trees,half(tag==4),half(tag==80)),
        p.xz,shade,half(tag==70 && (w!=16 || t.z<=4)),13};
}
vertex float4 ridgeHeightDepth(uint id [[vertex_id]],uint group [[instance_id]],const device ushort* field [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],constant int4* tiles [[buffer(2)]],constant int4& shape [[buffer(3)]],
                            const device short* extra [[buffer(5)]],constant int4& bounds [[buffer(6)]]) {
    int2 ij; uint pixel;
    return f.sunView*float4(ridgePoint(id,tiles[group],shape,field,f,ij,pixel,extra,bounds),1);
}
static inline float3 ridgeWorld(RidgeObject obj,float3 pos) {
    float4 v=float4(pos,1);
    return float3(dot(obj.a,v),dot(obj.b,v),dot(obj.c,v));
}
// The mill's local X axis runs along the axle. Depth, color and both
// camera views sample the same clock so the buckets meet their shadows.
static float3 turnMill(float3 p,constant Frame &f) {
    float angle=f.clock.x*.42f;
    float s=sin(angle), c=cos(angle);
    return float3(p.x,c*p.y-s*p.z,s*p.y+c*p.z);
}
// A single normal at the middle of a slab cannot follow a stepped face.
// Fit each outer toe to the actual supporting triangle. Use the same
// height samples and diagonal in colour and shadow, including split play.
static float3 ridgePlacement(RidgeObject o,RidgeVertex m,constant Frame& f,
                             const device ushort* ground,int4 shape,const device short* extra) {
    float3 p=ridgeWorld(o,m.kind.x==25 ? turnMill(float3(m.p),f):float3(m.p));
    if (f.race.x<=-17.f && (m.kind.x==12 || m.kind.x==44)) {
        // All pieces of a tuft and their shadows sway with the same gust.
        float wind=.427f*p.x-.256f*p.z-1.31f*f.clock.x;
        float bend=smoothstep(-.04f,.94f,float(m.p.y));
        p.xz+=float2(.028,.009)*bend*(sin(wind)+.417f*sin(wind*1.913f));
    }
    if (m.kind.x==26 && (f.race.x==-9.f || f.race.x==-22.f)) {
        // Travel with the falling filaments. Velocity grows linearly in
        // flight time, height quadratically. Keep the lip pinned.
        float s=m.uv.y;
        float drop=f.race.x==-22.f ? (p.x<-18000.f ? 2.368f:2.8f):(p.x<-620.f ? 5.243f:3.832f);
        float clock=f.clock.x-drop*s;
        float along=.094f*sin(2.38f*clock+.61f*m.uv.x)+.137f*sin(clock*1.56f+.116f*m.uv.x);
        float gust=.29f*sin(.96f*clock+.21f*m.uv.x)-.136f*cos(3.11f*clock+.032f*m.uv.x);
        p.xz+=s*s*float2(along,gust);
    }
    if (m.kind.x==54 && f.race.x==-28.f) {
        // Spray at the foot of Roaring River Falls. Float time and phase
        // are constant across each drop. Start and finish below the pool.
        float t=fract(m.uv.x+f.clock.x/m.uv.y)*m.uv.y;
        float a=m.uv.x*286.16f;
        float speed=1.71f+1.05f*m.uv.y+.45f*sin(4.57f*a);
        p+=float3(cos(a)*speed,4.905f*(m.uv.y-t),sin(a)*speed-1.334f)*t;
    }
    if (m.kind.x==28 && (f.race.x==-9.f || f.race.x==-22.f)) {
        float beat=f.clock.x*3.27f+m.uv.x;
        float lift=m.uv.y*(sin(beat)+.385f*sin(beat*2.128f+.193f*m.uv.x));
        p+=float3(.102,.461,.113)*lift;
    }
    // The Staircase stores 2 m relief above a 16 m base. Both depth
    // and colour must use the same diagonal as the ground below.
    if (m.kind.x==46 && f.race.x<=-21.f && m.uv.y<.001f)
        p.y=min(p.y,ridgeSample(p.xz,shape,ground,extra,16)-2.15f);
    if (m.kind.x==31 && f.race.x<=-11.f) {
        float h=ridgeFine(p.xz,shape,ground,extra);
        float height=length(float3(o.a.y,o.b.y,o.c.y));
        p.y=h+height*(m.p.y-.123f)-.018f;
    }
    return p;
}
vertex RidgeOut ridgeModel(uint id [[vertex_id]],uint index [[instance_id]],const device RidgeVertex* vertices [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],const device RidgeObject* objects [[buffer(2)]],
                            const device ushort* ground [[buffer(3)]],constant int4& shape [[buffer(4)]],
                            const device short* extra [[buffer(5)]]) {
    RidgeVertex m=vertices[id];
    RidgeObject o=objects[index];
    float3 p=ridgePlacement(o,m,f,ground,shape,extra);
    float3x3 axes=transpose(float3x3(o.a.xyz,o.b.xyz,o.c.xyz));
    float3 sizes=float3(dot(axes[0],axes[0]),dot(axes[1],axes[1]),dot(axes[2],axes[2]));
    float3 normal=m.kind.x==25 ? turnMill(float3(m.n.xyz),f):float3(m.n.xyz);
    float3 n=normalize(axes*(normal/max(sizes,.000001f))+1e-9f);
    half3 tint=half3(m.color.rgb)*(half3(o.tint.xyz)/255.h);
    if ((m.kind.x==1 && m.color.r<180) || m.kind.x==29 || m.kind.x==53) tint=half3(m.color.rgb)/255.h;
    // On the coast a green spray can share a plant with other colours.
    // The Utah conifer tiers are neutral. Every needle needs the tree tint.
    if (f.race.x<=-17.f && f.race.x>-21.f && ((m.kind.x==12 && m.color.g>m.color.r) || (m.kind.x==44 && m.color.b<91)))
        tint=half3(m.color.rgb)/255.h;
    half shade=half(o.tint.w), edge=half(m.color.a)/255.h;
    if (f.race.x<=-21.f && m.kind.x==46) {
        // One sample per vertex. Interpolate signed relief, not a factor
        // clamped on the buried ring, so the join follows the slope. Keep
        // the same cavity shading as the local 16 m terrain triangles.
        edge=half(p.y-ridgeSample(p.xz,shape,ground,extra,16));
        float2 cells=(p.xz-float2(shape.xy))*.0625f;
        int2 ij=int2(floor(cells));
        float a=float((ridgePixel(ground,ij,shape,16)>>16)&31u);
        float b=float((ridgePixel(ground,ij+int2(1,0),shape,16)>>16)&31u);
        float c=float((ridgePixel(ground,ij+int2(0,1),shape,16)>>16)&31u);
        float d=float((ridgePixel(ground,ij+1,shape,16)>>16)&31u);
        shade=half(ridgeTriangle(a,b,c,d,fract(cells))/31.f);
    }
    return {landscapeClip(f,p),p,half3(n),tint,float2(m.uv),shade,edge,uint(m.kind.x)};
}
vertex float4 ridgeModelDepth(uint id [[vertex_id]],uint index [[instance_id]],const device RidgeVertex* vertices [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],const device RidgeObject* objects [[buffer(2)]],
                            const device ushort* ground [[buffer(3)]],constant int4& shape [[buffer(4)]],
                            const device short* extra [[buffer(5)]]) {
    return f.sunView*float4(ridgePlacement(objects[index],vertices[id],f,ground,shape,extra),1);
}
static float3 mountainSky(float3 d,constant Frame& f) {
    if (f.race.x<=-27.f) return sierraSky(d,f);
    if (f.race.x<=-24.f) return passageSky(d,f);
    if (f.race.x<=-21.f) return staircaseSky(d,f);
    if (f.race.x<=-17.f) return pacificSky(d,f);
    if (f.race.x<=-14.f) return plateauSky(d,f);
    if (f.race.x==-13.f) return bendSky(d,f);
    if (f.race.x<=-9.f) return islandSky(d,f);
    float h=max(0.f,d.y);
    float facing=saturate(dot(d,f.sun.xyz));
    float glow=pow(facing,7.f);
    float3 horizon=mix(float3(.776,.904,1.06),float3(1.29,1.12,.85),glow);
    float3 sky=mix(horizon,float3(.089,.344,.713),smoothstep(-.095,.56,h));
    float2 plane=d.xz/(.17+h)*2.8+float2(.0018,-.0032)*f.clock.x;
    float body=airNoise(plane)*.55+airNoise(2.16*plane)*.26+airNoise(5.7*plane)*.125+airNoise(11.3*plane)*.065;
    float cl=smoothstep(.536,.678,body)*smoothstep(.015,.173,h);
    sky=mix(sky,mix(float3(.91,.926,1.02),float3(1.72,1.62,1.48),smoothstep(.63,.86,body)),cl*.92);
    if (f.race.x == -5.f) {
        float3 high=mix(float3(.481,.647,.946),float3(1.361,.854,.573),pow(facing,4.f));
        sky=mix(high,mix(sky,float3(.114,.302,.664),.49f*(1.f-cl)),smoothstep(-.027f,.168f,h));
    }
    return sky+float3(.81,.683,.382)*pow(facing,28.f)+float3(12.,9.,5.6)*smoothstep(.99934,.99967,facing);
}

// An autumn temperature inversion settles over the lower Shenandoah
// valleys. Heights follow the local survey datum (800 m). Each eye,
// including the drone, intersects a finite bank along the real view ray.
static float3 hollows(float3 c,float distance,float3 direction,constant Frame& f) {
    float y=f.eye.y, end=y+distance*direction.y;
    if (min(y,end)>-112.f || max(y,end)<-464.f || distance<75.f) return c;
    float dy=abs(direction.y)<.00001f ? copysign(.00001f,direction.y):direction.y;
    float a=(-112.f-y)/dy,b=(-464.f-y)/dy;
    float front=max(0.f,min(a,b)),back=min(distance,max(a,b));
    if (back<=front) return c;
    float2 wind=float2(.63,-.254)*f.clock.x;
    float opacity=0.f,luminosity=0.f;
    float step=(back-front)*.2f;
    for (int k=0;k<5;k++) {
        float3 p=f.eye.xyz+direction*(front+(float(k)+.5f)*step);
        float2 q=(p.xz+wind)*float2(.00111,.00184);
        float puff=airNoise(q)*.56f+airNoise(q*2.89f)*.302f+airNoise(q*8.77f)*.138f;
        float height=-368.f+281.f*puff;
        float body=smoothstep(-464.f,-364.f,p.y)*(1.f-smoothstep(height-68.f,height+49.f,p.y));
        float w=(1.f-opacity)*(1.f-exp2(-step*.0056f*body));
        opacity+=w;
        luminosity+=w*(.56f+.31f*smoothstep(-103.f,30.f,p.y-height)+.254f*puff);
    }
    float facing=pow(saturate(dot(direction,f.sun.xyz)),3.f);
    float3 dew=mix(float3(.575,.701,.965),float3(1.121,.943,.819),facing);
    float amount=smoothstep(75.f,315.f,distance)*.768f;
    return c*(1.f-amount*opacity)+dew*luminosity*amount;
}

static float3 ridgeAir(float3 c,float distance,float3 direction,constant Frame& f,float region) {
    if (region<=-27.f) return sierraAir(c,distance,direction,f);
    if (region<=-24.f) return passageAir(c,distance,direction,f);
    if (region==-23.f) return countryAir(c,distance,direction,f);
    if (region<=-21.f) return staircaseAir(c,distance,direction,f);
    if (region<=-17.f) return pacificAir(c,distance,direction,f);
    if (region<=-14.f) return plateauAir(c,distance,direction,f);
    if (region==-13.f) return bendAir(c,distance,direction,f);
    if (region<=-9.f) return islandAir(c,distance,direction,f,region);
    float light=pow(saturate(dot(direction,f.sun.xyz)),5.f);
    float3 blue=mix(float3(.086,.197,.436),float3(.427,.495,.652),light);
    float3 vapor=mix(float3(.78,.909,1.06),float3(1.27,1.11,.856),light);
    float density=1.f-exp2(-distance*.00062f);
    c=mix(c,blue,density*.85f);
    if (region == -5.f) {
        float3 ridge=mix(float3(.088,.191,.401),float3(.323,.394,.562),light);
        c=mix(c,ridge,smoothstep(949.f,4321.f,distance)*.71f);
        c=hollows(c,distance,direction,f);
    }
    c=mix(c,vapor,1.f-exp2(-distance*.000064f));
    // The outer edge of the far survey must dissolve into the same
    // horizon as the sky, even from a high point above the mist.
    if (region == -5.f && distance>14300.f)
        c=mix(c,mountainSky(direction,f),smoothstep(14300.f,24200.f,distance));
    return c;
}
// Most of the scene is opaque. A runtime discard, even an infrequent
// one, forces hidden layers through the fragment shader on tile GPUs.
// Specialize the terrain, the reflection and the few close leaf batches.
constant bool ridgeTerrain [[function_constant(1)]];
constant bool ridgeTrim [[function_constant(2)]];
constant bool ridgeMirror [[function_constant(3)]];
// Each pass serves one district. Discard the unreachable weather, rock
// and water branches at pipeline creation, including for the second seat.
constant float ridgeStyle [[function_constant(5)]];
// A nonzero value is the verified common material of a road mesh.
// Mixed meshes still read each triangle's own material.
constant uint ridgeRoad [[function_constant(6)]];
fragment half4 ridgeColor(RidgeOut a [[stage_in]],constant Frame& f [[buffer(1)]],
        constant float4* cars [[buffer(7)]],depth2d<float> sunDepth [[texture(0)]],depth2d<float> closeDepth [[texture(1)]],
        texture2d<float> stone [[texture(2)]],texture2d<float> tracks [[texture(10)]],texture2d<float> wood [[texture(11)]],
        texture2d<float> fabric [[texture(12)]],texture2d<float> lake [[texture(13)]],texture2d<float> habitat [[texture(14)]],
        texture2d<float> lava [[texture(15)]],texture2d<float> strata [[texture(16)]],
        texture2d<float> summit [[texture(17)]],texture2d<float> flanks [[texture(18)]],
        texture2d<float> canopy [[texture(19)]]) {
    bool texas=ridgeStyle==-13.f;
    bool country=ridgeStyle==-23.f;
    bool sierra=ridgeStyle<=-27.f;
    bool passage=ridgeStyle<=-24.f && !sierra;
    bool staircase=ridgeStyle<=-21.f && !passage && !sierra;
    bool california=ridgeStyle<=-17.f && !staircase;
    bool arizona=ridgeStyle<=-14.f && ridgeStyle>=-16.f;
    bool island=ridgeStyle<=-9.f && ridgeStyle>=-12.f;
    float3 p=a.p, toEye=f.eye.xyz-p;
    // A north-up plan has parallel view rays. At the edge of an 18 km
    // sheet a ray aimed at the centre would create a false horizon.
    if ((california || staircase) && all(float3(f.viewProjection[0].w,f.viewProjection[1].w,f.viewProjection[2].w)==0.f)) {
        toEye.xz=float2(0.f);
    }
    float d=max(.01f,length(toEye));
    float3 n=normalize(float3(a.normal)+1e-7f),v=toEye/d,s=f.sun.xyz;
    uint k=ridgeTerrain ? 13u:(ridgeRoad!=0u ? ridgeRoad:a.material);
    // 33 and 34 belong to the riverbed and pit. Only paving carries
    // the encoded half-width and lateral road coordinate (routes.py).
    uint paint=(island || texas || arizona || california || staircase) && k>=40u && k<=((california || staircase) ? 41u:43u) ? k:0u;
    float halfWidth=3.f+round(float(a.edge)*255.f)*.01f;
    if (paint) k=2;
    // The surface has a definite upward normal. A silhouette crossing
    // the camera ray must not invert lighting on the whole triangle.
    // The graded surface and both sides of its shoulder have a top.
    // At grazing angles a view-facing normal puts a dark stripe exactly
    // where the shoulder slopes into the landscape.
    if (((country || passage || sierra) && (k==2 || k==3 || k==6)) || (ridgeStyle==-9.f && k==32)) n=n.y<0 ? -n:n;
    else if (!(country && (k==18 || k==46)) && (k!=13 || (!island && !texas && !arizona && !california && !staircase)) && dot(n,v)<0) n=-n;
    bool mirror=ridgeMirror;
    float mirrorFloor=(texas || passage || sierra) ? f.bodyOffset.x+.012f:(ridgeStyle== -10.f ? .13f:-.49f);
    if (ridgeMirror && (k==7 || k==27 || k==28 || p.y<mirrorFloor || (texas && ridgeTerrain && a.color.b>.18h))) discard_fragment();
    // A bush is soft cover, so wheel probes can pass through it. Give the
    // attached chase view a short near plane for leaves between eye and kart.
    // Preserve the full silhouettes in shadow maps, reflections and photos.
    if (ridgeTrim && !ridgeTerrain && f.kart.w>0.f && d<5.f && (k==0 || k==12 || k==19 || ((california || staircase) && k==44))) {
        float3 arm=f.kart.xyz+float3(0,.48,0)-f.eye.xyz;
        float reach=length(arm);
        if (reach>.8f && reach<6.f) {
            float ratio=dot(-toEye,arm)/(reach*reach);
            float off=length(toEye+arm*ratio);
            if (ratio<1.17f && off<.94f+.29f*(1.f-ratio)) discard_fragment();
        }
    }
    float3 tint=float3(a.color), base=tint*tint;
    float2 uv=a.uv;
    float2 q=p.xz+p.y*float2(.316,-.515);
    float3 grain=stone.sample(repeatLinear,q*.407f).rgb;
    float3 cloud=stone.sample(repeatLinear,q*.052f).rgb;
    float variation=(grain.g-.49f)*.73f+(cloud.b-.5f)*.52f;
    float3 emit=0;
    float ao=1.f, plateauSun=1.f;
    bool road=(k>=2 && k<=4) || k==16;
    if (ridgeTerrain) {
        if (ridgeTrim && a.edge>.064h) discard_fragment();
        if (sierra) {
            base=sierraGround(p,n,d,tint,grain,cloud,ridgeStyle,stone,habitat,canopy,flanks,s,plateauSun);
        } else if (passage) {
            base=passageGround(p,n,d,tint,grain,cloud,ridgeStyle,stone,habitat,canopy,flanks,s,plateauSun);
        } else if (country) {
            base=countryGround(p,n,d,tint,grain,cloud,stone,habitat,canopy,flanks,summit,s,plateauSun);
        } else if (staircase) {
            base=staircaseGround(p,n,d,tint,grain,cloud,ridgeStyle==-21.f,stone,habitat,canopy,flanks,s,plateauSun,false,0.f);
        } else if (california) {
            base=pacificGround(p,n,d,tint,grain,cloud,ridgeStyle,stone,habitat,canopy,flanks,s,plateauSun);
        } else if (arizona) {
            base=plateauGround(p,n,d,tint,grain,cloud,ridgeStyle,stone,habitat,canopy,flanks,summit,s,plateauSun);
        } else if (texas) {
            base=bendRock(p,n,d,tint,grain,cloud,stone,habitat,canopy);
            if (!mirror && tint.z>.12f) bendWater(base,emit,n,p,s,v,tint.z,f,stone,lake);
        } else if (island) {
            base=islandSurface(p,n,d,tint,grain,cloud,variation,ridgeStyle,habitat,fabric,stone,lava,strata,summit,flanks);
        } else {
        float woodlot=tint.x;
        float patch=airNoise(q*.0072)*.62+airNoise(q*.025)*.38;
        float body=airNoise(q*.142)*.53+.47*grain.r;
        float3 grass=mix(float3(.179,.248,.061),float3(.51,.41,.119),saturate((patch-.27)*1.58+variation));
        float3 forest=mix(float3(.036,.096,.041),float3(.242,.139,.027),smoothstep(.19,.82,patch));
        float3 hardwood=mix(float3(.139,.063,.034),float3(.5,.174,.04),smoothstep(.38,.62,body));
        float3 canopy=mix(forest,hardwood,smoothstep(.55,.719,patch));
        float2 crownUV=p.xz*.0056+p.y*float2(.00026,.00064);
        float3 relief=fabric.sample(repeatLinear,crownUV).rgb;
        float3 brush=fabric.sample(repeatLinear,crownUV*2.67).rgb;
        float3 red=mix(float3(.183,.035,.009),float3(.547,.278,.025),saturate(brush.r+.07));
        float3 distant=mix(float3(.033,.086,.04),red,smoothstep(.313,.706,patch+.341*(relief.r-.42)));
        distant*=.44+.82*relief.g+.54*brush.g;
        canopy=mix(canopy,distant,smoothstep(97.,291.,d));
        base=mix(grass,canopy,woodlot);
        base=mix(base,float3(.182,.103,.062),saturate((.86f-n.y)*2.f+.6*tint.y));
        base=mix(base,float3(.091,.065,.052),tint.z);
        float4 understory=fabric.sample(repeatLinear,q*.112f);
        float tuft=understory.b;
        base*=max(.27f,.65f+variation+.46f*body+.44*(tuft-.2f));
        // Break the heavy green beneath trees with windrows of fallen
        // leaves. Use the filtered leaf silhouettes, including in deep shade.
        float leaf=smoothstep(.17f,.69f,understory.a)*smoothstep(.16f,.73f,woodlot);
        float3 fallen=mix(float3(.275,.071,.012),float3(.73,.443,.042),saturate(tuft+.41*body));
        base=mix(base,fallen,leaf*(.104f+.54f*smoothstep(.363f,.685f,cloud.g)));
        if (n.y<.71f && d<155.f) {
            // Exposed road cuts have a steep face. Project the stone on
            // its wall, keeping the moss on upward ledges.
            float2 side=abs(n.x)>abs(n.z) ? p.zy:p.xy;
            side.y+=.173f*side.x;
            float3 band=stone.sample(repeatLinear,side*float2(.174f,.613f)).rgb;
            float3 chip=stone.sample(repeatLinear,side*.851f+.06f*band.rr).rgb;
            float joint=smoothstep(.29f,.61f,band.g+.51f*(chip.r-.48f));
            float3 face=mix(float3(.081,.067,.062),float3(.277,.217,.164),joint);
            float moss=smoothstep(.417f,.684f,chip.g+.16f*n.y+.28f*(band.b-.52f));
            face=mix(face,float3(.118,.108,.043)*(.62f+chip.b),moss*.64f);
            base=mix(base,face*(.46f+chip.r),(1.f-smoothstep(.27f,.71f,n.y))*(1.f-smoothstep(73.f,155.f,d)));
        }
        }
        float baked=float(a.seed);
        if (texas) baked*=.66f;
        if (arizona || staircase) baked*=.90f;
        if (california) baked*=ridgeStyle==-17.f ? .67f:.84f;
        base*=1.-baked*(.53+.2*smoothstep(42.,108.,d));
        ao=1.-.38*baked;
    } else if (k==2 || k==3 || k==6 || k==16) {
        // Dirt shoulders in travel.py carry the same warm pigment as
        // their road. Carry the ruts and shale right through the join.
        float shoulderDistance=2.f*float(a.edge);
        bool looseEdge=country && k==6 && shoulderDistance<1.5f;
        bool unpaved=k==3 || looseEdge;
        float a=abs(uv.x);
        float streak=stone.sample(repeatLinear,uv*float2(.184,.032)).g;
        float speck=stone.sample(repeatLinear,q*1.48).r;
        float groove=smoothstep(.06f,.38f,abs(a-(k==3?.66:1.51)));
        base*=max(.28f,(k==2?.86:1.03)+variation*(k==2?.545:.72)+.45*(speck-.44)+.13*(streak-.5));
        if (k==2 || k==3) base*=.91+.09*groove;
        if (k==16) base*=1.15;
        float margin=smoothstep(unpaved? .83:2.26,unpaved? 2.21:3.72,a);
        float4 fall=fabric.sample(repeatLinear,q*.113);
        float puffs=smoothstep(.26,.66,cloud.g)*margin;
        float litter=saturate((fall.a-.285)*2.35)*saturate(.065+1.31*puffs);
        float3 leaf=mix(float3(.472,.086,.014),float3(.792,.413,.049),fall.b);
        base*=1.-.136*puffs;
        if (staircase) {
            float gravel=smoothstep(.423f,.756f,speck+.47f*(grain.g-.472f));
            float3 sand=mix(float3(.419,.184,.072),float3(.752,.448,.228),fall.b);
            if (country && unpaved) {
                float gravelRoad=smoothstep(6780.f,8910.f,p.z);
                float valley=smoothstep(1109.f,2183.f,p.x)*(1.f-gravelRoad);
                sand=mix(float3(.56,.413,.301),float3(.594,.206,.086),valley);
                base=mix(base,sand,.36f+.12f*gravelRoad);
            }
            if (unpaved) {
                float2 fan=stone.sample(repeatLinear,p.xz*.131f).gb;
                float wander=.213f*(fan.x-.48f);
                float ruts=abs(abs(uv.x+wander)-1.08f);
                float track=1.f-smoothstep(.187f,.534f,ruts+.298f*(cloud.r-.5f));
                float chin=smoothstep(1.4f,3.37f,abs(uv.x)+.371f*variation);
                float ridge=smoothstep(.546f,.731f,speck+.224f*variation);
                float3 shale=mix(float3(.234,.132,.075),float3(.706,.481,.262),gravel);
                base*=.819f+.132f*track+.147f*gravel+.538f*(cloud.g-.5f)+.382f*(fan.y-.48f);
                base=mix(base,shale,chin*(.46f+.381f*ridge));
                base*=1.f-.131f*smoothstep(.414f,.824f,grain.b+.381f*(fan.x-.48f));
                emit=base*.046f;
            }
            base=mix(base,sand,margin*(.23f+.464f*gravel)*(k==2 ? .28f:.72f));
            if (looseEdge) {
                // travel.py encodes half the fractional distance across each shoulder.
                float skirt=saturate(shoulderDistance);
                n=normalize(mix(float3(0,1,0),n,.17f+.83f*skirt));
                float spill=smoothstep(.023f,.484f,skirt+.70f*variation+.26f*(cloud.g-.5f));
                float3 soil=mix(float3(.213,.092,.046),float3(.575,.28,.114),grain.r);
                base=mix(base,soil,spill*.62f);
                base*=1.f+spill*(.413f*(speck-.48f)+.42f*(streak-.5f));
            }
        } else if (california) {
            float chaff=saturate(.344f*litter+.468f*fall.g+.465f*(cloud.g-.54f));
            float3 chip=ridgeStyle==-17.f ? float3(.289,.132,.044):float3(.517,.334,.147);
            base=mix(base,chip,margin*chaff*(k==2 ? .132f:.54f));
        } else if (arizona) {
            float shoulder=puffs*saturate(litter*.68f+.41f*cloud.b);
            float3 pine=mix(float3(.153,.063,.026),float3(.502,.254,.084),fall.g);
            base=mix(base,pine,shoulder*(k==2 ? .29f:.637f));
        } else if (texas) {
            float sand=puffs*saturate(litter*.51f+.4f*cloud.b);
            base=mix(base,float3(.42,.27,.14),sand*(k==2 ? .24f:.78f));
        } else if (!island) base=mix(base,leaf,litter);
        else if (k==3) base=mix(base,float3(.179,.141,.067),litter*.19);
        if (k==2 || k==16) {
            float glow=.5+.5*cos((uv.y-9090.)*.448799f);
            float inBore=float(ridgeStyle== -5.f)*smoothstep(9081.,9094.,uv.y)*(1.-smoothstep(9267.,9282.,uv.y));
            emit+=inBore*(.23+.81*margin)*glow*glow*float3(.233,.127,.033);
        }
        if (island && ridgeStyle<=-11.f && (k==3 || (k==6 && a<2.96f))) {
            float3 grit=stone.sample(basaltGrain,q*2.23f).rgb;
            base=cinderPath(p,n,d,a,grain,cloud,base,k==6,lava)*(.664f+.721f*grit.g);
        }
        if (texas && (k==2 || k==16)) {
            float nearBore=smoothstep(29815.f,29826.f,uv.y)*(1.f-smoothstep(29909.f,29921.f,uv.y));
            nearBore*=smoothstep(24500.f,28000.f,p.x);
            emit+=nearBore*(.064f+.043f*cos((uv.y-29828.f)*.448799f))*float3(.97,.56,.23);
        }
        if (ridgeStyle==-9.f && k==3)
            forestTread(base,emit,n,p,v,s,d,uv,streak,fall,grain,cloud,stone);
        if (paint) {
            float wear=clamp(.964f+variation*.56f+.37f*(speck-.45f)+.12f*(streak-.5f),.51f,1.17f);
            base=california && paint==40 ? coastHighway(base,uv,wear):islandPaint(base,paint,halfWidth,uv,wear);
        }
        if (island && ridgeStyle<=-11.f && (k==2 || k==16)) {
            base=islandPavement(base,p,a,d,grain,cloud,fall,streak,speck,k,habitat);
        }
        if (island && ridgeStyle==-10.f) {
            float2 deckUV=(p.xz+float2(5120,0))/(10.f*float(habitat.get_width()))+.5f;
            float cover=habitat.sample(clampLinear,deckUV).b;
            float gap=smoothstep(.18f,.84f,fall.g+.31f*(cloud.g-.47f));
            // Branches soften the fill after the last live shadow cascade.
            // The underlying paint and wheel marks get the same filtered light.
            base*=1.f-cover*(.099f+.31f*smoothstep(33.f,95.f,d))*(1.2f-.63f*gap);
            if (k==2) {
                float rub=abs(a-2.19f);
                float shoulder=smoothstep(2.79,4.22,a);
                float tyre=1.-smoothstep(.13f,.418f,abs(rub-.773f));
                base*=1.-.093f*tyre*(.79f+.52f*streak);
                base=mix(base,float3(.281,.168,.069),shoulder*litter*.64f);
            }
        }
        if (k==2) emit+=float3(.048,.061,.084)*pow(1.f-saturate(dot(n,v)),4.f);
    } else if (sierra && (k==51 || k==52 || k==53)) {
        base=sierraBark(base,uv,k,d,n,stone);
        ao=k==52 ? .86f:1.f;
    } else if (sierra && k==18) {
        base=sierraGranite(p,n,d,ridgeStyle,stone,grain,cloud)*mix(float3(.75),tint*2.26f,.57f);
        if (ridgeStyle==-28.f) {
            float wet=1.f-smoothstep(.234f,2.68f,p.y+242.76f+.81f*(grain.r-.524f));
            float pool=1.f-smoothstep(12.f,29.f,distance(p.xz,float2(1525,1033)));
            base*=1.f-wet*pool*.57f;
            emit+=pool*wet*float3(.009,.014,.021)*grain.b;
        }
    } else if (sierra && k==54) {
        float glint=saturate(dot(n,float3(.148,.709,-.687)));
        base=tint*float3(.588,.715,.819);
        emit=base*(.146f+.329f*glint*glint);
    } else if (sierra && k==42) {
        base=sierraFlow(p,uv,v,tint,d,f,stone,n,emit);
    } else if (passage && k==50) {
        float2 skin=stone.sample(repeatLinear,uv*.61f).rg;
        base*=.872f+.187f*skin.x+.073f*skin.y;
        float edge=pow(1.f-saturate(dot(n,v)),3.71f);
        float glint=pow(saturate(dot(reflect(-v,n),s)),73.f);
        emit+=float3(.027f,.037f,.043f)*edge+float3(.106f,.076f,.049f)*glint;
        if (tint.b>tint.r+.064f && abs(n.y)<.4f) {
            emit+=passageSky(reflect(-v,n),f)*(.087f+.32f*edge);
        }
    } else if (k==4 || k==8 || k==1 || k==20 || k==25) {
        float2 st=(k==4 ? uv*float2(.68,2.8) : q*float2(.74,.16));
        float g=wood.sample(repeatLinear,st).r;
        base*=.785+g*.32+grain.r*.2;
        if (ridgeStyle==-17.f && k==8 && d<150.f) {
            // Lamination and knots of the large timber span. Anchor the
            // grain at the crossing instead of projecting from the sky.
            float run=dot(p.xz,float2(.806f,.592f));
            float2 plank=float2(run*.105f,p.y*1.68f);
            float3 knot=wood.sample(repeatLinear,plank+.07f*cloud.rg).rgb;
            float2 curl=plank*float2(.39f,2.34f)+knot.gb*.176f;
            float notch=wood.sample(repeatLinear,curl).g;
            float join=abs(fract(p.y*5.93f)-.5f);
            float groove=(1.f-smoothstep(.015f,.116f,fwidth(p.y)))*smoothstep(.432f,.49f,join);
            float facing=1.f-smoothstep(.56f,.967f,abs(n.y));
            float film=.672f+.4f*knot.r+.49f*(notch-.454f)+.18f*variation-.23f*groove;
            base*=mix(1.f,film,facing*(1.f-smoothstep(46.f,150.f,d)));
        }
        if (k==1 && d<97.f) {
            // Keep the grain vertical even on a leaning trunk. Both planes
            // use absolute survey coordinates so orbiting never turns it.
            float2 drift=float2(q.x*.14f,cloud.r)*.026f;
            float2 barkScale=float2(1.53f,.213f);
            float4 a0=wood.sample(repeatLinear,p.xy*barkScale+drift);
            float4 a1=wood.sample(repeatLinear,p.zy*barkScale+drift.yx);
            float4 bark=mix(a0,a1,n.x*n.x);
            float band=smoothstep(.35f,.62f,bark.g+.31f*(grain.r-.5f));
            float depth=1.f-smoothstep(37.f,97.f,d);
            float lichen=smoothstep(.52f,.77f,bark.b+.36f*(cloud.b-.5f))*smoothstep(.26f,.57f,grain.g);
            float3 trunk=base*(.489f+.68f*band+.297f*bark.r);
            trunk=mix(trunk,float3(.125,.12,.074)*(.38f+grain.g),.55f*lichen);
            if (ridgeStyle==-17.f) {
                float2 fiber=float2(p.x+p.z*.786,p.y*.034f);
                float ridge=wood.sample(repeatLinear,fiber*float2(.762,.684)+.053*bark.rg).g;
                float groove=smoothstep(.169f,.563f,ridge+.46f*(bark.g-.5f));
                trunk*=mix(float3(.517,.49,.452),float3(1.16,1.137,1.085),groove);
                trunk=mix(trunk,float3(.108,.152,.06)*(.621f+grain.g),
                          smoothstep(.31f,.752f,lichen)*.711f);
            }
            base=mix(base,trunk,depth);
        }
        if (k==4) {
            float joint=abs(fract(uv.y*4.f)-.5f);
            float m=1.-smoothstep(.02,.32,fwidth(uv.y));
            base*=1.-.46*m*smoothstep(.426,.49,joint);
            if (island) {
                // Cut each plank from a different stretch of lumber.
                // Weather runs across the board, never along the bridge.
                float y=uv.y*4.f;
                float board=floor(y);
                float2 patch=wood.sample(repeatLinear,uv*float2(.23f,.17f)).gb;
                float shade=airNoise(float2(.437f,.611f)*board);
                float2 local=float2(uv.x*.216f,fract(y)*.21f)+float2(shade,shade*.63f);
                float2 grainX=dfdx(uv)*float2(.216,.84),grainY=dfdy(uv)*float2(.216,.84);
                float3 strip=wood.sample(basaltGrain,local,gradient2d(grainX,grainY)).rgb;
                float3 pores=wood.sample(basaltGrain,local*float2(1.282f,4.65f),
                                               gradient2d(grainX*float2(1.282f,4.65f),grainY*float2(1.282f,4.65f))).rgb;
                float light=1.f+.62f*(strip.g-.48f)+.54f*(pores.r-.461f)+.52f*(shade-.5f);
                float wear=smoothstep(.34f,.784f,patch.g+.69f*(strip.r-.41f));
                if (island && ridgeStyle<=-11.f) {
                    base=mix(base*float3(.663,.88,1.11),float3(.147,.101,.066),.36f*wear);
                    float u=abs(uv.x);
                    float rail=smoothstep(1.81f,2.76f,u);
                    base*=1.f-.28f*rail;
                    float parallel=min(abs(u-2.45f),abs(u-.89f));
                    float head=length(float2(parallel,(joint-.267f)*.25f));
                    float width=min(.043f,fwidth(uv.x)+fwidth(uv.y));
                    float bolt=1.f-smoothstep(.009f-width*.33f,.012f+width*.37f,head);
                    base=mix(base,float3(.054,.041,.039),m*bolt);
                }
                base*=mix(1.f,clamp(light,.54f,1.43f),m);
            }
        }
    } else if (k==31) {
        float sheen=volcanicRelief(p,n,d,1.f,lava);
        base*=sheen*(.83f+.48f*variation+.42f*(grain.r-.4f));
        ao=.48f+.52f*saturate(n.y+.13f);
    } else if (k==30) {
        // Near-black wet throat, horizontal ledges, warm lichens on the
        // middle wall and occasional creepers in the spray at the rim.
        float2 edge=float2(uv.x,p.y);
        float2 lines=stone.sample(repeatLinear,edge*float2(.079f,.03f)).rg;
        float2 rock=edge+float2(1.146f*lines.r,.779f*lines.g);
        float rift=airNoise(rock*float2(.214f,.093f))+.473f*airNoise(rock*float2(.467f,.148f));
        float3 damp=canopy.sample(basaltGrain,rock*float2(.367f,.172f)).rgb;
        float3 streak=stone.sample(repeatLinear,rock*float2(.153,.039)).rgb;
        float3 strata=stone.sample(repeatLinear,rock*float2(.057,.417)).rgb;
        float3 micro=fabric.sample(repeatLinear,rock*float2(.262,.17)).rgb;
        float3 moss=mix(float3(.047,.071,.011),float3(.215,.183,.052),
                        saturate(.84*streak.r+.934f*variation+.63*(strata.g-.41)));
        float3 wet=mix(float3(.01,.009,.013),float3(.085,.061,.044),
                       smoothstep(.3,.877,.92*strata.r+.276*streak.b+variation));
        float channel=abs(uv.x+1.19*sin(8*uv.y)+.86*sin(21*uv.y)-1.82*uv.y);
        float shoulder=6.9*airNoise(rock*.149)+3.8*variation;
        float mask=smoothstep(2.81f,9.91f,channel+shoulder-3.45f+2.27f*(rift-.739f));
        float cover=smoothstep(.28,.69,.51*micro.g+.79*streak.r+.64*strata.g-.41)*mask;
        cover*=smoothstep(.19,.51,uv.y+.11*streak.b+.12*variation);
        float verdant=smoothstep(.38f,.75f,.37f*streak.b+.67f*strata.r+.44f*variation);
        moss*=mix(float3(.81,.774,.728),float3(.864,1.255,.923),verdant);
        float fray=.51f+1.09f*micro.b+.51f*(streak.g-.38f);
        float terrace=1.f-smoothstep(.019f,.124f,abs(fract(p.y*.24f+rock.x*.032f+.663f*lines.g)-.5f));
        float algae=smoothstep(.23f,.68f,damp.b+.487f*(streak.g-.427f)+.452f*(rift-.74f));
        moss=mix(moss,mix(float3(.071,.093,.013),float3(.252,.231,.038),algae),.442f);
        float tangle=smoothstep(.04f,.96f,damp.b+.29f*(damp.g-.54f))+.212f;
        float lower=smoothstep(.201f,.341f,uv.y+.079f*rift+.034f*lines.r);
        cover=max(cover,.83f*mask*smoothstep(.254f,.764f,tangle)*lower);
        float dark=clamp(1.18f-.389f*terrace+.632f*(rift-.779f),.428f,1.47f);
        base=mix(wet,moss,cover)*max(.19,.23+.71*micro.g+.61*grain.b+variation);
        base*=dark*(.61f+.65f*tangle);
        base*=mix(1.f,clamp(fray,.43f,1.49f),cover*.67f);
        base*=.31+.83*smoothstep(.148,.53,uv.y+variation*.155);
        ao=.37+.63*smoothstep(0.,.68,uv.y);
    } else if (california && k==45) {
        // Painted redwood lap siding under the gables. Filter the narrow
        // lip in metres to avoid sparkling on the far side of the village.
        float board=p.y*5.72f;
        float lip=fract(board);
        float read=1.f-smoothstep(.113f,.578f,fwidth(board));
        float pattern=.085f*(.5f-lip)+.093f*smoothstep(.843f,.966f,lip)
                      -.35f*(1.f-smoothstep(.012f,.133f,lip));
        float2 st=float2((p.z+p.x*.791f)*.148f,p.y*1.63f);
        float fiber=wood.sample(repeatLinear,st).g;
        base*=.974f+.291f*(fiber-.457f)+variation*.25f+read*pattern;
        ao=.937f;
    } else if (country && k==42) {
        base=countryRiver(p,n,v,uv.x,d,f.clock.x,stone,emit);
        emit*=1.f-.886f*earlyMorning(f);
    } else if ((california || staircase) && k==42) {
        bool lagoon=ridgeStyle==-19.f && p.x<787.f && p.z>1190.f && p.z<1718.f;
        float2 wave=lagoon ? p.xz*float2(.051,.124):uv*float2(.354,.142);
        wave-=float2(.017,.223)*f.clock.x;
        float3 flow=stone.sample(repeatLinear,wave+.26*cloud.gb).rgb;
        float3 riffle=stone.sample(repeatLinear,wave*2.11f+.16*flow.gb+f.clock.x*.056f).rgb;
        float crest=smoothstep(.626f,.826f,flow.g+.547f*(riffle.r-.468f));
        float shallow=smoothstep(.21f,.945f,abs(uv.x)+.102f*variation);
        n=normalize(float3(.064f*n.x,1.f,.064f*n.z)+float3(flow.g-.5,0,flow.r-.5)*.265f);
        float rim=pow(1.f-saturate(dot(v,n)),4.f);
        float3 bed=mix(float3(.032,.127,.131),float3(.163,.164,.079),shallow);
        base=mix(bed*(.55f+.85f*riffle.b),float3(.651,.781,.742),crest*.62f);
        emit=float3(.009,.018,.022)+rim*float3(.112,.148,.182);
        if (staircase) {
            // At the outlet, the channel and pool overlap. Evaluate the same
            // concentric ripples and foam in world space on both surfaces.
            bool upper=p.x< -18000.f;
            float3 delta=p-(upper ? float3(-19756,-62.2,2178):float3(-16977,-176.6,5054));
            if (abs(delta.y)<2.9f && length(delta.xz)<23.f) {
                float2 axis=normalize(upper ? float2(4,10):float2(8,8));
                float2 st=float2(dot(delta.xz,float2(-axis.y,axis.x)),dot(delta.xz,axis))
                         /(upper ? float2(4.8,6.6):float2(10.6,14.4));
                float3 pool=calfCreekPool(st,p,v,f.clock.x,grain,stone);
                float blend=1.f-smoothstep(.964f,1.431f,length(st));
                base=mix(base,pool*.41f,blend);
                emit=mix(emit,pool*.72f,blend);
            }
            float2 lip=p.xz-(upper ? float2(-19760,2168):float2(-16985,5046));
            float chute=(1.f-smoothstep(1.25f,3.94f,length(lip)))*(.63f+.47f*flow.g);
            emit+=float3(.141,.208,.192)*chute;
            emit+=float3(.623,.716,.698)*chute*smoothstep(.514f,.708f,flow.g+.681f*variation);
        }
        if (lagoon) {
            // Across the sand spit, the surface reflects the sky in long
            // bands. Keep the swells in metres even from the high road.
            float2 delta=float2(.009f,.023f)*f.clock.x;
            float2 broad=stone.sample(repeatLinear,p.xz*float2(.013,.031)-delta*.36f).rb-.5f;
            float2 fetch=float2(.83f*p.x-.56f*p.z,.56f*p.x+.83f*p.z);
            float2 cap=stone.sample(repeatLinear,fetch*float2(.023,.176)+.22f*broad-delta).rg-.5f;
            float2 tilt=.257f*broad+.19f*cap+.082f*(flow.gb-.5f);
            n=normalize(float3(tilt.x,1.f,tilt.y));
            float3 ray=reflect(-v,n);
            float flash=pow(saturate(dot(ray,s)),132.f);
            float light=smoothstep(.025f,.327f,ray.y);
            float glass=pow(1.f-saturate(dot(n,v)),3.f);
            float3 green=mix(float3(.013,.083,.097),float3(.138,.161,.081),shallow);
            base=green*(.872f+.821f*broad.y+.614f*cap.x);
            emit=mix(float3(.021,.076,.072),float3(.153,.272,.361),light)
                 *(.055f+.53f*glass)+float3(.72,.67,.41)*flash;
            emit+=float3(.14,.173,.181)*smoothstep(.139f,.319f,cap.y+.75f*broad.x);
        }
    } else if (california && k==43) {
        // A narrow rotating highlight runs around the lantern room.
        float beam=pow(saturate(dot(-v.xz,float2(cos(f.clock.x*.55),sin(f.clock.x*.55)))),39.f);
        emit=float3(2.83,1.877,.76)*(.36f+beam*2.4f);
        if (f.clock.y==2.f) {
            // Backlit glass at night. The lens sits inside the gallery.
            // Fade the fine rings before they fall below two pixels.
            float band=abs(uv.y-.49f);
            float face=saturate(dot(n,v));
            float lens=exp2(-13.f*band*band-6.f*(1.f-face));
            float rings=1.f+.094f*cos(uv.y*87.965f)*(1.f-smoothstep(48.f,147.f,d));
            float focus=(.82f+beam*.98f)*lens*rings;
            emit=float3(3.12,.894,.093)*(.63f+.61f*face-.47f*band)
                +float3(11.6,5.84,1.16)*focus;
        }
    } else if (california && k==44) {
        n=normalize(float3(n.x,.52f+abs(n.y),n.z));
        emit=base*float3(.302,.265,.331);
    } else if (k==26 || k==28) {
        float flowClock=f.clock.x;
        if (staircase && k==26) flowClock*=5.243f/(p.x<-18000.f ? 2.368f:2.8f);
        float3 water=cascadeColor(k,uv,p,grain,flowClock,stone);
        if (staircase && k==26) {
            float white=smoothstep(-.071f,.171f,uv.y+.303f*variation+.063f*sin(uv.x*3.1f));
            float3 run=mix(float3(.019,.104,.117),float3(.256,.483,.476),saturate(.446f+variation*1.93f));
            water=mix(run,water,white);
        }
        emit=water*(k==26 ? .704f:.729f);
        base=water*.46f;
    } else if (k==29) {
        emit=base*.23;
    } else if (ridgeStyle==-22.f && k==7) {
        float3 pool=p.z<0.f ? pasturePond(p,v,f.clock.x,uv.x,stone) : calfCreekPool(uv,p,v,f.clock.x,grain,stone);
        emit=pool*.72f;
        base=pool*.41f;
    } else if (ridgeStyle==-9.f && p.y>-217.f && k==7) {
        float3 pool=plungePool(uv,f.clock.x,grain,cloud,stone);
        emit=pool*.73f;
        base=pool*.38f;
    } else if ((passage || sierra) && (k==7 || k==27)) {
        base=passageWater(p,v,s,d,uv.x,k==27,f,stone,lake,n,emit);
    } else if (k==7 || k==27) {
        float2 drift=float2(.0081f,.0034f)*f.clock.x;
        float2 ripple=(stone.sample(repeatLinear,q*float2(.042,.125)+drift).rg-.5)*.088;
        ripple+=(stone.sample(repeatLinear,q*float2(.123,.361)-drift*1.83).br-.5)*.042;
        ripple*=1.+f.weather.x*1.9;
        bool openSea=island && p.y < -301.f;
        if (island) {
            // Break up repeated rows of reflected clouds at high altitude.
            // Warp in metres before filtering, with a second, oblique swell
            // so a still lens and a moving one see the same wave train.
            float2 swell=stone.sample(repeatLinear,p.xz*float2(.0129,.0093)-drift*.36).rg-.5;
            float2 wind=float2(.8*q.x+.6*q.y,.8*q.y-.6*q.x);
            float2 wake=wind*float2(.0361,.1057)+swell*.43+drift.yx;
            float2 crossed=stone.sample(repeatLinear,wake).br-.5;
            float2 path=q*float2(.042,.125)+float2(.34,.55)*swell+drift;
            float2 chop=stone.sample(repeatLinear,path).rg-.5;
            float scale=1.f+f.weather.x*1.9f;
            ripple=.31*ripple+(.037f*chop+.048f*float2(.8*crossed.x-.6*crossed.y,
                               .6*crossed.x+.8*crossed.y)+.052f*swell)*scale;
            ripple*=openSea ? 1.62:.49;
            if (openSea) ripple+=(stone.sample(repeatLinear,p.xz*float2(.009,.022)-drift*.41).rg-.5f)*.147;
        }
        n=normalize(float3(ripple.x,1.,ripple.y));
        float3 ray=reflect(-v,n);
        float glint=pow(saturate(dot(ray,s)),112.f);
        float power=.22+.49*pow(1.-saturate(dot(v,n)),3.f);
        float3 hills=mix(float3(.068,.153,.12),mountainSky(ray,f),smoothstep(.022,.231,ray.y));
        if (f.bodyOffset.w== -1.f && (ridgeStyle== -6.f || ridgeStyle== -10.f)) {
            float4 clip=landscapeClip(f,p);
            float2 st=(clip.xy/max(.001,clip.w))*float2(.5,-.5)+.5;
            float2 distortion=ripple*(.33+.56*smoothstep(.0,.19,v.y));
            float4 image=lake.sample(clampLinear,st+distortion);
            hills=image.rgb+(1.-image.a)*mountainSky(ray,f);
        }
        base=float3(.021,.124,.129)*(.72+.41*grain.b)*(1.-power*.8);
        if (island) {
            float deep=smoothstep(0.f,.42f,saturate(v.y));
            if (ridgeStyle==-9.f && !openSea) {
                base=float3(.023,.042,.054)*(.73f+.53f*grain.g);
                power*=.22f;
            } else if (openSea || ridgeStyle==-10.f) {
                float coast=openSea ? 1.f:smoothstep(122.f,243.f,length(p.xz-float2(214,-46)));
                base=mix(float3(.028,.121,.111),mix(float3(.009,.061,.141),float3(.01,.183,.203),deep),coast);
                base*=.77f+grain.b*.26;
                power=mix(.42+.45*pow(1.-saturate(dot(v,n)),4.f),power*.42f,coast);
                if (ridgeStyle==-10.f) {
                    // Wind ruffles the bay, leaving the short reflections
                    // inside Waihonu Pond undisturbed. Integrate along each
                    // narrow wave packet at grazing angles across the shore.
                    float chop=coast*smoothstep(58.f,251.f,d);
                    constexpr sampler surfaceWind(coord::normalized,address::repeat,
                            filter::linear,mip_filter::linear,max_anisotropy(8));
                    float2 wind=float2(.92*p.x+.392*p.z,.92*p.z-.392*p.x);
                    float2 scale=wind*float2(.109,.039)+drift*.53f;
                    float3 patch=stone.sample(surfaceWind,p.xz*.009f+drift*.12f).rgb;
                    float3 flakes=stone.sample(surfaceWind,scale+patch.rg*.293f).rgb;
                    float3 lines=stone.sample(surfaceWind,wind*float2(.047,.011)+drift*.79f+.19f*patch.gb).rgb;
                    float3 sea=mix(float3(.016,.07,.083),float3(.056,.15,.197),
                              saturate(.023f+patch.r*.78f+flakes.r*.371f));
                    float windward=clamp(.91f+.72f*(flakes.g-.43f)+1.33f*(lines.g-.419f),.461f,1.49f);
                    base=mix(base,sea*windward,chop);
                    float tip=smoothstep(.479f,.716f,lines.b*.59f+flakes.g*.75f+.24f*ripple.y);
                    base+=chop*tip*tip*float3(.056,.077,.079);
                    power*=1.f-.534f*chop;
                    hills=mix(hills,float3(.124,.23,.35),.776f*chop);
                }
                if (openSea) {
                    // Do not mirror the entire cloud deck into a single
                    // distant wave. At a high overlook a pixel can cover
                    // many metres of water. Blend towards diffuse skylight.
                    float farWater=smoothstep(549.f,3450.f,d);
                    float3 light=mix(float3(.19,.414,.734),islandHorizon(saturate(dot(ray,s)),false),
                                     1.f-smoothstep(.01f,.35f,ray.y));
                    hills=mix(islandSky(ray,f),light,farWater*.967f);
                    float2 rolls=stone.sample(repeatLinear,p.xz*float2(.00096,.0026)+drift*.083).gb;
                    hills*=1.f+farWater*(.23f*(rolls.g-.5f)+.13f*(rolls.r-.5f));
                    power*=1.f-.33f*farWater;
                }
            } else {
                base=float3(.029,.137,.129)*(.46f+.42*grain.r);
                power=.41+.45*pow(1.-saturate(dot(v,n)),4.f);
            }
        }
        emit=hills*power+float3(1.23,1.03,.752)*glint;
    } else if (k==0 || k==12 || k==19) {
        float back=pow(saturate(dot(-v,s)),3.f);
        float3 mask=n*n;
        float3 uvw=p*.086+a.seed;
        float4 stitch=fabric.sample(repeatLinear,uvw.xy)*mask.z
                    +fabric.sample(repeatLinear,uvw.yz)*mask.x
                    +fabric.sample(repeatLinear,uvw.zx)*mask.y;
        float accents=fabric.sample(repeatLinear,(p.xy+p.z*float2(.93,.47))*.017).g;
        base*=.26+.47*stitch.b+.31*(grain.r-.5)+.59*stitch.g+.32*accents;
        if (california) {
            float side=saturate(.551f+.578f*n.y);
            float bud=saturate(.42f+1.19f*(stitch.b-.39f)+.677f*(stitch.g-.44f));
            float3 hue=mix(float3(.49,.666,.842),float3(1.13,1.087,.785),side);
            base*=hue*(.638f+.663f*bud+.489f*(accents-.464f));
            float tip=smoothstep(.49f,.81f,stitch.g+.26f*accents);
            ao=.618f+.438f*side;
            emit=base*(.172f+.414f*back)*(.637f+.536f*tip);
            if (k==0) {
                emit+=tint*tint*float3(.092,.147,.15)*(1.f-.79f*side);
                base*=.77f+.399f*tip;
            } else if (k==12) {
                n=normalize(float3(n.x*.56f,abs(n.y)+.39f,n.z*.56f));
                emit+=base*(.177f+.15f*back);
            }
        } else if (arizona || staircase) {
            float crown=saturate(.564f+.606f*n.y);
            float bloom=smoothstep(.29f,.789f,stitch.b+stitch.g*.299f);
            base*=mix(float3(.469,.672,.82),float3(1.14,1.096,.788),crown)*(.65f+.57f*bloom);
            emit=base*float3(.266,.214,.095)*(.24f+.76f*back)*crown;
            ao=.54f+.51f*crown;
            if (k==0) {
                // Sky and ground bounce fill the spaces between branches.
                float open=1.f-clamp(n.y+.54f,.13f,.918f);
                emit+=tint*tint*float3(.147,.193,.173)*open;
                float haze=smoothstep(89.f,241.f,d);
                float tuft=clamp(1.f+1.2f*(stitch.b-.5f)+.83f*(accents-.49f),.39f,1.46f);
                base*=mix(float3(1),float3(1.05,.916,.86)*tuft,haze);
            }
        } else if (texas) {
            // Dusky pinyon and wind-scoured cottonwood. Keep blossoms
            // and waxy leaves separate from the broad crowns.
            float glade=saturate(.64f+n.y*.49f);
            float tip=smoothstep(.34f,.88f,stitch.b+.38f*(stitch.a-.42f));
            float3 leaf=mix(float3(.512,.686,.889),float3(.98,1.015,.869),glade);
            base*=leaf*(.67f+.42f*tip+.35f*(stitch.g-.5f));
            if (k!=12) base*=float3(.62,.791,.915);
            emit=base*float3(.159,.179,.086)*(.23f+.77f*back)*glade;
            ao=.636f+.418f*glade;
        } else {
        if (k==0) {
            base*=mix(float3(.78,.61,.56),float3(1.26,1.16,1.03),saturate(.69*stitch.r+.51*accents));
            base*=.72+.39*saturate(.31+n.y);
        }
        base*=mix(float3(.92,.87,.89),float3(1.19,1.17,.98),stitch.b);
        emit=base*(.114+.39*back)*saturate(n.y+.8);
        ao=.75+.34*saturate(.6+n.y);
        if (k==0 || k==12) {
            // Separate the smaller, curled leaves on sunlit shoulders
            // from the cooler interior. Use the filtered leaf silhouettes
            // for detail so neither camera gets screen-door breakup.
            float shine=saturate((stitch.g-.50f)*1.75f+.46f);
            float maple=saturate((tint.r-tint.g)*5.6f);
            float cool=saturate((tint.g-tint.r)*4.2f);
            float near=1.f-smoothstep(43.f,149.f,d);
            float3 facing=mix(float3(.78,.88,1.03),float3(1.12,1.09,.934),shine);
            base*=mix(float3(1.f),facing*(.74f+.44f*shine),near);
            float lobes=smoothstep(.13f,.64f,stitch.a);
            float tips=saturate(.77f*lobes+.56f*smoothstep(.43f,.91f,stitch.b));
            float3 gold=mix(float3(.101,.115,.043),float3(.663,.283,.045),maple);
            base+=tips*near*(.066f*gold+base*(.32f+maple*.13f));
            float scatter=(.006f+.015f*shine)*saturate(.57f-.34f*n.y)*(.73f+.62f*back);
            emit+=mix(float3(.637,.469,.313),float3(.247,.641,.58),cool)*scatter*near;
            // The flat underside of a hemlock bough catches green light.
            emit+=float3(.0065f,.014f,.012f)*saturate(-n.y)*near*(.39f+shine);
        }
        if ((arizona || staircase) && k==12) {
            // Sun reaches the shaded side of a thin grass blade too.
            n=normalize(float3(n.x*.58f,abs(n.y)+.45f,n.z*.58f));
            emit+=base*(.21f+.18f*back);
        }
        if (island && !mirror)
            islandFoliage(base,emit,n,p,v,s,d,tint,stitch,grain,cloud,k,canopy);
        }
    } else if (island && (k==37 || k==38)) {
        // Local facade coordinates from bayview.py. Keep the tall covered
        // galleries, window groups and eave shadows readable across Hilo Bay.
        float seed=float(a.seed);
        float2 count=k==37 ? float2(4.f+floor(seed*5.f),1.f+floor(seed*2.86f)):float2(3+floor(seed*2.5f),1);
        float3 siding=mix(float3(.799,.922,1.08),float3(1.117,.937,.802),fract(seed*7.19f));
        base*=siding*(.771f+.556f*fract(seed*3.3f));
        float2 wall=uv*count;
        float2 fade=1.f-smoothstep(.19f,.88f,fwidth(wall));
        float2 panel=abs(fract(wall)-.5f);
        float2 panes=mix(float2(.71,.46),1.-smoothstep(float2(.31,.166),float2(.4,.3),panel),fade);
        float blind=fract(seed*11.1f+floor(wall.x)*.73f+floor(wall.y)*.38f);
        float3 glass=mix(float3(.021,.057,.086),float3(.11,.203,.247),(.26f+.7f*blind)*(.53f+.46f*seed));
        float arcade=(1.f-smoothstep(.12f,.4f,uv.y))*(k==37 ? .77f:.21f);
        base=mix(base,glass,max(arcade,panes.x*panes.y));
        float trim=1.f-smoothstep(.027f,.076f,abs(uv.y-(k==38 ? .283f:.401f)));
        base=mix(base,float3(.314,.136,.069),trim*.69f*smoothstep(.643f,.755f,seed));
        float lip=smoothstep(.732f,.91f,uv.y);
        base*=max(.17f,1.f-.71f*lip);
        base+=float3(.094,.075,.05)*(1.f-lip);
        ao=.78f+.22f*seed;
    } else if (k==32) {
        // Forest streams. Red marks the step down to each pool, green
        // marks lee-side wakes and blue is short-range stone contact.
        float2 current=uv-float2(0,f.clock.x*1.76f);
        float2 curl=stone.sample(repeatLinear,current*float2(.091,.041)).br-.5f;
        float3 rush=stone.sample(repeatLinear,current*float2(.237,.083)+curl*.13).rgb;
        float3 licks=stone.sample(repeatLinear,current*float2(.664,.194)+curl*.18).rgb;
        float2 ripple=curl*.138+(rush.bg-.5)*.236+(licks.bg-.5)*.061;
        n=normalize(n+float3(ripple.r,0,ripple.g));
        float3 ray=reflect(-v,n);
        float window=smoothstep(.14,.89,ray.y+.38*curl.x+.18*(rush.r-.5));
        float rim=.062+.77*pow(1.-saturate(dot(n,v)),3.8f);
        float3 canopy=mix(float3(.041,.058,.021),float3(.694,.837,.924),window);
        float boil=(.67*tint.r+.91*tint.g)*(.69+.41*curl.x+.46*rush.r);
        float foam=smoothstep(.314,1.064,boil+.46*(licks.g-.5)+.52*(rush.g-.5));
        float wet=(1.-.69*tint.b)*(.86+.21*licks.r);
        if (tint.r>.22f) {
            // Weight foam locally. A whole steep run rarely breaks at
            // the same time. The current in UV.y increases downstream.
            float2 torrent=uv-float2(0.f,3.91f*f.clock.x);
            float3 rapid=stone.sample(basaltGrain,torrent*float2(.142f,.087f)+curl*.196f).rgb;
            float breakup=.73f*(rapid.b-.456f)+.68f*(rush.r-.462f)+.46f*(licks.b-.472f);
            float jet=smoothstep(.399f,.846f,boil+breakup);
            foam=mix(foam,jet,smoothstep(.22f,.51f,tint.r));
            wet*=clamp(.83f+.65f*(rapid.r-.32f)+.35f*(licks.b-.518f),.57f,1.32f);
        }
        base=mix(float3(.062,.073,.046)*(.69+.67*cloud.b),float3(.64,.759,.742),foam)*wet;
        emit=mix(canopy*rim,float3(.356,.409,.395),foam)*wet;
        ao=mix(.76,1.,foam);
        if (ridgeStyle==-9.f) {
            // The water strip leaving the plunge basin shares the
            // elevations and eddies of the deep pool. Fade into the
            // shallower, faster stream only after passing its shore.
            bool main=p.x<-620.f;
            float3 center=main ? float3(-785,-116.675,305):float3(-510,-107.955,-142);
            float3 a=p-center;
            if (abs(a.y)<8.f && length(a.xz)<71.f) {
                float2 axis=main ? float2(.851,-.525):float2(.518,.855);
                float lateral=dot(float2(-axis.y,axis.x),a.xz);
                float along=dot(axis,a.xz)-.006f*lateral*lateral-1.4f*sin(lateral*.091f);
                float2 st=float2(along,lateral)/(main ? 1.f:.56f)-float2(19,0);
                float rim=1.f-smoothstep(24.8f,40.f,length(st));
                float3 dark=plungePool(st,f.clock.x,grain,cloud,stone);
                emit=mix(emit,dark*.73f,rim);
                base=mix(base,dark*.38f,rim);
                ao=mix(ao,1.f,rim);
            }
        }
    } else if (k==34) {
        base=pitFace(p,n,stone,lava)*(.741f+.79f*tint);
        ao=.721+.27*saturate(n.y+.36);
    } else if (country && k==46) {
        float join=1.f-smoothstep(.27f,5.1f,float(a.edge)+.68f*variation);
        float occlusion=float(a.seed)*.90f*(.63f+.37f*join);
        ao=1.f-.38f*occlusion;
        base=countryGround(p,n,d,tint,grain,cloud,stone,habitat,canopy,flanks,summit,s,plateauSun,true,join);
        base*=1.f-occlusion*(.53f+.2f*smoothstep(42.f,108.f,d));
    } else if (country && k==18) {
        float3 face=countryStone(p,n,d,grain,cloud,.67f,stone);
        float crown=smoothstep(30300.f,32800.f,-p.z);
        float bounce=saturate(.162f-.827f*n.y);
        base=mix(base,face,.53f+.297f*crown)*(.966f+.249f*variation);
        emit=base*bounce*crown*float3(.159,.096,.057);
    } else if (staircase && (k==33 || k==18 || k==46)) {
        float3 face=k==46 ? float3(0.f):staircaseStone(p,n,d,ridgeStyle==-21.f,grain,cloud,.54f,stone);
        if (k==33) {
            float wet=smoothstep(.369f,.724f,cloud.r+.374f*(grain.g-.46f));
            base=mix(base,face,.391f)*(.912f+.336f*variation);
            base=mix(base,float3(.057,.092,.018),wet*saturate(n.y+.417f));
            emit=base*(.141f+.14f*wet);
        } else if (k==46) {
            float join=1.f-smoothstep(.31f,ridgeStyle==-21.f ? 3.79f:8.8f,
                                      float(a.edge)+1.71f*variation);
            float occlusion=float(a.seed)*.90f*(.63f+.37f*join);
            ao=1.f-.38f*occlusion;
            base=staircaseGround(p,n,d,tint,grain,cloud,ridgeStyle==-21.f,stone,habitat,canopy,
                                 flanks,s,plateauSun,true,join);
            base*=1.f-occlusion*(.53f+.2f*smoothstep(42.f,108.f,d));
        } else {
            base=mix(base,face,.241f)*(.874f+.742f*variation+.149f*saturate(n.y));
        }
    } else if (k==33) {
        // Damp shaded flanks and brighter moss on upward-facing surfaces.
        float3 mask=n*n;
        float3 xyz=p*.943;
        float3 bud=stone.sample(repeatLinear,xyz.xy).rgb*mask.z
                  +stone.sample(repeatLinear,xyz.yz).rgb*mask.x
                  +stone.sample(repeatLinear,xyz.zx).rgb*mask.y;
        float3 grit=stone.sample(repeatLinear,xyz.xy*2.74).rgb*mask.z
                   +stone.sample(repeatLinear,xyz.yz*2.74).rgb*mask.x
                   +stone.sample(repeatLinear,xyz.zx*2.74).rgb*mask.y;
        float up=saturate(n.y+.792*(bud.r-.5)+.73*(grit.g-.5)+.42*(cloud.r-.5));
        float moss=smoothstep(.55,.962,up+.44*(float(a.seed)-.57));
        n=normalize(n+(grit.rbg-.5)*.29+(bud.gbr-.5)*.146);
        base=mix(base*.538,float3(.103,.149,.024),moss);
        base*=.78+1.126*(bud.g-.5)+1.34*(grit.r-.5)+.71*(grain.g-.5)+.47*up;
        float spec=pow(saturate(dot(v,reflect(-s,n))),31.f);
        emit=base*(.166+.34*moss)+.31*spec*(1.-moss);
    } else if (k==23) {
        float2 flow=float2(uv.x*.63,uv.y*.66-f.clock.x*1.61);
        float pulse=airNoise(flow*float2(13.2,3.07));
        float white=airNoise(flow*float2(41.6,9.83)+.12*pulse);
        float mist=smoothstep(.23,.88,.72*pulse+.36*white);
        float rim=pow(1.-saturate(dot(n,v)),2.f);
        base=mix(float3(.043,.204,.217),base,mist);
        emit=float3(.68,.868,.921)*(.065+.68*mist+.37*rim+.17*white);
        ao=.83+.15*white;
    } else if (k==10) {
        emit=base*.31;
    } else if (k==18 || k==5) {
        float veins=fabric.sample(repeatLinear,q*.146).b;
        base*=.79+variation*.782+.38*veins;
        if (k==18) {
            if (ridgeStyle>-11.f) base=mix(base,float3(.069,.101,.022),smoothstep(.39,.79,n.y+variation)*.61);
            base*=.79+.23*saturate(n.y)+.35*(veins-.4);
            if (california) {
                float3 w=n*n; w*=w;
                w/=max(.02f,w.x+w.y+w.z);
                float3 fold=bendStrata(stone,p*float3(.172,.426,.213),w);
                float3 split=bendStrata(stone,p*float3(.356,.866,.34)+.11f*fold,w);
                float rib=saturate(.5f+.84f*(split.g-.473f)+.752f*(fold.b-.52f)+.43f*variation);
                float wet=1.f-smoothstep(.67f,2.46f,p.y+(ridgeStyle==-24.f ? 273.08f:0.f)+.54f*rib);
                base*=mix(float3(.341,.441,.492),float3(1.238,1.25,1.18),rib);
                base*=mix(float3(1),float3(.442,.594,.74),wet);
                emit+=float3(.007,.014,.021)*wet;
                if (ridgeStyle==-20.f && d<135.f) {
                    // West-facing shale, fractured along its sloping beds.
                    float3 ledge=p;
                    ledge.y+=.24f*p.z-.134f*p.x+.143f*split.g;
                    float3 grit=bendStrata(stone,ledge*float3(.626f,2.36f,.61f),w);
                    float line=smoothstep(.283f,.74f,grit.b+.28f*(fold.g-.46f));
                    float visible=(1.f-smoothstep(45.f,135.f,d))*
                                   (1.f-smoothstep(13.f,30.f,length(p.xz-float2(-589.68f,2289.f))));
                    base*=mix(1.f,.53f+line*.997f,visible);
                    // Diffuse light from the breaking sea reaches inside the lip.
                    float wall=visible*(1.f-smoothstep(2.95f,6.1f,p.y));
                    emit+=float3(.006f,.012f,.015f)*wall*(.51f+line);
                    n=normalize(n+visible*(float3(grit.r,split.g,grit.b)-.46f)*.84f);
                }
            } else if (ridgeStyle==-14.f) {
                float3 weight=n*n; weight*=weight;
                weight/=max(.01f,weight.x+weight.y+weight.z);
                float3 cut=bendStrata(stone,p*float3(.126f,.69f,.126f),weight);
                float3 joint=bendStrata(stone,p*float3(.439f,.155f,.439f),weight);
                float grain=smoothstep(.29f,.641f,cut.g+.78f*(joint.g-.516f));
                float edge=saturate(.586f+n.y*.76f);
                float3 dust=mix(float3(.492,.349,.246),float3(.859,.743,.552),grain);
                base=mix(base,dust*(.491f+edge*.46f),.183f);
                base*=.46f+.56f*grain+.294f*edge+.55f*(joint.r-.471f);
                ao=.424f+.623f*edge;
            } else if (arizona && d<238.f) {
                // Keep the texture attached to the shelf as it rolls from a
                // flat cap over the lip and down the cut face. Blend in 3D
                // so the two shoulders of a curved neck share a seam.
                float3 weight=n*n;
                weight*=weight;
                weight/=max(.01f,weight.x+weight.y+weight.z);
                float3 bedding=bendStrata(stone,p*float3(.17f,.49f,.17f),weight);
                float3 calcite=bendStrata(stone,p*float3(.69f,1.03f,.69f),weight);
                float3 level=p+float3(0,.081f*(bedding.g-.5f),0);
                float3 seam=bendStrata(stone,level*float3(.068f,.972f,.068f),weight);
                float grit=.79f*(calcite.g-.49f)+.62f*(bedding.r-.5f);
                float line=.95f*(seam.b-.493f);
                base*=1.f+grit*(1.f-smoothstep(19.f,88.f,d))+line*(1.f-smoothstep(98.f,238.f,d));
            } else if (d<64.f) {
                float2 face=abs(n.x)>abs(n.z) ? p.zy:p.xy;
                face.y+=face.x*.181;
                float4 mineral=stone.sample(repeatLinear,face*float2(.73f,1.48f));
                float4 seam=stone.sample(repeatLinear,face*float2(.173f,1.09f)+.012f*mineral.rr);
                float mixin=.63f*(mineral.g-.46f)+.72f*(seam.b-.49f);
                float moss=smoothstep(.53f,.77f,mineral.b)*smoothstep(.31f,.63f,n.y+variation);
                base*=1.f+mixin*(1.f-smoothstep(23.f,63.f,d));
                if (ridgeStyle>-11.f) base+=moss*float3(.086,.111,.024)*(1.f-smoothstep(14.f,43.f,d));
            }
        }
        if (k==5 && ridgeStyle==-10.f && p.y<3.27f && distance(p.xz,float2(230.8,-59.7))<10.21f) {
            // Waihonu arch. Project into the face of each stone, including
            // the sides which otherwise stretch a texel all the way down.
            float2 cut=float2(.608f*p.x-.794f*p.z,p.y);
            cut=mix(cut,p.xz,smoothstep(.51f,.92f,abs(n.y)));
            float4 chip=stone.sample(basaltGrain,cut*2.186f);
            float4 seam=stone.sample(basaltGrain,cut*.674f+.077f*chip.rr);
            float pit=smoothstep(.225f,.457f,chip.b+.385f*(seam.g-.521f));
            float dry=smoothstep(.17f,.658f,p.y+.359f*(seam.b-.47f));
            float mottled=clamp(.712f*chip.g+1.13f*seam.r+.16f*pit,.491f,1.52f);
            float3 masonry=tint*(.762f+.344f*pit)*mottled*(.437f+.58f*dry);
            base=mix(base,masonry,1.f-smoothstep(9.1f,10.21f,distance(p.xz,float2(230.8,-59.7))));
        }
        if (passage && k==5 && uv.x< -4.f) {
            // Dam formwork is parameterised by chainage, so the joints
            // stay vertical around the curve and never crawl between lifts.
            float2 at=uv*float2(.0621f,.365f);
            float2 gap=abs(fract(at+.5f)-.5f);
            float2 px=max(float2(.0001f),fwidth(at));
            float2 line=(1.f-smoothstep(float2(0),.022f+.68f*px,gap))*(1.f-smoothstep(.04f,.42f,px));
            float wash=stone.sample(repeatLinear,uv*float2(.073f,.0092f)).g;
            float joint=stone.sample(repeatLinear,floor(at)*.126f).r;
            base*=max(.18f,.628f+.58f*wash+.155f*(joint-.5f)-.197f*line.x-.19f*line.y);
            base*=mix(.562f,1.02f,smoothstep(1.f,12.f,uv.y));
            base*=mix(1.f,.638f,smoothstep(33.f,90.f,uv.y+wash*23.f));
        }
        if (k==5 && uv.y>1000) {
            float2 cell=uv*float2(4.,1.04);
            cell.y+=.5*floor(cell.x);
            float edge=1.-abs(fract(cell.y)*2.-1.);
            base*=.89+.19*grain.g-.24*(1.-smoothstep(0.,.073,edge));
        }
    } else if (k==14) {
        float flicker=.5+.5*cos((uv.y-9090.)*.448799f);
        emit+=float3(.37,.186,.058)*flicker*flicker*(.24+.66*grain.g);
        ao=.62;
    } else if (staircase && k==47) {
        float weave=wood.sample(repeatLinear,uv*float2(17.,24.)).g;
        float hem=1.f-smoothstep(.003f,.026f,min(min(uv.x,1.f-uv.x),min(uv.y,1.f-uv.y)));
        float lantern=max(earlyMorning(f),f.clock.y==2.f ? 1.f:0.f);
        float center=1.f-smoothstep(.02f,.612f,length(uv-.5f));
        base*=.889f+.27f*(weave-.46f)-.228f*hem;
        emit=base*float3(1.61,.871,.357)*(.158f+center)*lantern;
    } else if (k==15) {
        emit=float3(4.,2.36,.82);
        if (staircase && ridgeStyle==-21.f && distance(p.xz,float2(-181.,-584.))<12.f) {
            // Let the blue sky stay visible in the entrance glass by day.
            // At dusk the interior and two low porch lights take over.
            float3 reflected=mountainSky(reflect(-v,n),f);
            float dusk=max(earlyMorning(f),max(float(f.clock.y==2.f),1.f-smoothstep(.13f,.57f,s.y)));
            float light=smoothstep(3.2f,3.75f,distance(p.xz,float2(-179.618,-583.026)));
            base*=mix(.172f,.38f,light);
            emit=mix(.35f*reflected+float3(.21,.082,.047),float3(1.7,.793,.215),max(.316f*light,dusk));
        } else if (staircase && distance(p.xz,country ? countryLantern(p).xz:float2(382.116,-5132.551))<.299f)
            emit=float3(8.1,3.21,.71)*(1.+.09*sin(4.18*f.clock.x));
    } else if (k==11) {
        float3 r=reflect(-v,n);
        emit=mix(float3(.023,.069,.085),island ? islandSky(r,f):mountainSky(r,f),smoothstep(-.1,.52,r.y))*.42;
    } else {
        base*=max(.25,1.+variation*.69);
    }
    float wrapped=saturate(dot(s,n)*.79+.21);
    float slope=1.f-wrapped;
    float vis=shade(sunDepth,f.sunView*float4(p+n*(.012+.02*slope),1),.000064+.00005*slope);
    if (d<60) {
        float near=kartVisibility(closeDepth,f.closeView*float4(p+n*.0014,1),.000013+.000021*slope,
                                   f.temporal.y*2.39996f);
        vis=min(vis,near);
    }
    vis*=1.-saturate(f.weather.w*1.05+.15*f.weather.x);
    float3 ambient=mix(float3(.219,.148,.099),float3(.244,.326,.435),saturate(.54+n.y*.54));
    float3 sun=float3(1.30,1.09,.83)*vis*wrapped;
    if (texas) {
        float east=smoothstep(24400.f,33400.f,p.x);
        float wall=(1.f-smoothstep(-32400.f,-30700.f,p.x));
        float low=1.f-smoothstep(-144.f,110.f,p.y);
        float shade=max(wall*low,east*(1.f-smoothstep(-225.f,-86.f,p.y))*.39f);
        shade*=1.f-smoothstep(.3f,.66f,s.y);
        sun*=1.f-.83f*shade;
        ambient=mix(float3(.188,.117,.108),float3(.204,.296,.453),saturate(.56f+.5f*n.y));
        sun*=float3(1.045,.992,.964);
    }
    if (staircase) {
        if (!ridgeTerrain && k!=46 && d>18.f && !(country && k==18 && p.z< -33000.f)) {
            float2 st=country ? countryUV(p):.5f+p.xz/(ridgeStyle==-21.f ? float2(16384.f):float2(57344.f,32768.f));
            float4 local=flanks.sample(clampLinear,st);
            if (country && k!=18) local=countrySheet(p,local,summit);
            plateauSun=mix(1.f,mix(.08f,1.f,mix(local.a,local.b,smoothstep(.22f,.418f,s.y))),
                           smoothstep(21.f,93.f,d));
        }
        float up=saturate(.463f+.54f*n.y);
        ambient=mix(float3(.307,.147,.105),float3(.216,.311,.511),up);
        float gorge=1.f-smoothstep(-155.f,51.f,p.y);
        ambient+=float3(.059,.018,.015)*gorge*(1.f-up);
        float early=earlyMorning(f);
        sun*=float3(1.163,1.056,.951)*plateauSun*(1.f-.972f*early);
        if (country) {
            float river=smoothstep(6110.f,9210.f,p.z);
            ambient=mix(float3(.171,.094,.081),float3(.176,.267,.426),up);
            ambient*=mix(float3(1.f),float3(.701,.761,.84),river);
            if (k==18 && p.z< -33000.f) {
                // The arch receives light above its own cast shadow.
                ambient*=.89f+.16f*n.y;
            }
            sun*=float3(.947,.977,1.029);
        }
        ambient*=mix(float3(1.f),float3(.081,.165,.445),early);
        if ((ridgeStyle==-22.f || country) && (early>0.f || f.clock.y==2.f)) {
            float3 delta=(country ? countryLantern(p):float3(382.116,-56.779,-5132.551))-p;
            float r2=dot(delta,delta);
            if (r2<38.f) {
                float lamp=max(.14f,dot(n,delta)*rsqrt(.03f+r2));
                float glow=(1.f-smoothstep(1.f,38.f,r2))*lamp/(1.f+r2);
                emit+=base*float3(2.89,1.08,.315)*glow*max(early,float(f.clock.y==2.f));
            }
        }
    }
    if (passage || sierra) {
        if (!ridgeTerrain && k!=7 && k!=27 && d>20.f) {
            float2 st=.5f+p.xz/16384.f;
            float4 cut=flanks.sample(clampLinear,st);
            plateauSun=mix(1.f,mix(.114f,1.f,mix(cut.a,cut.b,smoothstep(.22f,.411f,s.y))),
                smoothstep(28.f,103.f,d)*(1.f-smoothstep(.456f,.5f,max(abs(st.x-.5f),abs(st.y-.5f)))));
        }
        ambient=mix(float3(.145,.15,.102),float3(.212,.328,.481),saturate(.56f+.5f*n.y));
        if (sierra) {
            ambient+=float3(.062,.033,.017)*(1.f-.86f*n.y);
            if (ridgeStyle==-27.f) ambient+=float3(.041,.038,.031);
            ambient+=float3(.002,.018,.034)*(1.f-plateauSun);
        }
        sun*=float3(1.052,1.024,.974)*plateauSun;
    } else if (california) {
        float grove=float(ridgeStyle==-17.f);
        ambient=mix(float3(.181,.127,.091),float3(.221,.318,.463),saturate(.56f+.5f*n.y));
        ambient+=float3(.019,.036,.016)*grove;
        sun*=float3(1.063,1.023,.932)*plateauSun;
    }
    if (arizona) {
        float gulf=ridgeStyle==-16.f ? 1.f-smoothstep(-1400.f,9.f,p.y) : 0.f;
        ambient=mix(float3(.18,.119,.121),float3(.217,.306,.458),saturate(.55f+.51f*n.y));
        sun*=float3(1.107,1.013,.941)*(1.f-.21f*gulf);
        if (ridgeTerrain) {
            // A partly shaded wall picks up cool skylight and warm bounce
            // from across the valley. Keep detail in the purple shadows.
            ambient*=mix(float3(.76,.89,1.06),float3(.77,.85,.97),plateauSun);
            ambient+=float3(.008,.016,.048)*gulf;
            sun*=plateauSun;
        }
    }
    float3 c=base*(ambient*ao+sun)+emit;
    if (!ridgeTerrain && ridgeStyle==-19.f && f.clock.y==2.f && k!=43) {
        // Point Sur, survey metres. Light the gallery floor and the inside
        // of the rail. The roof and the masonry under the deck stay dark.
        float3 lamp=float3(-387.5,86.45,4515.2)-p;
        float r2=dot(lamp,lamp);
        if (r2<16.f && lamp.y<1.52f && lamp.y>-1.23f) {
            float spill=saturate(dot(n,lamp)*rsqrt(max(.04f,r2)));
            float pool=(1.f-smoothstep(5.f,16.f,r2))*spill;
            c+=float3(2.61f,.836f,.142f)*pool*(.97f+.43f*base.r);
        }
    }
    if (ridgeStyle==-9.f && (k==0 || k==12 || k==18 || k==19 || k==30)) {
        // The recess below each lip receives reflected light from the
        // opposite bank. Keep the wet vegetation in shade inside it.
        float3 local=p-(p.x<-620.f ? float3(-769,-116.675,295):float3(-503,-107.955,-134));
        float width=p.x<-620.f ? 1.f:.61f;
        float bowl=1.f-smoothstep(18.f,55.f,length(local.xz)/width);
        float recess=bowl*(1.f-smoothstep(8.f,97.f,local.y/width));
        if (k!=30) c*=1.f-.665f*recess;
        float shelf=1.f-smoothstep(42.f,76.f,length(local.xz));
        if (k==18 && shelf>.001f) {
            // The protruding stones receive the same reflected light as
            // the gorge wall. Do not leave a black silhouette against it.
            float2 plane=float2(dot(p.xz,float2(.728f,.686f)),p.y);
            float3 grit=stone.sample(basaltGrain,plane*.641f).rgb;
            float3 seam=stone.sample(basaltGrain,plane*float2(.151f,.482f)+grit.rg*.056f).rgb;
            float spore=saturate(1.58f*(seam.g-.35f)+.54f*grit.b+.31f*n.y);
            float3 glint=mix(float3(.009,.01,.012),float3(.026,.031,.027),spore);
            c+=glint*shelf*(.77f+.52f*recess)*(.61f+.797f*grit.r);
        }
        if (k==30) {
            // A slice of sky and blue-green spray remain visible in
            // the dark undercut. Light the relief there, without lifting
            // the black level of the frame or the rest of the forest.
            float2 cut=float2(uv.x,p.y);
            float4 face=stone.sample(basaltGrain,cut*float2(.123f,.334f));
            float4 rim=stone.sample(basaltGrain,cut*.712f+.084f*face.gb);
            float lift=saturate(.514f*face.g+.742f*rim.r+.444f*(grain.r-.478f));
            float stratified=saturate(.368f+.795f*lift+.677f*(face.b-.584f)+.136f*n.y);
            float3 bounce=mix(float3(.0071,.0082,.0098),float3(.026,.032,.039),stratified);
            float edge=smoothstep(6.f,28.f,abs(uv.x));
            bounce*=mix(float3(.878,1.,1.04),float3(.89,.983,.723),edge);
            c+=bounce*(.526f+.562f*recess)*(.939f+.199f*rim.b);
        }
    }
    if (island && (k==7 || k==27) && p.y < -301.f)
        c=seaFromAbove(p,v,s,d,f.clock.x,c,stone);
    if (ridgeStyle==-17.f) c+=redwoodMist(-v,d,f,sunDepth);
    if (!passage && !sierra && california && (k==7 || k==27)) c=pacificWater(c,p,v,s,d,f.clock.x,stone,ridgeStyle);
    if (k==27 && !passage) c=california ? pacificBreakers(p,c,uv.x,f.clock.x,d,stone,ridgeStyle)
                             :coastalLight(p,uv.x,grain,f.clock.x,d,c,stone);
    if (passage && k==50 && !mirror && d<48.f && n.y>.85f) c*=raceContact(p*f.race.y,cars);
    if (!mirror && (d<55.f || (staircase && road && d<560.f)) && (road || k==13 || k==6 || (island && k==31))) {
        if (f.race.z>0) c*=raceContact(p*f.race.y,cars);
        else if (f.kart.w>0) {
            float3 diff=p-f.kart.xyz;
            float2 car=float2(dot(diff,f.model[0].xyz),dot(diff,f.model[2].xyz));
            c*=1.-.59*exp2(-12.*car.x*car.x-6.*car.y*car.y-12.*diff.y*diff.y);
        }
        float2 xy=(p.xz-floor(f.kart.xz*32.)/32.)/32.+.5;
        c*=1.f-.28f*tracks.sample(clampLinear,xy).r*(1.-smoothstep(.39,.5,max(abs(xy.x-.5),abs(xy.y-.5))));
    }
    if (k!=7 && k!=32 && (k<26 || k>28) && !((california || staircase) && (k==42 || k==43))) c=exposureSurface(c,p,n,v,f,stone,road?1.f:0.f);
    return half4(half3(max(0.f,ridgeAir(c,d,-v,f,ridgeStyle))),1.h);
}
