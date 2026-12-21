#pragma once

// The formation has its own signed-distance fields and materials. The CPU
// placement code already converted positions to local metres. For kinds 1
// and 2 tint is the original three ink channels and road carries ink.a.
// Other draws have linearized pigments, including the instance's tint.
static float3 landAxes(float3 n) {
    float3 w = n*n;
    return w*w / max(.001f, dot(w,w));
}
static float4 landTri(texture2d<float> map, float3 p, float3 axis) {
    return map.sample(repeatLinear,p.zy + float2(.131,.4)) * axis.x
         + map.sample(repeatLinear,p.xz + float2(.424,.03)) * axis.y
         + map.sample(repeatLinear,p.xy) * axis.z;
}
// The prefiltered RG slope field is generated from mineral.r by the
// same symmetric difference kernel as web/gpu/runtime/io.js.
static float2 landSlope(texture2d<float> slopeMap, float2 uv) {
    return slopeMap.sample(repeatLinear,uv).rg-.501961f;
}
static float3 landMineralSlope(texture2d<float> slopeMap, float3 p, float3 axis) {
    float2 a = landSlope(slopeMap,p.zy + float2(.131,.4));
    float2 b = landSlope(slopeMap,p.xz + float2(.424,.03));
    float2 c = landSlope(slopeMap,p.xy);
    return float3(0,a.y,a.x)*axis.x + float3(b.x,0,b.y)*axis.y + float3(c,0)*axis.z;
}
static float3 landRelief(float3 p, float3 n, float height, float strength) {
    float3 a = dfdx(p), b = dfdy(p);
    float3 x = cross(b,n), y = cross(n,a);
    float area = dot(a,x);
    float3 slope = (dfdx(height)*x + dfdy(height)*y)*sign(area)/max(1e-9f,abs(area));
    return normalize(n - strength*slope*rsqrt(1.f+dot(slope,slope)*1.37f));
}
static float3 landIncline(float3 n, float3 gradient) {
    float3 slope = gradient - n*dot(n,gradient);
    return normalize(n - slope*rsqrt(1.f+dot(slope,slope)));
}
static float3 landFacing(float3 p, float3 n, float3 v, float amount) {
    float3 face = cross(dfdy(p),dfdx(p));
    face *= rsqrt(max(1e-18f,dot(face,face)));
    if (dot(face,v)<0.f) face = -face;
    if (dot(face,n)<0.f) n = -n;
    return normalize(mix(n,face,amount));
}

