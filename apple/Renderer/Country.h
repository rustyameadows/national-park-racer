#pragma once
// Survey vertices are scaled by the production patch builder. Plants and
// contact grids arrive in unscaled park metres. Keep the same origin on
// both paths even when entering from the eastern (Skull Rock) district.
struct SurveySpace {
    float4 origin;     // east, altitude, south, inverse scale
    float4 center;     // patch xz, walk visible, Skull visible
    float4 panorama;   // long-road anchor, span, Intersection Rock active
};
static float surveyInside(float2 p, float2 start, float2 size) {
    float2 v=min(p-start,start+size-p);
    return min(v.x,v.y);
}
static float surveyLip(float2 p, constant SurveySpace& s) {
    float home=surveyInside(p,float2(-480,-864),float2(1632));
    float skull=surveyInside(p,float2(9264,1480),float2(1344,1216));
    return max(s.center.z>.5 ? home:-1.f,s.center.w>.5 ? skull:-1.f);
}
static float surveyOutline(float2 p) {
    float2 a=abs(p-float2(768,-64))-100.;
    float2 b=abs(p-float2(833,-344))-float2(262,202);
    float2 c=abs(p-float2(918,-96))-float2(65,112);
    float2 d=abs(p-float2(749,-560))-float2(32,36);
    return min(min(max(a.x,a.y),max(b.x,b.y)),min(max(c.x,c.y),max(d.x,d.y)));
}
static float insetBorder(float2 p,constant SurveySpace& s) {
    float2 delta=abs(p-s.center.xy)-234.;
    return max(surveyOutline(p),max(delta.x,delta.y));
}
static float3 landscapePoint(RaceVertex raw,constant SurveySpace& s,constant Frame& f) {
    float3 q=float3(raw.position)*s.origin.w;
    if (s.panorama.w < 0 && raw.pigment.w==64) {
        // Lower the far relief under the live centre and follow Earth's curvature.
        float2 d=q.xz-s.origin.xz-f.eye.xz;
        float border=s.panorama.w < -1.f ? 40960.-max(abs(q.x),abs(q.z))
                                         : 32768.-max(abs(q.x+4096.),abs(q.z-12288.));
        float cut=1.-smoothstep(671.,1450.,max(abs(d.x),abs(d.y)))*smoothstep(291.,2779.,border);
        q.y-=635.*cut*cut+dot(d,d)/12742000.+.72;
    } else if (s.panorama.w >= 0) {
        q.y-=clamp(surveyLip(q.xz,s),0.f,2.f)*.143;
    }
    return q-s.origin.xyz;
}
// The 64 m paging stride used to move the 1, 4 and 8 m transitions in a
// single frame. Ease onto the parent triangles as the camera approaches
// the rim of the fine grid. All rings use the same diagonal as the index
// buffer. Explicitly mark only that grid, never a tower or the skyline.
static void mesaDetail(thread float3& p, thread float3& normal, uint level, constant Frame& f,
                       constant SurveySpace& s, texture2d<float,access::read> parent) {
    float2 distance = abs(p.xz-f.eye.xz);
    float d=max(distance.x,distance.y);
    float t=level==1 ? smoothstep(58.f,86.f,d):
            level==2 ? smoothstep(358.f,444.f,d):smoothstep(736.f,838.f,d);
    if (t <= 0.f) return;
    float radius=level==1 ? 32.f:64.f;
    float pitch=level==1 ? 4.f:level==2 ? 8.f:16.f;
    float2 r = clamp(round(p.xz+s.origin.xz-s.center.xy)/pitch+radius,0.f,2.f*radius);
    uint2 o = min(uint2(r),uint2(2.f*radius-1.f));
    float2 k = r-float2(o);
    if (level==2) o.y+=65;
    if (level==3) o.y+=194;
    float4 b = parent.read(o+uint2(1,0)), c = parent.read(o+uint2(0,1));
    float4 q = k.x+k.y <= 1.f ? parent.read(o)*(1.f-k.x-k.y)+b*k.x+c*k.y :
                                parent.read(o+1)*(k.x+k.y-1.f)+c*(1.f-k.x)+b*(1.f-k.y);
    p.y = mix(p.y,q.w-s.origin.y,t);
    normal = mix(normal,q.xyz,t);
}
// Recompute the change in slope from the same four neighbours as the
// survey. Utah also grades the shoulder, with a shorter range than relief.
static float mesaShift(float2 d,float2 lens,bool utah,texture2d<float,access::read> delta) {
    float2 r=abs(d), q=abs(d-lens);
    float limit=max(r.x,r.y);
    if (limit<=128.f || limit>=300.f) return 0.f;
    float2 span=delta.read(uint2(d*.25f+128.f)).xy;
    float shift;
    if (utah) {
        float close=1.f-smoothstep(172.f,212.f,max(q.x,q.y));
        shift=span.x-(limit<256.f ? close*span.y:0.f);
    } else {
        float t=smoothstep(172.f,242.f,max(q.x,q.y))-smoothstep(182.f,300.f,limit);
        shift=t*span.x;
    }
    return shift*smoothstep(128.f,144.f,limit);
}
static void mesaSlope(thread float3& p,thread float3& n,constant Frame& f,constant SurveySpace& s,
                      texture2d<float,access::read> delta) {
    float2 d=round(p.xz+s.origin.xz-s.center.xy);
    if (max(abs(d.x),abs(d.y))>304.f) return;
    float2 lens=f.eye.xz+s.origin.xz-s.center.xy;
    bool utah=s.panorama.w == -1.f;
    p.y+=mesaShift(d,lens,utah,delta);
    float2 step=float2(4,0);
    n=normalize(n+float3(mesaShift(d-step,lens,utah,delta)-mesaShift(d+step,lens,utah,delta),0,
                          mesaShift(d-step.yx,lens,utah,delta)-mesaShift(d+step.yx,lens,utah,delta))*(n.y*.125f));
}
// The survey sinks below the panorama at the outside of the 16 m ring.
// Undo its patch-centred falloff and measure from the same eye as the
// skyline. Taper back to the authored rim before the 32 m seam.
static float mesaHorizon(float2 d,float2 lens,constant SurveySpace& s,texture2d<float,access::read> delta) {
    float2 r=abs(d), q=abs(d-lens);
    float a=max(r.x,r.y), b=max(q.x,q.y);
    float2 pos=s.center.xy+d;
    float border=s.panorama.w < -1.f ? 40960.-max(abs(pos.x),abs(pos.y))
                                      : 32768.-max(abs(pos.x+4096.),abs(pos.y-12288.));
    float shift=602.f*(smoothstep(1412.f,2910.f,a)-smoothstep(1412.f,2910.f,b));
    shift*=smoothstep(1600.f,3280.f,border)*(1.f-smoothstep(1776.f,1968.f,a));
    if (a>1024.f && a<1760.f) {
        float t=smoothstep(1000.f,2020.f,b)-smoothstep(1000.f,2020.f,a);
        float mix=t*smoothstep(1024.f,1088.f,a)*(1.f-smoothstep(1648.f,1760.f,a));
        shift+=mix*delta.read(uint2(d*.0625f+128.f)).y;
    }
    return shift;
}
static void mesaRim(thread float3& p,thread float3& n,constant Frame& f,constant SurveySpace& s,
                    texture2d<float,access::read> delta) {
    float2 d=round(p.xz+s.origin.xz-s.center.xy);
    float2 lens=f.eye.xz+s.origin.xz-s.center.xy;
    p.y+=mesaHorizon(d,lens,s,delta);
    float2 step=float2(16,0);
    n=normalize(n+float3(mesaHorizon(d-step,lens,s,delta)-mesaHorizon(d+step,lens,s,delta),0,
                          mesaHorizon(d-step.yx,lens,s,delta)-mesaHorizon(d+step.yx,lens,s,delta))*(n.y*.03125f));
}
vertex Out countryVertex(uint id [[vertex_id]],uint level [[instance_id]],const device RaceVertex *v [[buffer(0)]],
                         constant Frame& f [[buffer(1)]],constant SurveySpace& s [[buffer(8)]],
                         texture2d<float,access::read> delta [[texture(0)]],
                         texture2d<float,access::read> parent [[texture(1)]]) {
    RaceVertex raw=v[id];
    float3 p=landscapePoint(raw,s,f);
    float3 normal=float3(raw.normal.xyz)/127.;
    if (level==2) mesaSlope(p,normal,f,s,delta);
    if (level==4) mesaRim(p,normal,f,s,delta);
    else if (level!=0) mesaDetail(p,normal,level,f,s,parent);
    float4 ink=float4(raw.pigment)/255.;
    return {f.viewProjection*float4(p,1),p,normal,ink.rgb,p+s.origin.xyz,
            33.f,float2(raw.uv),ink.w,float2(raw.normal.w/127.f,0)};
}
vertex RaceCut countryDepth(uint id [[vertex_id]],uint level [[instance_id]],const device RaceVertex *v [[buffer(0)]],
                            constant Frame& f [[buffer(1)]],constant SurveySpace& s [[buffer(8)]],
                            texture2d<float,access::read> delta [[texture(0)]],
                            texture2d<float,access::read> parent [[texture(1)]]) {
    float3 p=landscapePoint(v[id],s,f);
    float3 normal=float3(0,1,0);
    if (level==2) mesaSlope(p,normal,f,s,delta);
    if (level!=0) mesaDetail(p,normal,level,f,s,parent);
    return {f.sunView*float4(p,1),p.xz+s.origin.xz,1,33};
}
static bool surveyLeaf(uint k,float a) {
    return (k==35 && a>.89) || (k==36 && a>.8);
}
fragment void countryCut(RaceCut i [[stage_in]],constant SurveySpace& s [[buffer(8)]],
                         texture2d<float> leaves [[texture(0)]]) {
    if (i.kind==33 && s.panorama.w>=0 && surveyLip(i.uv,s)>2.) discard_fragment();
    if (surveyLeaf(i.kind,i.alpha) && leaves.sample(clampLinear,i.uv).a<.32) discard_fragment();
}
static float3 surveyLight(float3 color,float3 p,float3 n,float3 v,float occ,float transmission,
                          constant Frame& f,depth2d<float> shadow,depth2d<float> contact) {
    float ndl=dot(n,f.sun.xyz);
    float3 offset=p+n*(.011+.017*(1.-saturate(ndl)));
    float vis=shade(shadow,f.sunView*float4(offset,1),.000067+.00008*(1.-saturate(ndl)));
    vis=min(vis,kartVisibility(contact,f.closeView*float4(p+n*.0014,1),.000014+.000022*(1.-saturate(ndl)),f.temporal.y*2.39996f));
    vis*=1.-saturate(f.weather.w*1.05+.15*f.weather.x);
    float soft=saturate(n.y*.5+.5);
    float3 ambient=mix(float3(.333,.203,.127),float3(.278,.344,.476),soft);
    float3 sun=float3(2.01,1.646,1.202)*(saturate(ndl)+transmission*saturate(-ndl)*.61)*vis;
    float3 lit=color*(ambient*occ+sun*mix(occ,1.f,.7));
    lit+=pow(1.-saturate(dot(n,v)),4.f)*.026*soft;
    float3 delta=f.eye.xyz-p;
    float distance=length(delta);
    float w=pow(saturate(dot(-v,f.sun.xyz)),6.f);
    float3 air=mix(float3(.266,.294,.433),float3(.731,.483,.379),w);
    float fade=1.-exp(-.000176*max(0.f,distance-14.f));
    return mix(lit,air,fade*.905);
}
// Two illumination cascades and a 2 m vegetation imprint are packed
// into the blue/alpha channels of the long-distance road survey.
static float3 graniteSlopes(Out i, float3 color, float dist, float3 normal, float4 m, float2 veins, float4 rock,
                            float silhouette, texture2d<float> stone, texture2d<float> scree,
                            thread float3& shatterOut, thread float& shelterOut) {
    float3 p=i.local;
    float4 highPass=stone.sample(repeatLinear,(p.xz+.35*p.y)*.00198);
    float4 blotch=stone.sample(repeatLinear,(p.xz+p.y*float2(.34,.67))*.0127);
    float4 walls=stone.sample(repeatLinear,(p.xz+p.y*float2(.26,-.34))*float2(.0089,.0137)+float2(.27,.17)+.031*blotch.r);
    float4 lean=stone.sample(repeatLinear,(p.xz+.19*p.y)*float2(.071,.067)+walls.r*.082);
    float gullies=saturate(.49+1.22*(blotch.g-.49)+.73*(highPass.g-.46)+.91*(veins.r-.474));
    float farCover=smoothstep(124.,656.,dist);
    float3 canyon=mix(float3(.226,.102,.051),float3(.781,.51,.292),gullies);
    color=mix(color,canyon,farCover*.45);
    float fault=smoothstep(.163,.558,walls.r*.64+.36*lean.g);
    color*=1.+smoothstep(63.,312.,dist)*(.68*(lean.g-.462)+.37*(walls.r-.48)-.15*(1.-fault));
    float strata=saturate(.46+1.61*(highPass.g-.47)+.943*(walls.r-.47)+.462*silhouette);
    float ribs=abs(fract(.042*p.y+.392*walls.g+.23*blotch.r+.842*highPass.g+.116*lean.g)-.5);
    float ledge=smoothstep(.026,.14,1.-normal.y+.059*silhouette)*farCover;
    float wear=mix(.547,1.197,strata)*(1.-.193*(1.-smoothstep(.038,.132,ribs)));
    float3 mineral=mix(float3(.194,.099,.076),float3(.556,.375,.211),strata);
    float cuts=clamp(.57+.093*silhouette+.913*(veins.g-.481)+.617*(walls.g-.528)+.839*(blotch.g-.44),.08,1.);
    color=mix(color,mix(mineral*wear,color*.983,cuts),ledge);
    float divot=smoothstep(.567,.759,lean.r+.51*(blotch.g-.48)+.39*(veins.r-.47)+.27*(highPass.g-.53));
    color*=1.-.577*divot*smoothstep(44.,235.,dist)*(1.-smoothstep(2010.,3716.,dist));
    color*=clamp(1.+.55*silhouette,.47,1.37);
    // In the Colorado Desert the slopes are darker than the sand in the
    // intervening washes. Break up the band with the underlying relief, and
    // keep the same bands on the far slope when a clipmap page changes.
    const float lowerDesert=smoothstep(12000.,22900.,p.x)*(1.-smoothstep(900.,1170.,p.y+1270.));
    {
        const auto slant=length(normal.xz);
        const auto hematite=smoothstep(.114,.471,slant+.23*(walls.g-.48)+.27*(lean.g-.46)+.16*(blotch.r-.488));
        const auto bed=hematite*lowerDesert;
        const auto fans=saturate(.46+1.42*(lean.g-.453)+1.39*(blotch.g-.53)+1.71*(veins.g-.49));
        const auto patina=mix(float3(.057,.034,.027),float3(.287,.173,.107),fans);
        const auto facets=max(.43,.74+1.76*(rock.g-.453)+1.17*(walls.r-.5)+1.34*(lean.r-.49));
        const auto cracks=1.-smoothstep(.013,.11,abs(.622*lean.g+.378*blotch.r-.48+.162*(rock.r-.47)));
        color=mix(color,patina*facets*(1.24-.474*cracks),.939*bed);
        const auto brush=smoothstep(.57,.716,blotch.g+.76*(rock.r-.45)+.51*(veins.r-.42));
        color*=1.-brush*lowerDesert*.39*smoothstep(64.,249.,dist);
    }
    // Broken faces, using an orthographic material study of the same
    // fourteen split rocks we drive over. The normal is in the frame of
    // the exposed slope. Blue stores the fraction of unoccluded light.
    auto shatter=float3(0.);
    auto shelter=0.;
    if(dist>47.){
        const auto rise=smoothstep(.086,.341,length(normal.xz)+.114*(walls.r-.494));
        const auto shoulder=1.-smoothstep(.51,.738,normal.y+.33*(veins.r-.5));
        const auto rim=saturate(1.374*i.feather.x+.634*rise+.166*i.uv.x);
        const auto mineralBed=smoothstep(.186,.678,rise*.64+rim*.438+.266*(veins.g-.51)+.518*(blotch.r-.462));
        const auto range=smoothstep(47.,216.,dist)*(1.-smoothstep(13624.,21173.,dist));
        const auto shelfStrength=saturate(.586+.977*(highPass.g-.42)+1.831*(walls.r-.46)+1.325*(blotch.g-.512));
        const auto cut=range*min(1.,mineralBed+.47*shoulder)*(.123+.528*shelfStrength);
        const auto uvRock=p.xz+p.y*float2(.173,.344)+float2(5.56*walls.r,4.77*walls.b);
        const auto brown=saturate(.721*lowerDesert+.261*rise+.173*(veins.r-.427));
        const auto fine=scree.sample(repeatLinear,uvRock*.0561);
        const auto pieces=scree.sample(repeatLinear,float2(.0211*uvRock.x+.0158*uvRock.y,.0211*uvRock.y-.0158*uvRock.x)+float2(.116,.083));
        const auto broad=scree.sample(repeatLinear,float2(.00612*uvRock.x-.00814*uvRock.y,.00814*uvRock.x+.00612*uvRock.y)+float2(.037,.686));
        const auto plate=mix(mix(fine,pieces,smoothstep(594.,1770.,dist)),broad,smoothstep(2590.,6851.,dist));
        const auto nib=pieces.rg+fine.rg-float2(.988);
        const auto surf=2.024*plate.rg-float2(.995);
        const auto teeth=.56*surf+.418*nib+.293*(broad.rg-float2(.5));
        const auto dark=saturate(.47*plate.b+.19*fine.b+.34*pieces.b);
        const auto ao=smoothstep(.174,.933,dark);
        const auto vein=.676+.39*saturate(.41+.819*(walls.g-.48)+1.33*(lean.b-.506)+.534*(m.r-.433));
        const auto field=mix(float3(.41,.287,.215),float3(.178,.111,.089),brown*.793);
        const auto pink=mix(field,float3(.622,.483,.367),saturate(.218*rim+.425*gullies+.29*pieces.b+.21*(lean.g-.61))*(1.-.741*brown));
        const auto lightness=vein*(.558+.617*ao)*(.628+.576*saturate(.631+1.44*(rock.g-.499)+.956*(veins.g-.47)));
        const auto sheet=mix(color,pink*lightness,cut*.98);
        const auto basin=smoothstep(.25,.67,1.-rise)*smoothstep(.0,.471,1.-rim);
        const auto brush=smoothstep(.437,.692,lean.g+.286*(veins.g-.493)+.198*(blotch.r-.49));
        const auto needles=smoothstep(.58,.816,fine.r+.178*pieces.b+.066*(m.g-.458));
        color=sheet*(1.-range*basin*(.21*brush+.293*needles));
        // Folds of the Cottonwood Mountains are visible from the South sign
        // across three kilometres of level wash. Preserve the light low saddle.
        const auto pinto=lowerDesert*smoothstep(32000.,34250.,p.z)*smoothstep(34800.,35950.,p.x)*
                    (1.-smoothstep(35100.,36800.,p.z))*(1.-smoothstep(37700.,39700.,p.x));
        if(pinto>.0){
            const auto faceFade=pinto*range*smoothstep(.096,.354,length(normal.xz)+.16*(blotch.r-.5));
            const auto folded=float2(dot(p.xz,float2(.727,.663))+.218*p.y,dot(p.xz,float2(.783,-.877))+.566*p.y)+float2(3.69,3.36)*blotch.g;
            const auto rills=stone.sample(repeatLinear,folded*float2(.0074,.0048)+float2(.078,.053)*walls.g);
            const auto second=stone.sample(repeatLinear,folded*float2(.026,.021)+rills.r*.088);
            const auto nick=abs(rills.g+.29*(second.r-.418)-.455);
            const auto tuft=1.-smoothstep(.022,.139,nick);
            const auto ochre=saturate(.51+.887*(highPass.g-.451)+.868*(walls.r-.5)+1.42*(rills.g-.49));
            const auto stripes=mix(float3(.218,.114,.081),float3(.615,.354,.239),ochre);
            const auto crinkle=max(.193,1.114+1.77*(rills.g-.455)+1.543*(second.g-.473)-.794*tuft);
            color=mix(color,color*.424+stripes*crinkle*.372,faceFade*(.143+.445*saturate(.351+1.88*(blotch.g-.413)+.89*(walls.g-.45))));
            shelter+=.162*faceFade*tuft;
        }
        shelter+=.633*cut*(.98-ao);
        shatter=float3(teeth.x,.173*teeth.x+.344*teeth.y,teeth.y)*cut;
    }
    shatterOut=shatter;
    shelterOut=shelter;
    return color;
}

