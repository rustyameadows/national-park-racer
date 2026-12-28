#include <metal_stdlib>
using namespace metal;

// Map-only, orthographic illumination of the measured 3DEP grid. Never
// reinterpret the absent side of a survey boundary as a zero-metre shore.
struct ReliefLens {
    float4 right, down;           // local metres to normalized image coordinates
    float4 grid;                  // first cell corner, pitch, study
    float4 range;                 // min, max, vertical emphasis, overview
};
struct ReliefPoint {
    float4 clip [[position]];
    float2 cell;
    float2 slope;
    float height, deposit, inside;
};
static float surveyHeight(texture2d<uint,access::read> dem,int2 at,float fallback,float scale) {
    int2 last=int2(dem.get_width(),dem.get_height())-1;
    uint raw=dem.read(uint2(clamp(at,int2(0),last))).r&32767u;
    return raw ? float(raw)*scale-256.f:fallback;
}
vertex ReliefPoint surveyReliefVertex(uint id [[vertex_id]],uint row [[instance_id]],
                                       texture2d<uint,access::read> dem [[texture(0)]],
                                       constant ReliefLens& lens [[buffer(0)]]) {
    // A one-cell apron closes the relief on all four sides. The outermost
    // measured cell can sit on the texture edge or on the survey mask.
    int2 ij=int2(id/2,row+(id&1))-1;
    bool valid=all(ij>=0) && all(ij<int2(dem.get_width(),dem.get_height()));
    uint word=valid ? dem.read(uint2(ij)).r : 0u;
    float span=lens.range.y-lens.range.x;
    // The eastern peaks exceed the old 1,382 m ceiling. PBR1 uses
    // decimetres and reserves the high bit for open water.
    // PBA1 uses eighths so the volcanic peaks fit below the water flag.
    float scale=lens.grid.w>=15.f ? .125f:lens.grid.w>=3.f ? .1f:.05f;
    float h=word ? float(word&32767u)*scale-256.f:lens.range.x-.05f*span;
    float2 ground=lens.grid.xy+(float2(ij)+.5f)*lens.grid.z;
    float4 p=float4(ground.x,h,ground.y,1);
    float2 uv=float2(dot(p,lens.right),dot(p,lens.down));
    float z=.91f-.84f*(h-lens.range.x)/span;
    int2 dx=int2(1,0);
    float2 grad=float2(surveyHeight(dem,ij+dx,h,scale)-surveyHeight(dem,ij-dx,h,scale),
                       surveyHeight(dem,ij+dx.yx,h,scale)-surveyHeight(dem,ij-dx.yx,h,scale));
    return {float4(2.f*uv.x-1.f,1.f-2.f*uv.y,z,1),float2(ij),grad/(2.f*lens.grid.z),h,
            float(word>>15),word ? 1.f:0.f};
}