// boulders.wgsl, sandWash. UV.x is the signed pavement edge. UV.y is
// the measured centreline distance. Only Park Boulevard has lane paint.
static float3 landWash(Out i, thread float3& n, texture2d<float> stone, texture2d<float> slopeMap) {
    float2 uv = i.p.xz;
    float4 m = stone.sample(repeatLinear,uv*.031);
    float4 wash = stone.sample(repeatLinear,uv*.112+float2(.513,.02)+.082*m.r);
    float2 dustUV = uv*.221+.041*m.r;
    float2 chipUV = uv*.827+float2(.794,.101);
    float4 dust = stone.sample(repeatLinear,dustUV);
    float4 chip = stone.sample(repeatLinear,chipUV);
    float2 crumbUV = uv*2.534+.025*chip.r;
    float4 crumb = stone.sample(repeatLinear,crumbUV);
    float4 grain = stone.sample(repeatLinear,uv*5.924);
    float2 windUV = float2(uv.x*.745+uv.y*.65, uv.y*.745-uv.x*.65)*float2(.334,.108);
    float4 fold = stone.sample(repeatLinear,windUV+.058*m.r);
    float dune = .651*(wash.g-.488)+.742*(dust.g-.487)+.329*(m.r-.527)+.392*(chip.a-.441);
    float scatter = .37*(crumb.a-.452)+.295*(grain.a-.451)+.374*(dust.a-.437)+.51*(fold.g-.49);
    float end = i.tint.r*7.-3.5;
    float path = 1.-smoothstep(-.5,.467,end+1.619*(dust.r-.501)+.829*(chip.r-.48)+.606*(m.r-.52));
    float shoulder = 1.-smoothstep(-.78,1.971,i.uv.x+1.6*(m.r-.53)+.45*(chip.g-.49));
    float sealed = 1.-smoothstep(-.057,.188,i.uv.x+.416*dust.r+.321*chip.g+.117*grain.g-.435);
    float broken = 1.-smoothstep(.014,.161,abs(end+.5*(wash.r-.53)+.376*(chip.r-.5)));
    float gravel = smoothstep(.037,.468,.2*(1.-path)+.412*i.tint.g+.622*(wash.a-.392)+.794*(chip.a-.474)+.25*(m.r-.52));
    float3 tint = mix(float3(.384,.229,.147),float3(.539,.342,.207),path);
    float3 base = mix(tint,float3(.615,.468,.343),.52*gravel+.41*shoulder);
    base = mix(base,float3(.265,.158,.124),.54*i.tint.g*(1.-path));
    float3 sand = base*clamp(1.038+1.29*dune+1.178*scatter*(.68+.406*gravel)-.076*broken-.066*path,.26,1.69);
    float q = abs(i.uv.y);
    float aa = min(.49f,fwidth(q)*.5f);
    float rub = (1.-smoothstep(.024,.282,abs(abs(q-1.779)-.727)))*i.tint.b;
    float line = 1.-smoothstep(.044,.079+aa,abs(q-.114));
    float edge = 1.-smoothstep(.045,.073+aa,abs(q-3.396));
    float3 asphalt = float3(.074,.068,.071)*max(.352f,.993f+scatter*1.78f+1.387f*dune-.193f*rub+.389f*gravel+.189f*(grain.r-.51f));
    float along = dot(uv-float2(-4.084,-23.325),float2(-.7936,.6084));
    float zebra = (1.-smoothstep(1.48,1.56,abs(along)))*(1.-smoothstep(3.63,3.69,q))
                * (1.-smoothstep(.175,.209+min(.42f,aa),abs(fract(.5+q/.814)-.5)*.814));
    float paint = 1.-smoothstep(.093,.198,abs(.489-crumb.g)+.264*abs(.47-dust.g));
    float mainRoad = i.tint.b*smoothstep(4.,6.2,length(uv-float2(-773.24,625.31)));
    asphalt = mix(asphalt,float3(.981,.602,.095),mainRoad*line*(.769+.173*paint)*smoothstep(1.64,1.735,abs(along)));
    asphalt = mix(asphalt,float3(.784,.748,.654),mainRoad*max(zebra,edge)*(.677+.244*paint));

    float height = .029*dust.r+.0093*chip.r+.0027*crumb.r+.0009*grain.g+.017*fold.r+.011*gravel;
    float2 slope = 1.271*landSlope(slopeMap,dustUV)+1.376*landSlope(slopeMap,chipUV)+.83*landSlope(slopeMap,crumbUV);
    n = landIncline(landRelief(i.p,n,height,.47*(1.-.626*sealed)),float3(slope.x,0,slope.y)*(.92-.593*sealed));
    return mix(sand,asphalt,sealed);
}