#include "JoshuaRoads.h"

fragment half4 countryFragment(Out i [[stage_in]],constant Frame& f [[buffer(1)]],constant SurveySpace& s [[buffer(8)]],
        depth2d<float> shadow [[texture(0)]],depth2d<float> contact [[texture(1)]],
        texture2d<float> stone [[texture(2)]],texture2d<float> tracks [[texture(10)]],
        texture2d<float> lanes [[texture(15)]],texture2d<float> joints [[texture(16)]],
        texture2d<float> distant [[texture(17)]],texture2d<float> occlusion [[texture(18)]],
        texture2d<float> scree [[texture(19)]]) {
    float2 p=i.local.xz;
    if (surveyLip(p,s)>2.) discard_fragment();
    float3 n=normalize(i.n),v=normalize(f.eye.xyz-i.p);
    float4 sand=stone.sample(repeatLinear,p*.0037);
    float2 ve=stone.sample(repeatLinear,p*.041+.069*sand.g).rg;
    float4 fine=stone.sample(repeatLinear,p*.519);
    float4 grit=stone.sample(repeatLinear,p*2.017);
    float tone=saturate(.51+1.06*(sand.g-.5)+.82*(ve.r-.448)+.426*(fine.g-.49));
    float3 dust=mix(float3(.343,.172,.087),float3(.733,.469,.287),tone);
    float scrub=saturate(.54*i.tint.r+.39*i.tint.g+.54*i.uv.y+.27*(ve.g-.51));
    dust=mix(dust,float3(.228,.221,.071),scrub*.59);
    float2 uvRock=(p+float2(.47,-.63)*i.local.y);
    float ribs=scree.sample(repeatLinear,uvRock*.017).r;
    float3 rock=mix(float3(.276,.174,.139),float3(.852,.596,.42),saturate(tone+.55*(ribs-.5)));
    float shelf=smoothstep(.423,.925,n.y+.36*(ve.g-.49)+.13*(fine.g-.5));
    float3 soil=mix(rock,dust,shelf*(1.-saturate(i.feather.x)*.72));
    soil*=.75+.31*fine.g+.19*grit.a;
    float2 window=p-s.panorama.xy;
    float2 roadUV=(window*.5+.5)/s.panorama.z+.5;
    float2 farInk=distant.sample(clampLinear,roadUV).rg;
    float2 sh=(window*.125+256.5);
    float2 hills=distant.sample(clampLinear,clamp(sh,.5,511.5)/s.panorama.z).ba;
    float range=max(abs(window.x),abs(window.y));
    float dist=length(i.p-f.eye.xyz);
    float2 broad=(float2(0,512)+clamp(window*.03125+256.5,.5,511.5))/s.panorama.z;
    float2 valley=mix(hills,distant.sample(clampLinear,broad).ba,smoothstep(1536.,1992.,range));
    float clarity=1.-smoothstep(6412.,8100.,range);
    float silhouette=2.*(valley.x-.5)*clarity;
    float eclipse=(1.-valley.y)*clarity*smoothstep(16.,117.,dist);
    float2 closeUV=(float2(512,0)+clamp(window*.5+256.5,.5,511.5))/s.panorama.z;
    float2 brush=(distant.sample(clampLinear,closeUV).ba-.502)*(1.-smoothstep(412.,509.,range))*smoothstep(14.,66.,dist);
    float2 uv=(p-s.center.xy)/512.+.50048828125;
    float2 extent=abs(uv-.5);
    float near=1.-smoothstep(.365,.48,max(extent.x,extent.y));
    float4 a=lanes.sample(clampLinear,uv)*255.;
    float2 cell=round(255.*lanes.read(uint2(clamp(uv*1024.,0.,1023.))).rg);
    float k=float(uint(cell.g)&7u);
    float east=(1.-smoothstep(0.,148.,max(abs(p.x-9936.)-672.,abs(p.y-2088.)-608.)))*step(5.5,k);
    float width=k>5.49?3.64+.17*east:k>4.49?2.85:k==2.?1.2192:2.35;
    float raw=abs(32.*(a.r-128.)+(a.g-k)*.125)/384.;
    float nearest=abs(32.*(cell.r-128.)+(cell.g-k)*.125)/384.;
    float gap=abs(raw-nearest)>.46?nearest:raw;
    float3 roads=(1.-joints.sample(clampLinear,uv+.00048828125).rgb)*(255./32.);
    float4 detail=stone.sample(repeatLinear,p*.158+.029*ve.r);
    float3 shatter;
    float shelter;
    soil=graniteSlopes(i,soil,dist,n,sand,ve,detail,silhouette,stone,scree,shatter,shelter);
    soil*=clamp(1.-1.52*brush.x+.559*brush.y,.43,1.34);
    float4 finish=joshuaSurface(i.local,soil,dist,tone,sand,ve,detail,fine,grit,a,
                                  k,width,gap,east,roads,near,farInk,range/s.panorama.z,stone,uv,lanes);
    soil=finish.rgb;
    float lane=finish.a;
    float4 under=occlusion.sample(clampLinear,uv+.00048828125)*near;
    float2 remote=(p-s.center.xy)/1024.+.5009765625;
    float2 reach=abs(remote-.5);
    float imprint=occlusion.sample(clampLinear,remote).a*smoothstep(123.,223.,dist)
                    *(1.-smoothstep(.403,.486,max(reach.x,reach.y)));
    float ao=(.88+.12*tone)*(1.-.57*under.r)*(1.-.48*under.b);
    soil*=(1.-.43*under.r)*(1.-.588*imprint)*(1.-.53*eclipse)*(1.-.38*shelter);
    n=normalize(n+.642*(1.-lane)*(shatter-n*dot(n,shatter)));
    float3 color=surveyLight(soil,i.p,n,v,ao,0.,f,shadow,contact);
    color=exposureSurface(color,i.p,n,v,f,stone,lane);
    return half4(half3(landTracks(color,i,f,tracks)),1.h);
}

