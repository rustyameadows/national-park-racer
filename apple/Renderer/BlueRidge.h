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
static inline float3 ridgePoint(uint id,int4 tile,int4 shape,const device ushort* field,constant Frame& f,
                                thread int2& ij,thread uint& pixel) {
    int2 uv=int2(id%33,id/33);
    int2 xz=tile.xy+uv*tile.z;
    ij=(xz-shape.xy)/tile.w;
    pixel=ridgePixel(field,ij,shape,tile.w);
    float h=float(int(pixel&65535)-32768)*.0625f;
    if (tile.z<(tile.w==32 ? 128:32)) {
        // Odd vertices slide onto the two incident parent endpoints. The
        // diagonal agrees with the chassis sampler when both axes are odd.
        int2 offset=(uv & 1)*int2(1,-1)*(tile.z/tile.w);
        float2 d=abs(float2(xz)-f.eye.xz);
        float dist=max(d.x,d.y)/float(tile.z);
        if (dist>93.f && any(offset!=0)) {
            float parent=.5f*(ridgeY(field,ij+offset,shape,tile.w)+ridgeY(field,ij-offset,shape,tile.w));
            h=mix(h,parent,smoothstep(93.f,118.f,dist));
        }
    }
    return float3(float(xz.x),h,float(xz.y));
}
vertex RidgeOut ridgeHeight(uint id [[vertex_id]],uint group [[instance_id]],const device ushort* field [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],constant int4* tiles [[buffer(2)]],constant int4& shape [[buffer(3)]]) {
    int4 t=tiles[group];
    int2 ij; uint pixel;
    float3 p=ridgePoint(id,t,shape,field,f,ij,pixel);
    int w=t.w, k=max(1,t.z/t.w);
    int2 x=int2(k,0),z=x.yx;
    float dx=ridgeY(field,ij-x,shape,w)-ridgeY(field,ij+x,shape,w);
    float dz=ridgeY(field,ij-z,shape,w)-ridgeY(field,ij+z,shape,w);
    uint tag=pixel>>24;
    half trees=half((pixel>>21)&7)/7.h;
    half shade=w==32 ? 0.h:half((pixel>>16)&31)/31.h;
    return {landscapeClip(f,p),p,half3(normalize(float3(dx,2*t.z,dz))),half3(trees,half(tag==4),half(tag==80)),
        p.xz,shade,half(tag==70),13};
}
vertex float4 ridgeHeightDepth(uint id [[vertex_id]],uint group [[instance_id]],const device ushort* field [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],constant int4* tiles [[buffer(2)]],constant int4& shape [[buffer(3)]]) {
    int2 ij; uint pixel;
    return f.sunView*float4(ridgePoint(id,tiles[group],shape,field,f,ij,pixel),1);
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
vertex RidgeOut ridgeModel(uint id [[vertex_id]],uint index [[instance_id]],const device RidgeVertex* vertices [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],const device RidgeObject* objects [[buffer(2)]]) {
    RidgeVertex m=vertices[id];
    RidgeObject o=objects[index];
    float3 p=ridgeWorld(o,m.kind.x==25 ? turnMill(float3(m.p),f):float3(m.p));
    float3x3 axes=transpose(float3x3(o.a.xyz,o.b.xyz,o.c.xyz));
    float3 sizes=float3(dot(axes[0],axes[0]),dot(axes[1],axes[1]),dot(axes[2],axes[2]));
    float3 normal=m.kind.x==25 ? turnMill(float3(m.n.xyz),f):float3(m.n.xyz);
    float3 n=normalize(axes*(normal/max(sizes,.000001f))+1e-9f);
    half3 tint=half3(m.color.rgb)*(half3(o.tint.xyz)/255.h);
    if (m.kind.x==1 && m.color.r<180) tint=half3(m.color.rgb)/255.h;
    return {landscapeClip(f,p),p,half3(n),tint,float2(m.uv),half(o.tint.w),half(m.color.a)/255.h,uint(m.kind.x)};
}
vertex float4 ridgeModelDepth(uint id [[vertex_id]],uint index [[instance_id]],const device RidgeVertex* vertices [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],const device RidgeObject* objects [[buffer(2)]]) {
    RidgeVertex m=vertices[id];
    return f.sunView*float4(ridgeWorld(objects[index],m.kind.x==25 ? turnMill(float3(m.p),f):float3(m.p)),1);
}
static float3 mountainSky(float3 d,constant Frame& f) {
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

static float3 ridgeAir(float3 c,float distance,float3 direction,constant Frame& f) {
    float light=pow(saturate(dot(direction,f.sun.xyz)),5.f);
    float3 blue=mix(float3(.086,.197,.436),float3(.427,.495,.652),light);
    float3 vapor=mix(float3(.78,.909,1.06),float3(1.27,1.11,.856),light);
    float density=1.f-exp2(-distance*.00062f);
    c=mix(c,blue,density*.85f);
    if (f.race.x == -5.f) {
        float3 ridge=mix(float3(.088,.191,.401),float3(.323,.394,.562),light);
        c=mix(c,ridge,smoothstep(949.f,4321.f,distance)*.71f);
        c=hollows(c,distance,direction,f);
    }
    c=mix(c,vapor,1.f-exp2(-distance*.000064f));
    // The outer edge of the far survey must dissolve into the same
    // horizon as the sky, even from a high point above the mist.
    if (f.race.x == -5.f && distance>14300.f)
        c=mix(c,mountainSky(direction,f),smoothstep(14300.f,24200.f,distance));
    return c;
}
// Most of the scene is opaque. A runtime discard, even an infrequent
// one, forces hidden layers through the fragment shader on tile GPUs.
// Specialize the terrain, the reflection and the few close leaf batches.
constant bool ridgeTerrain [[function_constant(1)]];
constant bool ridgeTrim [[function_constant(2)]];
constant bool ridgeMirror [[function_constant(3)]];
fragment half4 ridgeColor(RidgeOut a [[stage_in]],constant Frame& f [[buffer(1)]],
        constant float4* cars [[buffer(7)]],depth2d<float> sunDepth [[texture(0)]],depth2d<float> closeDepth [[texture(1)]],
        texture2d<float> stone [[texture(2)]],texture2d<float> tracks [[texture(10)]],texture2d<float> wood [[texture(11)]],
        texture2d<float> fabric [[texture(12)]],texture2d<float> lake [[texture(13)]]) {
    float3 p=a.p, toEye=f.eye.xyz-p;
    float d=max(.01f,length(toEye));
    float3 n=normalize(float3(a.normal)+1e-7f),v=toEye/d,s=f.sun.xyz;
    if (dot(n,v)<0) n=-n;
    uint k=ridgeTerrain ? 13u:a.material;
    bool mirror=ridgeMirror;
    if (ridgeMirror && (k==7 || p.y<-.49f)) discard_fragment();
    // A bush is soft cover, so wheel probes can pass through it. Give the
    // attached chase view a short near plane for leaves between eye and kart.
    // Preserve the full silhouettes in shadow maps, reflections and photos.
    if (ridgeTrim && !ridgeTerrain && f.kart.w>0.f && d<5.f && (k==0 || k==12 || k==19)) {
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
    float ao=1.f;
    bool road=(k>=2 && k<=4) || k==16;
    if (k==13) {
        if (ridgeTrim && a.edge>.064h) discard_fragment();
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
        float baked=float(a.seed);
        base*=1.-baked*(.53+.2*smoothstep(42.,108.,d));
        ao=1.-.38*baked;
    } else if (k==2 || k==3 || k==6 || k==16) {
        float a=abs(uv.x);
        float streak=stone.sample(repeatLinear,uv*float2(.184,.032)).g;
        float speck=stone.sample(repeatLinear,q*1.48).r;
        float groove=smoothstep(.06f,.38f,abs(a-(k==3?.66:1.51)));
        base*=max(.28f,(k==2?.86:1.03)+variation*(k==2?.545:.72)+.45*(speck-.44)+.13*(streak-.5));
        if (k==2 || k==3) base*=.91+.09*groove;
        if (k==16) base*=1.15;
        float margin=smoothstep(k==3? .83:2.26,k==3? 2.21:3.72,a);
        float4 fall=fabric.sample(repeatLinear,q*.113);
        float puffs=smoothstep(.26,.66,cloud.g)*margin;
        float litter=saturate((fall.a-.285)*2.35)*saturate(.065+1.31*puffs);
        float3 leaf=mix(float3(.472,.086,.014),float3(.792,.413,.049),fall.b);
        base*=1.-.136*puffs;
        base=mix(base,leaf,litter);
        if (k==2 || k==16) {
            float glow=.5+.5*cos((uv.y-9090.)*.448799f);
            float inBore=float(f.race.x== -5.f)*smoothstep(9081.,9094.,uv.y)*(1.-smoothstep(9267.,9282.,uv.y));
            emit+=inBore*(.23+.81*margin)*glow*glow*float3(.233,.127,.033);
        }
        if (k==2) emit+=float3(.048,.061,.084)*pow(1.f-saturate(dot(n,v)),4.f);
    } else if (k==4 || k==8 || k==1 || k==20 || k==25) {
        float2 st=(k==4 ? uv*float2(.68,2.8) : q*float2(.74,.16));
        float g=wood.sample(repeatLinear,st).r;
        base*=.785+g*.32+grain.r*.2;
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
            base=mix(base,trunk,depth);
        }
        if (k==4) {
            float joint=abs(fract(uv.y*4.f)-.5f);
            float m=1.-smoothstep(.02,.32,fwidth(uv.y));
            base*=1.-.46*m*smoothstep(.426,.49,joint);
        }
    } else if (k==7) {
        float2 drift=float2(.0081f,.0034f)*f.clock.x;
        float2 ripple=(stone.sample(repeatLinear,q*float2(.042,.125)+drift).rg-.5)*.088;
        ripple+=(stone.sample(repeatLinear,q*float2(.123,.361)-drift*1.83).br-.5)*.042;
        ripple*=1.+f.weather.x*1.9;
        n=normalize(float3(ripple.x,1.,ripple.y));
        float3 ray=reflect(-v,n);
        float glint=pow(saturate(dot(ray,s)),112.f);
        float power=.22+.49*pow(1.-saturate(dot(v,n)),3.f);
        float3 hills=mix(float3(.068,.153,.12),mountainSky(ray,f),smoothstep(.022,.231,ray.y));
        if (f.bodyOffset.w== -1.f && f.race.x== -6.f) {
            float4 clip=landscapeClip(f,p);
            float2 st=(clip.xy/max(.001,clip.w))*float2(.5,-.5)+.5;
            float2 distortion=ripple*(.33+.56*smoothstep(.0,.19,v.y));
            float4 image=lake.sample(clampLinear,st+distortion);
            hills=image.rgb+(1.-image.a)*mountainSky(ray,f);
        }
        base=float3(.021,.124,.129)*(.72+.41*grain.b)*(1.-power*.8);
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
            base=mix(base,float3(.069,.101,.022),smoothstep(.39,.79,n.y+variation)*.61);
            base*=.79+.23*saturate(n.y)+.35*(veins-.4);
            // Strata and mineral flecks follow each exposed face. Project
            // from the dominant side so vertical slabs keep their texture.
            if (d<64.f) {
                float2 face=abs(n.x)>abs(n.z) ? p.zy:p.xy;
                face.y+=face.x*.181;
                float4 mineral=stone.sample(repeatLinear,face*float2(.73f,1.48f));
                float4 seam=stone.sample(repeatLinear,face*float2(.173f,1.09f)+.012f*mineral.rr);
                float mixin=.63f*(mineral.g-.46f)+.72f*(seam.b-.49f);
                float moss=smoothstep(.53f,.77f,mineral.b)*smoothstep(.31f,.63f,n.y+variation);
                base*=1.f+mixin*(1.f-smoothstep(23.f,63.f,d));
                base+=moss*float3(.086,.111,.024)*(1.f-smoothstep(14.f,43.f,d));
            }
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
    } else if (k==15) {
        emit=float3(4.,2.36,.82);
    } else if (k==11) {
        float3 r=reflect(-v,n);
        emit=mix(float3(.023,.069,.085),mountainSky(r,f),smoothstep(-.1,.52,r.y))*.42;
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
    float3 c=base*(ambient*ao+sun)+emit;
    if (!mirror && d<55.f && (road || k==13 || k==6)) {
        if (f.race.z>0) c*=raceContact(p*f.race.y,cars);
        else if (f.kart.w>0) {
            float3 diff=p-f.kart.xyz;
            float2 car=float2(dot(diff,f.model[0].xyz),dot(diff,f.model[2].xyz));
            c*=1.-.59*exp2(-12.*car.x*car.x-6.*car.y*car.y-12.*diff.y*diff.y);
        }
        float2 xy=(p.xz-floor(f.kart.xz*32.)/32.)/32.+.5;
        c*=1.f-.28f*tracks.sample(clampLinear,xy).r*(1.-smoothstep(.39,.5,max(abs(xy.x-.5),abs(xy.y-.5))));
    }
    if (k!=7) c=exposureSurface(c,p,n,v,f,stone,road?1.f:0.f);
    return half4(half3(max(0.f,ridgeAir(c,d,-v,f))),1.h);
}
