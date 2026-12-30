#pragma once
// Streamed formations have half UVs and 16-bit local indices. Their instance
// transforms are already in terrain metres, as are the drive and its camera.
struct VisitVertex {
    packed_float3 p;
    char4 normal;
    uchar4 pigment;
    half2 uv;
    ushort kind, actor;
};
static_assert(sizeof(VisitVertex)==28, "Unexpected formation vertex stride");
static float3 visitPos(float3 p,RaceObject t) {
    float4 q=float4(p,1);
    return float3(dot(q,t.a),dot(q,t.b),dot(q,t.c));
}
vertex Out visitRock(uint id [[vertex_id]], uint key [[instance_id]],
                     const device VisitVertex* vertices [[buffer(0)]], constant Frame& f [[buffer(1)]],
                     const device RaceObject* objects [[buffer(3)]]) {
    VisitVertex raw=vertices[id];
    RaceObject t=objects[key];
    float3 local=raw.p, p=visitPos(local,t), a=t.a.xyz,b=t.b.xyz,c=t.c.xyz;
    float3 n=float3(raw.normal.xyz);
    n=normalize(float3(dot(cross(b,c),n),dot(cross(c,a),n),dot(cross(a,b),n))*sign(dot(cross(b,c),a))+1e-10);
    float4 ink=float4(raw.pigment)/255.f;
    uint k=raw.kind;
    if (k==4 || k==7) ink.rgb*=t.extra.rgb;
    if (k==4 && ink.a>.89) k=8;
    if (k==5 && abs(ink.a-.466)<.012) { k=9; ink.rgb=1; }
    if (k!=1 && k!=2) ink.rgb=pow(max(ink.rgb,0.f),float3(2.18));
    return {f.viewProjection*float4(p,1),p,n,ink.rgb,local,float(k),float2(raw.uv),ink.a,float2(1)};
}
vertex Canopy visitDepth(uint id [[vertex_id]],uint key [[instance_id]],
                         const device VisitVertex* vertices [[buffer(0)]], constant Frame& f [[buffer(1)]],
                         const device RaceObject* objects [[buffer(3)]]) {
    VisitVertex raw=vertices[id];
    float3 p=visitPos(float3(raw.p),objects[key]);
    return {f.sunView*float4(p,1),float2(raw.uv),(raw.kind==4 && raw.pigment.w>=227)?8.f:0.f};
}