// boulders.wgsl, quartzFace. Each boulder preserves its own fitted fissures,
// mineral bands, exposed seams and the authored quartz mask in the second UV.
static float3 landQuartz(Out i, thread float3& n, texture2d<float> stone, texture2d<float> slopeMap) {
    float3 p = i.p, axis = landAxes(n);
    float tag = i.tint.b, jointHeight = .42+tag*.53;
    float4 m = landTri(stone,p*.013,axis);
    float3 aPos = p*.099+.043*m.r, bPos = p*.457+float3(.017,.37,.12);
    float4 a = landTri(stone,aPos,axis);
    float4 b = landTri(stone,bPos,axis);
    float4 c = landTri(stone,p*1.128+.052*b.r,axis);
    float4 washed = stone.sample(repeatLinear,float2(p.x*.94+p.z*.7,p.y)*float2(.17,.024)+b.r*.014);
    float4 panel = landTri(stone,p*.219+float3(.763,.11,.75),axis);
    float3 f = float3(cos(tag*6.28),jointHeight>.5 ? .18 : 2.85,sin(tag*6.28));
    float cut = dot(p,normalize(f))*.61-jointHeight+.43+.113*(m.r-.5)+.046*(a.r-.5)+.041*(b.g-.5);
    float joint = (1.-smoothstep(.003,.013,abs(cut)))*smoothstep(.14,.43,tag)
                * (1.-smoothstep(.4,.83,i.uv.x+.18*(a.g-.5)));
    float edge = (1.-smoothstep(.006,.051,abs(cut+.025)))*smoothstep(.36,.61,tag);
    float varnish = (1.-smoothstep(.28,.535,washed.g))*(1.-smoothstep(.07,.68,abs(n.y)));
    float cleft = 1.-smoothstep(.18,.41,a.r);
    float3 tint = mix(float3(.407,.285,.232),float3(.884,.754,.659),saturate(i.tint.r));
    tint = mix(tint,float3(.859,.73,.607),.19*smoothstep(.06,.75,n.y));
    tint = mix(tint,tint*float3(.625,.482,.44),varnish*.377+.197*cleft);
    float weather = .231*(m.r-.5)+.521*(a.g-.49)+.507*(b.g-.49)+.318*(c.g-.49)
                  + .494*(panel.g-.491)+.063*(washed.r-.50);
    float seams = smoothstep(.0,.948,i.tint.g);
    float patina = smoothstep(.25,.77,.669*m.g+.331*a.r)*saturate(.72-n.y);
    tint = mix(tint,tint*float3(.757,.59,.533),patina*.52);
    float fault = fract((p.x*.75+p.z*.86+p.y*.24)*1.82+.48*(b.r-.5)+.55*(c.g-.5));
    float crack = (1.-smoothstep(.007,.063,abs(fault-.5)))*i.uv.y;
    float quartz = smoothstep(.08,.86,i.uv.y+.24*(c.g-.5)+.298*(b.r-.4))*smoothstep(.0,.14,i.uv.y);
    tint = mix(tint,float3(.973,.897,.812),.74*quartz)*(1.-.69*crack);
    float4 crystal = landTri(stone,p*4.95,axis);
    float4 stratum = stone.sample(repeatLinear,float2(p.x*.85+p.z*.49,p.y-.246*p.z-.19*p.x)*float2(.019,.132)+.047*a.r);
    float drift = .6*smoothstep(.28,.69,stratum.r)+.4*smoothstep(.213,.76,m.g);
    float grain = .77*(crystal.g-.498)+.439*(crystal.a-.475);
    tint = mix(tint,tint*float3(.773,.804,.89),.16+.63*drift);
    float height = .125*a.r+.025*b.r+.005*c.g+.012*washed.r-.033*joint+.008*edge+.047*panel.r-.027*crack+.015*quartz*c.g;
    float3 slope = 1.13*landMineralSlope(slopeMap,aPos,axis)+1.49*landMineralSlope(slopeMap,bPos,axis);
    n = landIncline(landRelief(p,n,height,.379),slope);
    return pow(max(tint,0.f),float3(2.18))*max(.16f,.931f+weather*1.686f+grain-.734f*joint+.221f*edge-.329f*cleft)*(1.-.438*seams);
}

// Pass this factor to the lighting calculation separately from albedo.
static float landOpenness(Out i, float3 n, texture2d<float> stone) {
    if (i.kind==1.) return mix(.224,1.,smoothstep(.036,.961,i.road));
    if (i.kind==2.) {
        float m = landTri(stone,i.p*.013,landAxes(n)).r;
        float crevice = smoothstep(-.22,.574,i.uv.x+.112*n.y+.138*(m-.5));
        float sky = .716*i.road+.284*smoothstep(.11,.95,i.road);
        return mix(.64,1.04,crevice)*mix(.309,1.034,smoothstep(.09,.849,sky));
    }
    return 1.f;
}