static float reliefNoise(float2 p) {
    return fract(52.982f*fract(dot(p,float2(.06711056f,.00583715f))));
}
fragment half4 surveyReliefColor(ReliefPoint p [[stage_in]],constant ReliefLens& lens [[buffer(0)]],
                                  texture2d<uint,access::read> dem [[texture(0)]]) {
    float range=lens.range.y-lens.range.x;
    float altitude=(p.height-lens.range.x)/range;
    float grain=reliefNoise(floor(p.clip.xy))-.5f;
    if (p.inside<.001f) discard_fragment();
    if (p.inside<.9999f) {
        float strata=fract(p.height/(range*.039f));
        float3 edge=mix(float3(.074,.154,.15),float3(.39,.267,.19),smoothstep(.12f,.99f,p.inside));
        return half4(half3(edge*(.927f+.082f*strata)+grain*.025f),1);
    }
    float pitch=lens.grid.z;
    float kind=lens.grid.w;
    float amount=smoothstep(.25f,.75f,p.deposit);
    float steep=saturate(length(p.slope)*2.1f);
    float fac=min(lens.range.z*1.48f,9.f);
    float3 normal=normalize(float3(-p.slope.x*fac,1,-p.slope.y*fac));
    // Trace a raking light across each site. Increasing step lengths keep
    // nearby gullies distinct without tracing every metre of a long ridge.
    float2 sun=normalize(float2(-.77f,-.52f));
    float scale=kind>=15.f ? .125f:kind>=3.f ? .1f:.05f;
    float grade=0.f, hollow=0.f, stepSize=1.4f;
    for (int j=0;j<14;j++) {
        int2 at=int2(round(p.cell+sun*stepSize));
        float rise=(surveyHeight(dem,at,p.height,scale)-p.height)/(stepSize*pitch);
        grade=max(grade,rise);
        if (j<6) {
            int2 back=int2(round(p.cell-sun*stepSize));
            float reverse=(surveyHeight(dem,back,p.height,scale)-p.height)/(stepSize*pitch);
            hollow+=max(0.f,rise+reverse);
        }
        stepSize*=1.45f;
    }
    float shade=1.f-.48f*smoothstep(.50f,.98f,grade*fac);
    float occ=exp(-hollow*fac*.042f);
    float bright=saturate(dot(normal,normalize(float3(sun.x,.8,sun.y))));
    float3 paper;
    if (kind<.5f) {
        float3 sand=mix(float3(.89,.709,.471),float3(.79,.489,.308),saturate(altitude*2.8f));
        float3 basalt=mix(float3(.33,.285,.277),float3(.509,.294,.217),smoothstep(.23f,.89f,altitude));
        paper=mix(sand,basalt,amount);
    } else if (kind<1.5f) {
        float3 fan=mix(float3(.59,.428,.338),float3(.716,.519,.358),altitude);
        float3 sand=mix(float3(.88,.57,.272),float3(1.,.862,.548),smoothstep(.40f,1.f,altitude));
        paper=mix(fan,sand,amount);
    } else if (kind>=19.f) {
        float3 grove=mix(float3(.137,.359,.282),float3(.328,.542,.339),altitude);
        float3 gold=mix(float3(.754,.687,.386),float3(.858,.731,.445),altitude);
        float3 stone=mix(float3(.338,.308,.282),float3(.69,.548,.402),altitude);
        float3 grass=kind<19.5f ? grove:mix(gold,grove,.17f+.42f*steep);
        float3 shelf=mix(grass,stone,smoothstep(.28f,.79f,steep));
        float tide=1.f-smoothstep(.2f,1.45f,p.height);
        float3 sea=mix(float3(.113,.398,.492),float3(.21,.576,.599),1.-altitude);
        paper=mix(shelf,sea,max(tide,amount));
    } else if (kind>=15.f) {
        float3 pale=mix(float3(.87,.627,.324),float3(.921,.784,.544),altitude);
        float3 scoria=mix(float3(.292,.237,.26),float3(.653,.321,.161),altitude);
        float3 grass=mix(float3(.741,.544,.315),float3(.91,.804,.52),altitude);
        float3 woods=mix(float3(.172,.383,.274),float3(.589,.707,.327),saturate(altitude+.13*steep));
        float3 wall=mix(float3(.51,.213,.163),pale,saturate(.5+.5*sin(p.height*.027f)));
        if (kind<15.5f) paper=mix(woods,pale,smoothstep(.27f,.71f,steep));
        else if (kind<16.5f) paper=mix(scoria,woods,.38f*(1.f-steep));
        else if (kind<17.5f) paper=mix(grass,scoria,.58f*steep);
        else paper=mix(wall,woods,smoothstep(1940.f,2160.f,p.height)*(1.f-steep));
        paper=mix(paper,float3(.116,.498,.506),amount);
    } else if (kind>=7.f) {
        float3 basalt=mix(float3(.23,.195,.215),float3(.584,.44,.34),saturate(altitude+.53*steep));
        float3 canopy=mix(float3(.089,.335,.292),float3(.62,.772,.355),smoothstep(.19,.85,altitude));
        float field=kind<8.5 ? 1.f : .83*smoothstep(720.f,1190.f,p.height);
        paper=mix(basalt,canopy,field*(1.f-.76*steep));
        paper=mix(paper,float3(.066,.60,.779),amount);
    } else if (kind>=3.f) {
        float3 cove=mix(float3(.096,.203,.187),float3(.306,.476,.32),smoothstep(.12,.48,altitude));
        paper=mix(cove,float3(.822,.658,.326),smoothstep(.48,.89,altitude));
        paper=mix(paper,float3(.773,.762,.646),.59*steep);
        paper=mix(paper,float3(.078,.471,.648),amount);
    } else {
        float salt=1.f-smoothstep(-81.f,-67.f,p.height);
        float3 fan=mix(float3(.90,.68,.473),float3(.708,.394,.283),saturate(altitude*2.4f+.45f*steep));
        paper=mix(fan,float3(.939,.868,.713),salt);
        paper=mix(paper,float3(.393,.686,.531),amount);
    }
    float3 bounced=float3(.155,.189,.213)*(.53f+.47f*normal.y);
    float3 ink=(bounced+paper*(.408f+.74f*bright*shade)*float3(1.05,.967,.872))*occ;
    float interval=(kind<.5f ? 5.f:kind<1.5f ? 10.f:20.f)*(1.f+lens.range.w);
    if (kind==7.f) interval=10.f*(1.f+lens.range.w);
    if (kind==8.f) interval=2.f*(1.f+lens.range.w);
    float band=p.height/interval;
    float width=clamp(fwidth(band),.0002f,.41f);
    float line=1.f-smoothstep(.25f*width,1.18f*width,abs(fract(band+.5f)-.5f));
    ink*=1.f-.14f*line*(1.f-smoothstep(.13f,.34f,width));
    return half4(half3(ink+grain*.036f),1);
}