// Reconstruct the two independent path rasters, in metres. Alpha is a signed
// distance from the road centre sampled on the original one-metre survey.
static float visitGap(float2 metres,texture2d<float> way) {
    float2 q=metres-.5, s=fract(q);
    int2 low=int2(floor(q)), hi=int2(way.get_width()/2)-1;
    float a=way.read(uint2(2*clamp(low,int2(0),hi))).a;
    float b=way.read(uint2(2*clamp(low+int2(1,0),int2(0),hi))).a;
    float c=way.read(uint2(2*clamp(low+int2(0,1),int2(0),hi))).a;
    float d=way.read(uint2(2*clamp(low+1,int2(0),hi))).a;
    return abs(mix(mix(a,b,s.x),mix(c,d,s.x),s.y)*255.-128.)/16.;
}
fragment half4 visitFragment(Out i [[stage_in]], constant Frame& f [[buffer(1)]],
                            constant float4& extent [[buffer(6)]],
                            depth2d<float> shadows [[texture(0)]], depth2d<float> contact [[texture(1)]],
                            texture2d<float> stone [[texture(2)]], texture2d<float> loom [[texture(3)]],
                            texture2d<float> leaves [[texture(4)]],texture2d<float> field [[texture(7)]],
                            texture2d<float> slopeMap [[texture(9)]], texture2d<float> tracks [[texture(10)]],
                            texture2d<float> cedar [[texture(11)]], texture2d<float> way [[texture(13)]],
                            texture2d<float> trail [[texture(14)]], texture2d<float> regionRoad [[texture(15)]],
                            constant SurveySpace& region [[buffer(8)]]) {
    if (f.clock.w>.5 && (i.kind==0. || (i.kind==1. && surveyInside(i.p.xz,extent.xy,extent.zz)<-.10))) discard_fragment();
    if ((i.kind==8.f || i.kind==10.f) && i.road>.2f && betweenEyeAndKart(f,f.eye.xyz-i.p)) discard_fragment();
    float3 v=normalize(f.eye.xyz-i.p), n=normalize(i.n+1e-8), sun=f.sun.xyz;
    if (dot(n,v)<0.) n=-n;
    float slope=1.-saturate(dot(n,sun));
    float vis=shade(shadows,f.sunView*float4(i.p+n*(.010+.018*slope),1),.000069+.000079*slope);
    vis=min(vis,kartVisibility(contact,f.closeView*float4(i.p+n*.0014,1),.000013+.000021*slope,f.temporal.y*2.39996f));
    vis *= 1.-saturate(f.weather.w*1.05+.15*f.weather.x);
    float coverage = 1.f;
    float3 lit=raceRadiance(i,n,v,f,vis,stone,loom,leaves,cedar,slopeMap,field,coverage);
    if (coverage <= .001f) discard_fragment();
    if (i.kind==1.) {
        float2 p=i.p.xz, q=p-extent.xy, t=p/extent.w+.5;
        float4 wayInk=way.sample(clampLinear,q/extent.z);
        if (any(q<0.)||any(q>=extent.z)) wayInk=0.;
        float dist=trail.sample(clampLinear,t).r*2.55;
        if (any(t<0.)||any(t>1.)) dist=3.;
        bool forest=f.race.x==2., valley=f.race.x==3.;
        float broad=stone.sample(repeatLinear,p*.064).r, fleck=stone.sample(repeatLinear,p*.66).g;
        float grit=stone.sample(repeatLinear,p*1.91).a, type=255.*wayInk.g;
        float w=valley?1.085:(forest?.66:.415), fz=valley?.043:.122;
        float edge=dist+fz*(2.*broad+fleck+grit-1.93);
        float strength=1.-smoothstep(w-fz,w+fz,edge);
        float3 foot=forest?float3(.23,.132,.078):(valley?float3(.118,.121,.127):float3(.565,.326,.173));
        float sand=max(.41f,.99f+.46f*(broad-.5f)+.79f*(fleck-.49f)+.57f*(grit-.44f));
        float coverage=smoothstep(.10,.90,wayInk.r+(grit-.48)*.19)*.91;
        float3 lay=(forest||valley)?float3(.22,.147,.087):float3(.47,.284,.137);
        float gap=visitGap(q,way);
        if (f.clock.w>.5) {
            float2 uv=(p-region.center.xy)/512.+.50048828125;
            float4 ink=regionRoad.sample(clampLinear,uv)*255.;
            float2 nearest=round(regionRoad.read(uint2(clamp(uv*1024.,0.,1023.))).rg*255.);
            float cls=float(uint(nearest.g)&7u);
            float g=abs(32.*(ink.r-128.)+(ink.g-cls)*.125)/384.;
            float d=abs(32.*(nearest.r-128.)+(nearest.g-cls)*.125)/384.;
            if (abs(g-d)>.46) g=d;
            float blend=region.panorama.w>.5?1.-smoothstep(-2.,16.,insetBorder(p,region)):0.;
            float2 delta=abs(p-region.center.xy);
            blend=max(blend,(1.-smoothstep(.1,24.,surveyInside(p,extent.xy,extent.zz)))*(1.-smoothstep(180.,236.,max(delta.x,delta.y))));
            float width=cls>5.49?3.64:cls>4.49?2.85:cls==2.?1.2192:2.35;
            coverage=mix(coverage,step(1.5,cls)*(1.-smoothstep(width-.14,width+.14,g)),blend);
            strength=mix(strength,1.-smoothstep(.63,.97,ink.a*.125+.237*(grit-.5)),blend);
            gap=mix(gap,g,blend);
            if (blend>.48) type=cls>5.49?255.:cls>4.49?230.:207.;
        }
        float aa=min(.15f,fwidth(gap)*.5);
        if (type>200.) {
            lay=((valley||forest)?float3(.086,.091,.099):float3(.105,.091,.089))*(.77+broad*.15+fleck*.17+(grit-.46)*.29);
            if (type<216.) lay=mix(float3(.33,.202,.099),float3(.48,.32,.19),grit)*(.69+.57*fleck);
            if (type>242.) {
                float yellow=valley?0.:1.-smoothstep(.045-aa,.061+aa,abs(gap-.137));
                float white=1.-smoothstep(.045-aa,.06+aa,abs(gap-3.26));
                float wear=(.27+.61*fleck+.12*grit)*(1.-smoothstep(.04,.44,aa));
                lay=mix(mix(lay,float3(.83,.476,.075),yellow*wear),float3(.757,.734,.678),white*wear);
            }
            coverage=smoothstep(.08,.96,wayInk.r+(grit-.48)*.23);
        } else {
            if (type>160.) lay=float3(.128,.129,.135);
            else if (type>97.) lay=float3(.31,.18,.093);
            lay*=sand;
        }
        Probe probe=readProbe(i.p,f,field);
        float3 light=(float3(.215,.261,.404)*(.45+.55*probe.sky)+probe.bounce+.052+
                      float3(2.33,1.82,1.19)*vis*saturate(dot(n,sun)))*(.57+.43*i.feather.x);
        lit=mix(lit,raceHaze(light*foot*sand,i.p,f),strength);
        lit=mix(lit,raceHaze(light*lay,i.p,f),coverage);
        lit=mix(lit,raceHaze(float3(.043,.141,.162)*(.91+.32*fleck),i.p,f),smoothstep(.09,.56,wayInk.b)*(1.-coverage));
        lit=landTracks(lit,i,f,tracks);
    }
    if (i.kind < 10.) lit=exposureSurface(lit,i.p,n,v,f,stone,i.kind == 1. ? 1.f : 0.f);
    return half4(half3(max(lit,0.f)),1.h);
}