static float flagWave(RaceVertex raw,RaceObject a,constant Frame& f,thread float3& offset) {
    float2 q=float2(raw.uv);
    float phase=dot(a.a.ww+float2(a.c.w,raw.position.x),float2(.232,.737));
    float wave=f.clock.x*3.642+phase+q.x*3.371+q.y*4.587;
    float arc=sin(wave)+.393*sin(1.83*wave-.51);
    float loose=q.y*q.y*(.729+.271*q.y);
    offset=float3(.043*arc,.071*abs(arc),.197*arc+.061*sin(phase-f.clock.x*2.31))*loose;
    return cos(wave)*loose;
}
static float3 treePosition(RaceVertex raw,RaceObject a,constant Frame& f,constant SurveySpace& s) {
    float3 p=raw.position;
    float alpha=raw.pigment.a/255.f;
    if (raw.kind==59 && s.panorama.w < -1.f && alpha>.635 && alpha<.659) {
        float3 flutter;
        flagWave(raw,a,f,flutter);
        p+=flutter;
    }
    if ((raw.kind==35 || raw.kind==36 || raw.kind==37) && alpha>.223) {
        float phase=dot(float2(a.a.w,a.c.w),float2(.31,-.105))+f.clock.x*1.93;
        p+=float3(.57,.037,.46)*((sin(phase)+.429*sin(phase*1.74+p.z*1.28))*.024*clamp(p.y,0.f,7.f));
    }
    if (raw.kind==56 && alpha>.62 && alpha<.65) {
        float t=raw.uv.x,wave=t*9.43-f.clock.x*3.19+raw.uv.y*1.23;
        p.z+=t*(.196*sin(wave)+.054*sin(wave*1.74+1.149*raw.uv.y+f.clock.x*.494));
        p.y+=t*(.067*cos(wave+.47)-.247);
    }
    float3 root=float3(a.a.w,a.b.w,a.c.w)-s.origin.xyz;
    if (s.panorama.w<0.f && a.extra.w!=0.f) {
        float2 lens=abs(root.xz-f.eye.xz);
        float d=max(lens.x,lens.y);
        float2 delta=abs(float2(a.a.w,a.c.w)-s.center.xy);
        float r=s.panorama.w < -1.f ? 0.f:max(delta.x,delta.y);
        float t=r<128.f ? smoothstep(58.f,86.f,d) :
                r<300.f ? smoothstep(172.f,212.f,d) : smoothstep(358.f,444.f,d);
        root.y+=a.extra.w*t;
    }
    return root+float3(dot(a.a.xyz,p),dot(a.b.xyz,p),dot(a.c.xyz,p));
}
// In desert districts the spare two tint channels carry the range of this mesh.
// Evaluate it every frame, independent of the CPU's instance rebuilds.
// The two shapes carry complementary opacities in their shared band.
static float2 mesaCoverage(RaceObject t,constant Frame& f,constant SurveySpace& s) {
    float2 limits=t.extra.yz;
    float d=length(float2(t.a.w,t.c.w)-s.origin.xz-f.eye.xz);
    float2 width=clamp(limits*.14f,1.5f,10.f);
    float2 phase=smoothstep(limits-width,limits+width,float2(d));
    return float2(phase.y,limits.x>0.f ? phase.x:1.f);
}
vertex Out standVertex(uint id [[vertex_id]],uint key [[instance_id]],const device RaceVertex *v [[buffer(0)]],
                       constant Frame& f [[buffer(1)]],const device RaceObject *poses [[buffer(3)]],
                       constant SurveySpace& s [[buffer(8)]]) {
    RaceVertex raw=v[id];
    RaceObject t=poses[key];
    float3 p=treePosition(raw,t,f,s);
    float3 a=t.a.xyz,b=t.b.xyz,c=t.c.xyz,n=float3(raw.normal.xyz);
    if (raw.kind==59 && s.panorama.w < -1.f && raw.pigment.a>=162 && raw.pigment.a<=168) {
        float3 flutter;
        n+=float3(-.147,.431,.08)*127.f*flagWave(raw,t,f,flutter);
    }
    n=normalize(float3(dot(cross(b,c),n),dot(cross(c,a),n),dot(cross(a,b),n))+1e-10);
    float4 ink=float4(raw.pigment)/255.;
    bool mesa = s.panorama.w<0;
    float3 tint = mesa ? float3(t.extra.x,.22f+.78f*t.extra.x,.28f+.72f*t.extra.x):t.extra.rgb;
    if (raw.kind==35 || raw.kind==36 || raw.kind==37 || raw.kind==38 || raw.kind==39 || raw.kind==57) ink.rgb*=tint;
    if (mesa && (raw.kind==41 || raw.kind==58)) ink.rgb*=tint;
    float2 coverage=mesa ? mesaCoverage(t,f,s):t.extra.xw;
    float4 clip=mesa && coverage.x>=coverage.y ? float4(0,0,-1,1):f.viewProjection*float4(p,1);
    return {clip,p,n,ink.rgb,float3(raw.position),float(raw.kind),float2(raw.uv),ink.a,coverage};
}
vertex RaceCut standDepth(uint id [[vertex_id]],uint key [[instance_id]],const device RaceVertex *v [[buffer(0)]],
                          constant Frame& f [[buffer(1)]],const device RaceObject *poses [[buffer(3)]],
                          constant SurveySpace& s [[buffer(8)]]) {
    RaceVertex raw=v[id];
    RaceObject t=poses[key];
    float3 p=treePosition(raw,t,f,s);
    float4 clip=f.sunView*float4(p,1);
    if (s.panorama.w<0) {
        float2 coverage=mesaCoverage(t,f,s);
        if (coverage.x>.5f || coverage.y<=.5f) clip=float4(0,0,-1,1);
    }
    return {clip,float2(raw.uv),raw.pigment.a/255.f,uint(raw.kind)};
}
fragment half4 standFragment(Out i [[stage_in]],constant Frame& f [[buffer(1)]],constant SurveySpace& s [[buffer(8)]],
        depth2d<float> shadow [[texture(0)]], depth2d<float> contact [[texture(1)]],
        texture2d<float> stone [[texture(2)]], texture2d<float> leaves [[texture(4)]],
        texture2d<float> signs [[texture(5)]], texture2d<float> waysides [[texture(16)]]) {
    float3 view=normalize(f.eye.xyz-i.p);
    float3 n=normalize(i.n);
    if (dot(view,n)<0.) n=-n;
    float3 q=i.p+s.origin.xyz;
    uint k=uint(i.kind);
    float a=i.road;
    float3 color=pow(max(i.tint,0.f),float3(2.18));
    float occ=1., transmission=0.;
    float2 uv=q.xz+q.y*float2(.528,-.88);
    float4 grain=stone.sample(repeatLinear,uv*.427);
    float4 small=stone.sample(repeatLinear,uv*1.86+.04*grain.r);
    if (k==34 || k==40 || k==42) {
        float4 vein=stone.sample(repeatLinear,q.xz*.126+q.y*.305+.027*grain.r);
        float t=saturate(i.tint.r+.335*(vein.g-.5)+.408*(grain.g-.43)+.47*(small.r-.51));
        color=mix(float3(.32,.171,.092),float3(.896,.618,.382),t);
        float fracture=1.-.69*smoothstep(.053,.771,i.tint.g+.073*(small.g-.5));
        float stain=.738+.264*i.uv.x;
        color*=stain*fracture*(.718+.332*grain.g+.256*small.r);
        float lichen=smoothstep(.46,.84,.46*grain.r+.32*small.g+.28*vein.r);
        color=mix(color,color*float3(.625,.664,.416),lichen*.39);
        occ=.72+.28*saturate(i.uv.y);
        n=normalize(n+.143*(grain.rgb+small.gbr-1.));
    } else if (surveyLeaf(k,a)) {
        float4 spray=leaves.sample(clampLinear,i.uv);
        if (spray.a<.32) discard_fragment();
        color*=.518+.956*spray.g;
        n=normalize(n+.21*view+float3(0,.07,0));
        transmission=1.;
    } else if (k==55 || k==56) {
        float3 letters=signs.sample(clampLinear,i.uv).rgb;
        color*=.808+.298*grain.r+.117*small.b;
        if (k==55) {
            if (a>.11 && a<.132) color=mix(color,float3(.942,.873,.695),letters.r);
            if (a>.432 && a<.463) {
                color=mix(color,float3(.025,.137,.073),letters.b);
                color=mix(color,float3(.951,.867,.627),letters.g);
            }
        } else {
            if (a>.84 && a<.862) color=waysides.sample(clampLinear,i.uv).rgb;
            if (a>.668 && a<.717) color=mix(color,a>.697?float3(.99,.956,.907):float3(.009,.006,.004),letters.r);
            if (a>.731 && a<.768) color=mix(color,i.tint.g<.56?float3(.885,.831,.739):float3(.074,.036,.024),letters.r);
            if (a<.09) color+=float3(.129,.188,.244)*(.67+.33*n.y);
        }
    } else {
        float2 bark=stone.sample(repeatLinear,i.uv*float2(3.74,.486)).rg;
        color*=.711+.33*bark.r+.271*small.g;
        if (k==35 || k==37 || k==57) transmission=.56;
    }
    float3 lit=surveyLight(color,i.p,n,view,occ,transmission,f,shadow,contact);
    return half4(half3(exposureSurface(lit,i.p,n,view,f,stone,0.)),1.h);
}