// Match rolling.js and shading.wgsl's four contact ellipses. Mesh and hub
// offsets are already in metres while the original tire bands, chassis
// footprint, and vertical falloffs are in the unscaled driver's coordinates.
static float landContact(float3 p, constant Frame& f) {
    float3 delta = p-f.kart.xyz;
    if (dot(delta,delta)>8.f) return 1.f;
    constexpr float invScale = 1.62f/.62f;
    float3 local = float3(dot(delta,f.model[0].xyz),dot(delta,f.model[1].xyz),dot(delta,f.model[2].xyz))*invScale;
    int idx = (local.z>0.f ? 0 : 2)+(local.x>0.f ? 1 : 0);
    float4 wheel = f.hubs[idx];
    float2 d = local.xz-wheel.xz*invScale;
    float altitude = abs(local.y-(wheel.y+wheel.w)*invScale+.334);
    float breadth = idx==0 || idx==2 ? .145249 : .137;
    float2 printDelta = d/float2(.034+1.09*breadth,.084+.26*breadth);
    float2 rimDelta = d/float2(.174+1.15*breadth,.249);
    float2 footprint = local.xz/float2(.847,1.29);
    float area = dot(footprint,footprint);
    float chassis = 1.-(1.-smoothstep(.158,.899,abs(local.y)))*(.699*exp(-area*1.16)+.149*exp(-area*.57));
    float contact = exp(-dot(printDelta,printDelta));
    float rim = exp(-dot(rimDelta,rimDelta));
    return chassis*(1.-(1.-smoothstep(.129,.684,altitude))*(.531*rim+.422*contact*(1.-smoothstep(.034,.194,altitude))));
}