// The finder meshes include their own ring UVs and particle cards. Keep the
// original phase, gold/teal request colours and 0.86 second burst envelope.
struct VisitProp { float4x4 transform; float4 info; };
vertex Out visitItem(uint id [[vertex_id]],const device RaceVertex *vertices [[buffer(0)]],
                     constant Frame& f [[buffer(1)]],constant VisitProp& prop [[buffer(6)]]) {
    RaceVertex raw=vertices[id];
    float4 ink=float4(raw.pigment)/255.f;
    float3 q=raw.position;
    float2 uv=raw.uv;
    float4 info=prop.info;
    float3 p=(prop.transform*float4(q,1)).xyz;
    if (raw.kind==15) {
        if (ink.r<.4) {
            q.y=0.; q.xz*=info.w*(1.+.034*sin(info.x*3.2));
            p=(prop.transform*float4(q,1)).xyz;
        } else {
            bool burst=info.z>.5;
            float step=burst?info.x/.86:fract(.68*info.x+uv.y);
            float radius=burst?(1.-(1.-step)*(1.-step))*(.61+uv.y*.66):info.w*(.56+.17*step);
            float y=burst?sin(step*2.82)*(1.1+.63*uv.y)-.32*step:step*1.08+.05;
            float3 centre=float3(cos(uv.x)*radius,y,sin(uv.x)*radius);
            float3 side=normalize(float3(f.viewProjection[0].x,f.viewProjection[1].x,f.viewProjection[2].x));
            float3 up=normalize(float3(f.viewProjection[0].y,f.viewProjection[1].y,f.viewProjection[2].y));
            ink.a=sin(step*3.14159265);
            p=(prop.transform*float4(centre,1)).xyz+(side*q.x+up*q.y)*ink.a;
        }
    }
    float3 n=normalize((prop.transform*float4(float3(raw.normal.xyz),0)).xyz+1e-9);
    return {f.viewProjection*float4(p,1),p,n,ink.rgb,q,float(raw.kind),uv,ink.a,info.yz};
}
fragment half4 visitMarker(Out i [[stage_in]]) {
    bool bonus=i.feather.x>.5;
    float3 gold=bonus?float3(.031,1.,.76):float3(1.,.385,.029);
    float3 white=bonus?float3(.811,1.,.98):float3(1.,.941,.596);
    if (i.tint.r<.4) {
        float r=i.uv.y;
        float core=smoothstep(.871,.919,r)*(1.-smoothstep(.946,.983,r));
        float dots=step(.24,fract(i.uv.x*9.55))*smoothstep(.767,.807,r)*(1.-smoothstep(.815,.854,r));
        float glow=.06+.36*pow(r,3.f)+.34*dots+.68*core;
        return half4(half3(mix(gold,white,saturate(core+dots*.4))*1.91),half(saturate(glow)*(1.-smoothstep(.975,1.,r))));
    }
    return half4(half3(mix(gold,white,i.tint.g)*2.8),half(saturate(i.road)));
}
fragment half4 visitTreasure(Out i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> loom [[texture(3)]]) {
    float3 n=normalize(i.n),v=normalize(f.eye.xyz-i.p);
    if (dot(n,v)<0.) n=-n;
    float3 pigment=pow(max(i.tint,0.f),float3(2.18));
    float grain=loom.sample(repeatLinear,i.uv*2.5).r;
    float3 lit=pigment*(float3(.64,.67,.72)+float3(1.91,1.59,1.14)*saturate(.1+dot(f.sun.xyz,n)));
    lit*=.95+.095*grain;
    lit+=pow(1.-saturate(dot(n,v)),3.f)*float3(.28,.151,.055);
    return half4(half3(lit),1.h);
}