// Regrade only the connected Intersection Rock footprint inside the
// original Hidden Valley mesh. Use the tire solver's triangle diagonal.
static float triangleBed(float2 r,texture2d<float,access::read> bed) {
    float2 k=clamp(r+128.,0.f,255.9999f);
    uint2 p=uint2(k); float2 f=fract(k);
    float a=bed.read(p).x,b=bed.read(p+uint2(1,0)).x;
    float c=bed.read(p+uint2(0,1)).x,d=bed.read(p+1).x;
    return f.x+f.y<=1.?a*(1.-f.x-f.y)+b*f.x+c*f.y : d*(f.x+f.y-1.)+c*(1.-f.x)+b*(1.-f.y);
}
static float campY(float2 delta,texture2d<float,access::read> bed,texture2d<float,access::read> wide) {
    return mix(triangleBed(delta,bed),triangleBed(delta*.25,wide),smoothstep(109.,127.,max(abs(delta.x),abs(delta.y))));
}
static float3 walkRegrade(float3 p,thread float3& n,uint k,RaceObject obj,constant SurveySpace& s,
                          texture2d<float,access::read> bed,texture2d<float,access::read> wide) {
    if (s.panorama.w<.5) return p;
    if (k==1) {
        float a=1.-smoothstep(-2.,16.,insetBorder(p.xz,s));
        if (a>0.) {
            float2 r=p.xz-s.center.xy,dx=float2(1,0);
            float3 m=normalize(float3(campY(r-dx,bed,wide)-campY(r+dx,bed,wide),2.,
                                       campY(r-dx.yx,bed,wide)-campY(r+dx.yx,bed,wide)));
            n=normalize(mix(n,m,a));
            p.y=mix(p.y,campY(r,bed,wide),a);
        }
    } else if (k==2 || k==4) {
        float2 root=float2(obj.a.w,obj.c.w);
        if ((k==2?surveyOutline(root):insetBorder(root,s))<0.) p=float3(0,-12000,0);
    }
    return p;
}
vertex Out surveyWalk(uint id [[vertex_id]],uint key [[instance_id]],const device RaceVertex *vertices [[buffer(0)]],
           constant Frame& f [[buffer(1)]],const device RaceObject *objects [[buffer(3)]],
           const device uint *exposure [[buffer(4)]],constant uint2& limits [[buffer(5)]],constant SurveySpace& s [[buffer(8)]],
           texture2d<float,access::read> bed [[texture(0)]],texture2d<float,access::read> wide [[texture(1)]]) {
    Out o=makeRaceVertex(id,key,vertices,f,objects,exposure,limits);
    o.p=walkRegrade(o.p,o.n,uint(o.kind),objects[key],s,bed,wide);
    o.position=f.viewProjection*float4(o.p,1);
    return o;
}
vertex RaceCut surveyWalkDepth(uint id [[vertex_id]],uint key [[instance_id]],const device RaceVertex *vertices [[buffer(0)]],
            constant Frame& f [[buffer(1)]],const device RaceObject *objects [[buffer(3)]],constant SurveySpace& s [[buffer(8)]],
            texture2d<float,access::read> bed [[texture(0)]],texture2d<float,access::read> wide [[texture(1)]]) {
    RaceVertex raw=vertices[id]; float3 n=float3(raw.normal.xyz);
    float3 p=walkRegrade(racePosition(raw,objects[key],f),n,raw.kind,objects[key],s,bed,wide);
    return {f.sunView*float4(p,1),float2(raw.uv),raw.pigment.w/255.f,uint(raw.kind)};
}