static float3 landMaterial(Out i, thread float3& n, float3 v, constant Frame& f,
                           texture2d<float> stone, texture2d<float> loom,
                           texture2d<float> leaves, texture2d<float> signs,
                           texture2d<float> slopeMap, texture2d<float> cedar) {
    float amount = i.kind==1. ? .045 : i.kind==2. ? .117 : i.kind==5. || i.kind==9. ? .074 : .221;
    n = landFacing(i.p,n,v,amount);
    if (i.kind==1.) return landWash(i,n,stone,slopeMap);
    if (i.kind==2.) return landQuartz(i,n,stone,slopeMap);
    float3 p = i.p*1.62;
    float4 grain = stone.sample(repeatLinear,(p.xz+p.y*float2(.17,.089))*.397);
    float3 albedo = max(i.tint,0.f);
    if (i.kind==9.) return trailSign(signs,i.uv,landTri(loom,p*1.61,landAxes(n)).r);
    if (i.kind==7.) {
        float4 grit = landTri(stone,p*1.583,landAxes(n));
        float scale = .98+1.26*(grit.g-.487)+.797*(grain.a-.477);
        n = landRelief(p,n,.008*grit.r+.012*grain.g,.418);
        return albedo*clamp(scale,.41f,1.43f);
    }
    if (i.kind==4. || i.kind==8.) {
        float3 boom = f.kart.xyz+float3(0,.96/1.62,0)-f.eye.xyz;
        float t = saturate(dot(i.p-f.eye.xyz,boom)/max(.038f,dot(boom,boom)));
        float gap = length(i.p-f.eye.xyz-t*boom)*1.62;
        float dist = length(i.p-f.eye.xyz)*1.62;
        float coverage = smoothstep(2.05,3.37,dist)*mix(smoothstep(.86,1.48,gap),1.,smoothstep(.91,1.,t));
        // A softly stippled transition avoids shearing a crisp hole through
        // a clump as the camera passes through the roadside scrub.
        float noise = fract(52.982f*fract(dot(i.position.xy,float2(.06711056,.00583715)))+.618034f*f.temporal.y);
        if (coverage < .22f+.56f*noise) discard_fragment();
        if (i.kind==8.) {
            constexpr sampler leafSampler(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::linear);
            float4 leaf = leaves.sample(leafSampler,i.uv);
            float close = 1.-smoothstep(23.,98.,dist);
            if (smoothstep(.067+.084*close,.41+.477*close,leaf.a)<.27+.35*noise) discard_fragment();
            n = normalize(n+.19*v+float3(0,.08,0));
            return albedo*pow(max(.001f,.421f+.97f*leaf.g),2.18f);
        }
        float4 stem = stone.sample(repeatLinear,float2(p.x+p.z*.791,p.y*.128)*1.17+grain.r*.053);
        float blade = smoothstep(.305,.407,i.road);
        float variation = .956+.593*(stem.g-.476)+.122*(grain.g-.41);
        if (i.road>.617 && i.road<.73) variation *= .825+.253*abs(2.*i.uv.x-1.)+.112*sin(62.2*i.uv.x);
        float3 pigment = pow(albedo,float3(1./2.18))*variation*mix(float3(.98,.883,.762),float3(1.074,1.066,.934),blade);
        pigment += float3(.07,.062,.018)*blade*(1.-smoothstep(0.,.081,abs(fract(i.uv.x)-.5)));
        n = landRelief(p,n,stem.r*mix(.023,.003,blade),.863*(1.-smoothstep(23.,98.,dist)));
        return pow(max(pigment,0.f),float3(2.18));
    }
    if (i.kind==5.) {
        float4 board = stone.sample(repeatLinear,float2(p.x+p.z*.81,p.y*.316)*.95);
        float4 fibre = cedar.sample(repeatLinear,i.uv/float2(1.28,3.2));
        float a = i.road;
        if (a>.93 || a<.35) {
            float phase = 108.*(p.x+.359*p.z)+9.*board.r+1.79*sin(p.y*5.11)+12.*board.g;
            float lines = .63*sin(phase)+.271*cos(2.78*phase);
            float rad = length(i.uv)+.025*(board.r-.5)+.004*(fibre.r-.5);
            float ring = cos(557.*rad+2.44*board.g)*(1.-smoothstep(.001,.011,fwidth(rad)));
            float lightness = a>.962 && a<.988 ? .8+.319*fibre.r+.14*ring-.129*max(0.f,-ring) : .991+1.056*(fibre.r-.5);
            float worn = a>.921 && a<.963 ? smoothstep(.11,.83,fibre.a) : 0.f;
            albedo = mix(albedo,float3(.513,.234,.088),.778f*worn);
            albedo *= pow(max(.1f,lightness*(.957f+.044f*lines+.338f*(board.g-.444f)))*float3(.961,1.,1.043),float3(2.18));
            n = landRelief(p,n,.00031*lines+.0037*board.r+.0051*fibre.b-.00129*worn,.86);
        } else if (abs(a-.65)<.026) {
            float oxide = smoothstep(.59,.817,.65*board.g+.37*grain.r);
            albedo *= pow((.83+.12*fibre.r+.164*board.r)*mix(float3(1.),float3(.864,.676,.563),.65*oxide),float3(2.18));
            n = landRelief(p,n,.0012*grain.r-.0007*oxide,.86);
        } else if (abs(a-.8)<.028) {
            float4 grit = landTri(stone,p*1.777,landAxes(n));
            float4 coarse = landTri(stone,p*.539,landAxes(n));
            float mottled = (grit.g-.47)*.842+(coarse.r-.51)*.38+(grain.b-.42)*.276;
            float pock = 1.-smoothstep(.225,.353,.7*grit.g+.3*grain.b);
            albedo *= pow(clamp(.899f+1.27f*mottled-.473f*pock,.31f,1.37f),2.18f);
            n = landRelief(p,n,grain.r*.0011+.0027*grit.r+.0067*coarse.r,.86);
        }
    }
    return albedo;
}

// The mask uses the same snapped origin as Tracks.encode. Leave paint and
// hard shoulders visible through the weaker, cooler abrasion on pavement.
static float3 landTracks(float3 albedo, Out i, constant Frame& f, texture2d<float> tracks) {
    constexpr sampler trackSampler(coord::normalized,address::clamp_to_edge,filter::linear);
    float2 q = (i.p.xz-floor(f.kart.xz*32.)/32.)/32.;
    float seen = 1.-smoothstep(.388,.496,max(abs(q.x),abs(q.y)));
    float3 print = tracks.sample(trackSampler,q+.5,level(0.)).rgb*seen;
    float sealed = 1.-smoothstep(-.057,.188,i.uv.x);
    float pressure = (.48-.26*sealed)*(.88+.21*saturate(albedo.r));
    float3 groove = mix(float3(.93,1.,1.1),float3(1.),sealed);
    return albedo*(1.-groove*pressure*print.r-(.241-.131*sealed)*print.b+(.117-.05*sealed)*print.g);
}
