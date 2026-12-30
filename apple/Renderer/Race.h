#pragma once

// The world.py stream stays packed end-to-end. Packed float2 has four-byte
// alignment, matching the UV at offset 20 in the original 32-byte vertex.
struct RaceVertex {
    packed_float3 position;
    char4 normal;
    uchar4 pigment;
    packed_float2 uv;
    ushort kind, actor;
};
static_assert(sizeof(RaceVertex) == 32, "Unexpected race stream layout");
struct RaceObject { float4 a, b, c, extra; };

static float3 racePosition(RaceVertex raw, RaceObject t, constant Frame& f) {
    float3 q = raw.position;
    float2 root = float2(t.a.w,t.c.w);
    if (raw.kind == 0 && f.race.x != 1 && f.race.x != 4) {
        float2 across = normalize(float2(f.viewProjection[0].x, f.viewProjection[2].x));
        q.xz = across*(q.x*(.77+.57*t.extra.z)+.09*(t.extra.x-.5)*q.y);
    }
    if (raw.kind == 8 && t.extra.z > 0) {
        float r = length(q.xz)/t.extra.z;
        if (r > .68) {
            float bend = .68+.32*(r-.68)/(r-.36);
            q.xz *= mix(bend/r,1.,smoothstep(0.,4.,q.y-t.extra.w));
        }
    }
    if ((raw.kind == 7 || raw.kind == 9) && raw.normal.w > 114)
        q *= 1.-smoothstep(29.,40.,length(root-f.eye.xz)/f.race.y);
    if (raw.kind == 9 && raw.pigment.w < 46)
        q *= .32+.70*smoothstep(.37,.93,t.extra.w);
    if (raw.kind == 6) {
        float phase = f.race.w*5.5+1.8*q.x-1.7*q.z+.33*t.a.w;
        q += float3(.117*cos(phase),.046*sin(phase*.86),.157*sin(phase)-.098)*raw.uv.y;
    }
    float4 point = float4(q,1);
    return float3(dot(t.a,point),dot(t.b,point),dot(t.c,point));
}

static Out makeRaceVertex(uint id, uint key,
                      const device RaceVertex *vertices, constant Frame& f,
                      const device RaceObject *objects, const device uint *exposure,
                      constant uint2& limits) {
    RaceVertex raw = vertices[id];
    RaceObject t = objects[key];
    float3 p = racePosition(raw,t,f);
    float3 a = t.a.xyz, b = t.b.xyz, c = t.c.xyz, n = float3(raw.normal.xyz);
    float3 normal = float3(dot(cross(b,c),n), dot(cross(c,a),n), dot(cross(a,b),n));
    normal = normalize(normal*sign(dot(a,cross(b,c)))+float3(0,1e-12,0));
    float4 ink = float4(raw.pigment)/255.f;
    float2 open = 1.;
    if (raw.kind == 1) {
        open = float2(raw.uv);
    } else if (raw.kind < 12) {
        // Byte offsets in world.py may be negative relative to a mesh's
        // base vertex. Addition in uint reproduces the original wraparound.
        uint address = exposure[key];
        uint ix = address+id-1u;
        if (address && ix < limits.y-limits.x*4u) {
            uint sample = exposure[limits.x+(ix>>2u)]>>((ix&3u)*8u);
            open = float2(sample&15u, (sample>>4u)&15u)/15.f;
        }
    }
    // Lava Flow's volcanic_forms.gd meshes use linear colours, plus an
    // instance paint. The station props in the same draw have a neutral
    // multiplier. Tag the two volcanic materials before interpolation so
    // a stem's wind weight cannot turn into the code for a lit lantern.
    if (f.race.x==13.f && raw.kind==5 && any(t.extra!=float4(1))) {
        ink.rgb*=t.extra.rgb;
        ink.a=raw.pigment.w==0 ? -1.f:-2.f;
    }
    if (raw.kind == 4 || raw.kind == 9) ink.rgb *= t.extra.rgb;
    // Bryce's landmarks share one surface, but carry their colours
    // and material in the vertex stream. Its instances have white ink.
    if (raw.kind == 0 || (raw.kind == 2 && f.race.x != 4.f)) ink.rgb = t.extra.rgb;
    return {f.viewProjection*float4(p,1),p,normal,ink.rgb,float3(raw.position),
            float(raw.kind),float2(raw.uv),ink.a,open};
}

vertex Out raceVertex(uint id [[vertex_id]], uint key [[instance_id]],
                      const device RaceVertex *vertices [[buffer(0)]], constant Frame& f [[buffer(1)]],
                      const device RaceObject *objects [[buffer(3)]], const device uint *exposure [[buffer(4)]],
                      constant uint2& limits [[buffer(5)]]) {
    return makeRaceVertex(id,key,vertices,f,objects,exposure,limits);
}

// Retain the original key for the exposure offset, palette and transform.
vertex Out groveVertex(uint id [[vertex_id]], uint key [[instance_id]],
                       const device RaceVertex *vertices [[buffer(0)]], constant Frame& f [[buffer(1)]],
                       const device RaceObject *objects [[buffer(3)]], const device uint *exposure [[buffer(4)]],
                       constant uint2& limits [[buffer(5)]], constant uint *visible [[buffer(8)]]) {
    return makeRaceVertex(id,visible[key],vertices,f,objects,exposure,limits);
}

// Positions and baked light vary across the face. Paint and the face normal
// come from the original first vertex. LavaFacets checks both before sharing.
struct BasaltOut {
    float4 position [[position]];
    float3 p;
    float3 n [[flat]];
    float3 tint [[flat]];
    float3 local;
    float2 feather;
};
vertex BasaltOut basaltVertex(uint id [[vertex_id]], uint key [[instance_id]],
                       const device RaceVertex *vertices [[buffer(0)]], constant Frame& f [[buffer(1)]],
                       const device RaceObject *objects [[buffer(3)]], const device uint *exposure [[buffer(4)]],
                       constant uint2& limits [[buffer(5)]], constant uint *visible [[buffer(8)]]) {
    Out o=makeRaceVertex(id,visible[key],vertices,f,objects,exposure,limits);
    return {o.position,o.p,o.n,o.tint,o.local,o.feather};
}

struct RaceCut { float4 position [[position]]; float2 uv; float alpha; uint kind [[flat]]; };
static bool raceLeaf(uint kind, float alpha) {
    return (kind == 8 && alpha > .8) || (kind == 10 && alpha > .88 && alpha < .96);
}
vertex RaceCut raceDepth(uint id [[vertex_id]], uint key [[instance_id]],
                         const device RaceVertex *vertices [[buffer(0)]], constant Frame& f [[buffer(1)]],
                         const device RaceObject *objects [[buffer(3)]]) {
    RaceVertex raw = vertices[id];
    float3 p = racePosition(raw,objects[key],f);
    return {f.sunView*float4(p,1),float2(raw.uv),raw.pigment.w/255.f,uint(raw.kind)};
}
vertex RaceCut groveDepth(uint id [[vertex_id]], uint key [[instance_id]],
                          const device RaceVertex *vertices [[buffer(0)]], constant Frame& f [[buffer(1)]],
                          const device RaceObject *objects [[buffer(3)]], constant uint *visible [[buffer(8)]]) {
    RaceVertex raw=vertices[id];
    float3 p=racePosition(raw,objects[visible[key]],f);
    return {f.sunView*float4(p,1),float2(raw.uv),raw.pigment.w/255.f,uint(raw.kind)};
}
fragment void raceCutout(RaceCut i [[stage_in]], texture2d<float> spray [[texture(0)]]) {
    if (raceLeaf(i.kind,i.alpha) && spray.sample(clampLinear,i.uv).a < .32) discard_fragment();
}

// The dawn panorama is sRGB. Project its cloud band relative to each
// course's baked light direction, with a separate high-dynamic-range sun.
static float3 raceSky(float3 d, constant Frame& f, texture2d<float> dawn, texture2d<float> stone) {
    float3 sol = f.sun.xyz;
    float theta = atan2(d.x,-d.z)-atan2(sol.x,-sol.z);
    float az = atan2(sin(theta),cos(theta)), west = exp(-abs(az)*1.43);
    float e = d.y-.051*west, v = .278+(.114-e)/.617;
    float a = .329+az/1.92+.081*smoothstep(.048,.688,-az)-.136*smoothstep(.642,1.492,az);
    float side = (fract((az-.712)/6.283185)*6.283185-.46)/4.39;
    float weight = smoothstep(.002,.087,a)*(1.-smoothstep(.88,.997,a));
    float3 left = dawn.sample(clampLinear,float2(side,clamp(.38-e*1.53,.0,.222)),level(0)).rgb;
    float3 right = dawn.sample(clampLinear,float2(a,clamp(v,.0,.216)),level(0)).rgb;
    float3 clouds = mix(left,right,weight);
    float3 blue = mix(float3(.099,.261,.578),float3(.058,.156,.432),smoothstep(.195,.83,e));
    float3 hot = mix(float3(1.212,.694,.502),float3(1.94,.763,.255),west);
    float3 color = mix(hot,blue,smoothstep(.008,.226,d.y)*(.998-.344*west));
    float lift = saturate(.5+clouds.r-.28*clouds.b);
    float blend = smoothstep(.137,.242,e)*(1.-smoothstep(.247,.336,e));
    color = mix(color,clouds*float3(1.2,1.09,1.1),blend*(.145+.998*lift)*smoothstep(.01,.058,mix(.38-e*1.53,v,weight)));
    float2 uv = d.xz*float2(.069,.122)/max(.028f,d.y+.113f);
    float air = stone.sample(repeatLinear,uv*.566,level(2)).r;
    float lace = stone.sample(repeatLinear,uv*1.27+.241*air,level(1)).g;
    float trace = stone.sample(repeatLinear,uv*2.41+.011*lace,level(1)).r;
    float high = smoothstep(.557,.679,.566*air+.251*lace+.137*trace);
    color = mix(color,mix(float3(.868,.693,.611),float3(1.69,1.214,.814),west+.26*trace),smoothstep(.061,.283,e)*high*.016);
    float dist = length(d-sol);
    return color+float3(2.8,1.12,.33)*exp(-dist*6.3)+float3(6.8,3.27,1.3)*exp(-dist*37.)
           +float3(28.,19.,11.)*(1.-smoothstep(.013,.015,dist));
}

static float3 raceHaze(float3 color, float3 p, constant Frame& f) {
    // The studio plan uses parallel rays. There is no view to the horizon.
    if (f.viewProjection[3].w==1.f && f.viewProjection[2].w==0.f) return color;
    uint park = uint(f.race.x)-1;
    float3 delta = (f.eye.xyz-p)/1.62f;
    if (park == 2 || park == 4 || park == 10) delta *= .00031f/.001075f;
    if (park == 1 || park == 6 || park == 9) delta *= 2.7;
    if (park == 12) delta *= .77f;
    return aerial(color,delta,f.sun.xyz);
}

// Soil, turf, rock and local snowline from atlas/regions.gd and main.js.
constant uint4 racePalettes[13] = {
    {0xc3956b,0xa29c57,0xebc099,4950}, {0x604526,0x729a28,0x696849,1661},
    {0xc39751,0x93a747,0xbab0a7,1512}, {0xc3956b,0xa29c57,0xebc099,4950},
    {0x978556,0x87a63d,0x989099,676},  {0xf6e7d6,0xdad196,0xf3dfd6,1741},
    {0x924929,0x96802e,0x897263,1588}, {0xe5c391,0x98a543,0xa7765e,799},
    {0x8c6d58,0x5d802f,0xc08672,1476}, {0x83432b,0x749734,0x775341,1200},
    {0x977347,0x679144,0x85818b,420},  {0xb58351,0x869649,0x786456,801},
    {0x534341,0x746e38,0x362c32,987}
};
static float3 racePaint(uint hex) {
    return pow(float3((hex>>16)&255u,(hex>>8)&255u,hex&255u)/255.f,float3(2.2));
}
static float3 raceGround(Out i, thread float3& n, constant Frame& f,
                         texture2d<float> stone, texture2d<float> slopeMap) {
    uint park = uint(f.race.x)-1;
    float3 p = i.p/f.race.y, axis = landAxes(n);
    float4 r = float4(i.tint,i.road);
    float4 wash = stone.sample(repeatLinear,p.xz*.0068);
    float3 bankUV = p*float3(.113,.083,.113)+.064*wash.r;
    float4 bank = landTri(stone,bankUV,axis), fines = landTri(stone,p*.447,axis);
    float cut = smoothstep(.34,.82,n.y+.19*(bank.r-.5));
    float3 base;
    if (park == 0 || park == 3) {
        float green = smoothstep(.085,.681,r.g+.182*(bank.g-.5))*r.a;
        float3 sand = mix(float3(.68,.455,.329),float3(.993,.827,.673),saturate(.15+.83*smoothstep(.13,.78,r.r)+.76*(wash.r-.5)));
        float3 rock = mix(float3(.513,.387,.331),float3(.943,.732,.557),saturate(.69+wash.g-.5));
        float3 mat = mix(rock,mix(sand,float3(.362,.313,.119),green*.86),cut);
        base = pow(mat*float3(.994,.954,.954),float3(2.18))*max(.29f,.971f+1.91f*(bank.g-.49f)+1.36f*(fines.g-.49f)+.68f*(fines.a-.425f));
    } else {
        uint4 pal = racePalettes[min(12u,park)];
        float3 soil = racePaint(pal.x), turf = racePaint(pal.y), rock = racePaint(pal.z);
        float field = saturate(.38*wash.r+.49*bank.g+.2*fines.r);
        float cliff = 1.-smoothstep(.47,.91,n.y);
        float green = smoothstep(.42,.77,r.r+.16*(field-.46));
        if (park == 2) green = saturate(smoothstep(.2,.79,field)*.66+.63*green);
        float3 loam = mix(soil,turf*float3(.78,.84,.93),green);
        if (park == 9 || park == 1 || park == 6)
            loam = mix(loam*.72,soil*.85,1.-smoothstep(.19,.51,r.g))*(.59+.79*field);
        if (park == 4 || park == 2 || park == 8 || park == 10)
            loam = mix(loam,rock*.82,.4*smoothstep(.41,.76,r.g)*smoothstep(.18,.46,field));
        if (park == 12) loam = mix(soil,rock,.41+.44*field);
        if (park == 5) {
            float waves = sin(dot(p.xz,float2(4.1,12.1))+.93*sin(p.z*1.96)+12.*bank.g);
            loam = soil*(.91+.087*waves*(1.-smoothstep(20.,81.,distance(f.eye.xyz,i.p))));
        }
        float3 granite = rock*mix(float3(.689,.779,1.047),float3(1.123,.981,.827),smoothstep(.29,.67,wash.r));
        granite *= (.18+.76*wash.r+.66*field+.13*bank.g)*(.64+.42*smoothstep(.32,.63,bank.g));
        float bare = saturate(cliff+.42*(field-.47));
        if (park == 2 || park == 4 || park == 10 || park == 11) {
            float far = smoothstep(105.,408.,distance(i.p,f.eye.xyz));
            float grove = (1.-smoothstep(.38,.72,cliff+.18*(wash.r-.5)))*(1.-smoothstep(float(pal.w)-165.,float(pal.w)+15.,p.y));
            grove *= park == 2 ? smoothstep(25.,112.,p.y) : .8;
            float3 needles = mix(float3(.024,.067,.052),float3(.137,.232,.071),smoothstep(.32,.69,field+.44*(wash.r-.5)));
            loam = mix(loam,needles,far*grove);
            float4 streak = landTri(stone,p*float3(.012,.0014,.012)+.017*wash.r,axis);
            float4 seam = landTri(stone,p*float3(.003,.009,.003)+.023*streak.g,axis);
            float cracks = 1.-smoothstep(.16,.48,streak.g+.39*(seam.r-.48));
            granite *= mix(float3(.592,.697,.887),float3(1.18,1.058,.917),smoothstep(.31,.67,streak.r+.21*(seam.g-.5)));
            granite *= 1.11-.476*cracks+.76*(seam.r-.5);
            bare = max(bare,far*(1.-grove)*smoothstep(29.,181.,p.y));
        }
        base = mix(loam,granite,bare)*mix(float3(1.),float3(.17,.29,.55),1.-r.a);
        if (park==12) {
            // Keep the Lava Flow course in its own survey frame. The
            // black apron gives way to rust-coloured scoria near the rim.
            float cone=1.f-smoothstep(516.f,1030.f,length(p.xz-float2(1150,-18)));
            float4 apron=stone.sample(repeatLinear,p.xz*.0019+wash.r*.063);
            float4 patch=stone.sample(repeatLinear,p.xz*.044+apron.gb*.018);
            float rust=smoothstep(190.f,297.f,p.y+131.f*(apron.r-.50f)+77.f*(wash.g-.5f))*cone;
            float grit=clamp(1.01f+1.23f*(wash.g-.49f)+.88f*(patch.g-.49f)+.88f*(apron.r-.5f),.42f,1.68f);
            float3 scoria=mix(float3(.078,.047,.051),float3(.488,.126,.047),rust);
            float grove=smoothstep(.526f,.667f,r.r+.227f*(wash.g-.49f)+.235f*(patch.r-.5f));
            float growth=grove*(1.f-rust)*(1.f-smoothstep(94.f,210.f,p.y));
            scoria=mix(scoria,float3(.038,.083,.032),growth*.934f);
            // Fold the verges from volcanic_earth.gdshader into the road
            // terrain so there is no coplanar overlay at grazing angles.
            float band=smoothstep(.165f,.89f,p.x*.003f+p.z*.001f+.29f);
            float oxide=smoothstep(.544f,.74f,wash.r*.75f+patch.g*.43f+p.y*.001f);
            float chips=smoothstep(.37f,.63f,.58f*bank.g+.32f*fines.g+.23f*patch.r);
            float3 clinker=mix(float3(.035,.031,.05),float3(.155,.102,.088),chips*.85f);
            clinker=mix(clinker,float3(.29,.076,.036),oxide*(.39f+.371f*band));
            clinker*=(.62f+.44f*fines.r+.35f*patch.r)*(.80f+.51f*r.g);
            float near=1.f-smoothstep(189.f,414.f,distance(i.p,f.eye.xyz));
            base=mix(base,clinker,.663f*near);
            base=mix(base,scoria*grit,cone*smoothstep(29.f,109.f,p.y));
        }
        float snow = smoothstep(float(pal.w)-78.,float(pal.w)+125.,p.y+185.*(field-.46));
        base = mix(base,float3(.79,.87,.99),snow*smoothstep(.3,.83,n.y+.28*(bank.g-.46)));
        base *= (.63+.48*field+.38*r.g)*(.9+.1*r.b)*(.96+.98*(fines.a-.488)+.35*(wash.r-.48));
    }
    float4 chisel = landTri(stone,p*float3(.037,.096,.037)+wash.r*.035,axis);
    float h = mix(.149*bank.r+.031*fines.r+.206*chisel.g,.032*fines.b+.066*bank.r,cut);
    n = landIncline(landRelief(p,n,h,.315),1.45*landMineralSlope(slopeMap,bankUV,axis)+1.14*landMineralSlope(slopeMap,p*.447,axis));
    return base;
}

// Road UVs are lateral distance and cumulative station in game units.
// The checkerboard is continuous across the closure of the circuit.
static float3 raceDirt(Out i, thread float3& n, constant Frame& f,
                       texture2d<float> stone, texture2d<float> slopeMap) {
    float2 q = i.uv, p = i.p.xz;
    float4 m = stone.sample(repeatLinear,p*.037);
    float4 dust = stone.sample(repeatLinear,p*.238+.033*m.r);
    float4 chip = stone.sample(repeatLinear,p*.947);
    float4 rut = stone.sample(repeatLinear,q*float2(.256,.0371));
    float4 grains = stone.sample(repeatLinear,q*float2(1.11,.046));
    float d = abs(q.x), lap = max(1.f,f.race.z), angle = q.y*6.283185/lap;
    float drift = q.x+.21*sin(17.*angle)+.13*sin(33.*angle)+.049*(m.r-.5);
    float wheel = abs(abs(abs(drift)-1.84)-.74)+.069*(dust.r-.5);
    float rutMark = 1.-smoothstep(.041,.381,wheel), rim = 1.-smoothstep(.0,.079,abs(wheel-.221));
    float border = d+.64*(dust.g-.5)+.86*(m.g-.5);
    float shoulder = smoothstep(3.93,6.21,border);
    float polish = rutMark*.75+.25*(1.-shoulder);
    float surface = 1.04+.643*(m.g-.5)+1.068*(dust.a-.444)+.432*(chip.a-.421)+.42*(rut.r-.49)+.29*(grains.g-.52);
    float4 chalk = stone.sample(repeatLinear,q*float2(.032,.021));
    float4 wash = stone.sample(repeatLinear,p*.116+float2(.513,.02)+.077*chalk.g);
    float4 powder = stone.sample(repeatLinear,q*float2(.17,.108)+.027*dust.r);
    float4 flake = stone.sample(repeatLinear,q*float2(.493,.283)+float2(.741,.175));
    float dune = .749*(wash.g-.488)+.867*(powder.g-.487)+.429*(chalk.r-.527)+.437*(flake.a-.441);
    float pressed = .237*(1.-smoothstep(.0,.92,abs(wheel-.026)))+.157*rutMark;
    float scree = smoothstep(.05,.57,.036+.472*shoulder+.83*(wash.a-.474)+.64*(powder.a-.46));
    float3 sand = float3(.635,.406,.272)+.153*float3(1.1,.964,.768)*scree;
    float3 base = sand*clamp(1.078+1.26*dune+.468*(dust.a-.421)+.398*(grains.g-.477)-pressed+.062*rim-.16*shoulder,.287,1.67);
    base *= 1.-.17*smoothstep(4.4,5.989,border);
    if (f.race.x == 6.) base = mix(base,float3(.819,.732,.647)*surface,.93);
    if (f.race.x == 13.) base = mix(base,float3(.132,.105,.09)*surface,.89);
    float gate = q.y > .5*lap ? q.y-lap : q.y;
    float mark = abs(gate), aa = min(.14f,.5f*fwidth(gate));
    float tile = smoothstep(-.08,.08,sin(q.x*7.36)*sin(gate*7.36));
    tile = mix(tile,.5f,smoothstep(.13,.51,fwidth(q.y)));
    float wide = 1.-smoothstep(5.14,5.18,d);
    float checker = 1.-smoothstep(.641-aa,.661+aa,mark);
    base = mix(base,mix(float3(.017,.023,.027),float3(.968,.872,.683),tile),.87*checker*wide);
    float stripe = 1.-smoothstep(.052-aa,.074+aa,abs(mark-.74));
    base = mix(base,float3(.937,.453,.073),.873*stripe*wide);
    float2 box = float2(abs(d-1.9),fract((gate+4.2+1.7)/3.4)*3.4-1.7);
    if (gate < -2.86 && gate > -22.6 && abs(box.y) <= 1.33 && box.x < 1.19 && box.y > -1.26) {
        float edge = min(abs(box.x-1.154),abs(box.y-1.3));
        base = mix(base,float3(.89,.811,.651),.884*(1.-smoothstep(.043-aa,.063+aa,edge)));
    }
    float h = (dust.b*.017+chip.g*.00196+rut.r*.0047+rim*.0023)*(1.25-.61*polish);
    float2 slope = slopeMap.sample(repeatLinear,p*.238+.033*m.r).ba-.501961;
    float2 grit = (slope*.83+.79*landSlope(slopeMap,p*.947))*1.37*(1.19-.61*polish);
    n = landIncline(landRelief(i.p,n,h,.133),float3(grit.x,0,grit.y));
    return base;
}

// Resolve racing silhouettes in the multisample mask. Preserve the original
// walk cutouts on passes that reuse this shader without multisampling.
static void raceEdge(float edge, constant Frame& f, thread float& coverage) {
    if (f.race.z > 0.f && f.clock.w > .5f) {
        float span = max(.0001f,fwidth(edge));
        coverage = saturate(.5f + edge / span);
    } else if (edge < 0.f) coverage = 0.f;
}

static float3 raceGrove(Out i, float3 n, float3 v, constant Frame& f, float vis, Probe probe,
                        texture2d<float> stone, texture2d<float> spray, thread float& coverage) {
    float3 base = i.tint;
    uint k = uint(i.kind);
    float alpha = i.road, leaves = 0., h = 0.;
    float close = 1.-smoothstep(23.,98.,distance(i.p,f.eye.xyz));
    float4 grain = stone.sample(repeatLinear,(i.local.xz+i.local.y*float2(.17,.089))*.397);
    float4 moss = stone.sample(repeatLinear,i.local.xz*.116+float2(.287,.023)*i.p.y);
    if (raceLeaf(k,alpha)) {
        float4 leaf = spray.sample(clampLinear,i.uv);
        raceEdge(leaf.a-(.218+close*.148),f,coverage);
        base *= .524+leaf.g*.835;
        leaves = 1.;
        n = normalize(n+v*.19+float3(0,.08,0));
    } else if (k == 8 || k == 10) {
        if (k == 10 && alpha > .96) return float3(.593,.753,.811);
        if (alpha < .2) {
            float4 vertical = stone.sample(repeatLinear,i.uv*float2(.725,.107)+grain.r*.036);
            float streak = smoothstep(.38,.61,vertical.g+.51*(grain.r-.5));
            float green = smoothstep(.425,.731,moss.r+.11*n.y+.237*(grain.g-.45));
            base *= .724+.429*streak+.167*grain.g;
            base = mix(base,float3(.251,.392,.087)*(.63+.84*moss.r),green*.79);
            h = .037*vertical.r+.011*grain.r;
        } else {
            leaves = .912;
            if (k == 8 && alpha > .2 && alpha < .48)
                raceEdge(grain.r+.51*moss.g+.123*i.uv.y-(.412+.112*close),f,coverage);
            base *= .933+.326*(grain.g-.42)+.281*(moss.r-.5);
        }
    } else if (k == 4) {
        leaves = smoothstep(.305,.407,alpha);
        float4 stem = stone.sample(repeatLinear,float2(i.local.x+i.local.z*.791,i.local.y*.128)*1.17+grain.r*.053);
        base *= .956+.593*(stem.g-.476)+.122*(grain.g-.41);
        base *= mix(float3(.98,.883,.762),float3(1.074,1.066,.934),leaves);
        base += float3(.07,.062,.018)*leaves*(1.-smoothstep(.0,.081,abs(fract(i.uv.x)-.5)));
        h = stem.r*mix(.023,.003,leaves);
    } else {
        leaves = alpha > .185 && alpha < .805 ? .883 : .34;
        base *= .98+.372*(grain.g-.447);
        h = grain.r*.004;
    }
    n = landRelief(i.p,n,h,close*.863);
    float sky = mix(probe.sky,.94,smoothstep(.5,14.,i.local.y))*(.516+.484*i.feather.y);
    float3 mat = pow(max(base,0.f),float3(2.18));
    float wrap = saturate(.22+.64*dot(n,f.sun.xyz)), facing = saturate(.25-.75*dot(v,f.sun.xyz));
    float3 solar = float3(2.192,1.623,.914);
    float3 ambient = float3(.247,.33,.48)*(.37+.63*sky)*(.744+.286*max(.0f,n.y));
    float3 lit = mat*(ambient+probe.bounce+.057+solar*vis*wrap);
    lit += mat*solar*leaves*(facing*.55+.158)*vis*(1.-.68*wrap);
    lit += leaves*mat*float3(.134,.131,.067);
    lit *= mix(.352,1.119,smoothstep(.0,.844,dot(i.feather,float2(.591,.409))));
    lit += leaves*mat*float3(.126,.117,.038)*pow(saturate(.29+.441*sky+.32*i.feather.y),3.f);
    float3 wax = float3(.336,.485,.643)+float3(.158,.128,.091)*smoothstep(.34,.94,grain.g)*close;
    float3 dry = mix(float3(.732,.723,.791),wax,saturate(.28+leaves))+.13*smoothstep(.48,.89,min(min(base.r,base.g),base.b));
    return lit*mix(.661,1.,probe.ao)*dry*mix(float3(.68,.776,.982),float3(1.018,.962,.963),vis);
}

static float3 raceRidge(Out i, constant Frame& f, texture2d<float> stone, thread float& coverage) {
    if (f.race.x != 1 && f.race.x != 4) {
        float sn = i.tint.x, x = i.local.x, y = i.local.y;
        float detail = 1.-smoothstep(.048,.118,fwidth(y));
        float crown = fract(y*6.78+sn+.49*x);
        float width = abs(x+.011*detail*sin(y*44.+sn*6.28));
        raceEdge((.86+.42*(.5-crown)*detail)*.239*(1.015-y)-width,f,coverage);
        float3 pine = mix(float3(.009,.034,.041),float3(.094,.188,.068),sn);
        float2 east = normalize(float2(f.viewProjection[0].x,f.viewProjection[2].x));
        float edge = saturate(.68*y+2.6*x*dot(east,f.sun.xz));
        float3 blade = pine*(.40+.99*edge)*(.37+.91*i.tint.g);
        return raceHaze(blade*(1.+detail*(.41*(crown-.5)+.18*sin(74.*x+sn*5.2))),i.p,f);
    }
    float d = distance(i.p,f.eye.xyz)/f.race.y;
    float m = stone.sample(repeatLinear,i.p.xz/f.race.y*.0019).r;
    float3 rock = mix(float3(.19,.105,.113),float3(.84,.487,.252),i.uv.x)*(.684+.46*i.uv.y+.19*m);
    float3 far = mix(float3(.116,.093,.192),float3(.532,.272,.219),saturate(.1+.521*i.uv.x+.292*smoothstep(.34,.74,i.uv.y)+.118*m));
    far = mix(far,float3(.349,.254,.489),.239+.44*smoothstep(3200.,31200.,d));
    return mix(raceHaze(rock,i.p,f),far,smoothstep(1110.,4275.,d));
}

// Local basalt and plant colours follow atlas/volcanic_carvings.gdshader.
// Use a fixed projection so the rust seams stay anchored during a pan.
static float3 lavaFlow(Out i, thread float3& n, texture2d<float> stone) {
    float3 p=i.p;
    float3 axis=landAxes(n);
    float3 broad=stone.sample(repeatLinear, p.xz*.051+p.y*float2(.027,.016)).rgb;
    float3 warp=p+float3(.27,-.17,.22)*broad.r;
    float4 carve=landTri(stone,warp*.27,axis);
    float4 ash=landTri(stone,warp*1.16,axis);
    float cut=carve.g+.264*(ash.g-.5);
    float crack=1.f-smoothstep(.018f,.07f,abs(cut-.487f));
    float fleck=smoothstep(.63f,.761f,.63f*cut+.37f*ash.r);
    float strata=.958f+.07f*sin(dot(p,float3(1.6,9.5,-.34))+broad.r*9.f);
    float mottled=.36f+.51f*broad.r+.42f*carve.r+.47f*ash.g-.31f*crack;
    float3 base=mix(i.tint*strata*mottled,float3(.36,.123,.028),fleck*.49f);
    n=landRelief(p,n,.104*carve.r+.025*ash.r-.012*crack,.55);
    return base*mix(.54f,1.f,smoothstep(-.15f,.54f,i.local.y));
}

static float3 raceRadiance(Out i, float3 n, float3 v, constant Frame& f, float vis,
                           texture2d<float> stone, texture2d<float> loom, texture2d<float> spray,
                           texture2d<float> cedar, texture2d<float> slopeMap, texture2d<float> field, thread float& coverage) {
    uint k = uint(i.kind);
    if (k == 0) return raceRidge(i,f,stone,coverage);
    Probe probe = readProbe(i.p,f,field);
    if (f.race.x==13.f || (f.viewProjection[3].w==1.f && f.viewProjection[2].w==0.f)) {
        // A course plan sees the entire light survey. Lava Flow also
        // sees far beyond it in play. Do not stretch a roadside shadow
        // up the flank of the cone by repeating the edge of the survey.
        float2 edge=abs((i.p.xz-f.probeRect.xy)/f.probeRect.z-.5f);
        float outside=smoothstep(.455f,.495f,max(edge.x,edge.y));
        probe.bounce=mix(probe.bounce,float3(.026,.021,.023),outside);
        probe.direct=mix(probe.direct,1.f,outside);
        probe.ao=mix(probe.ao,1.f,outside);
        probe.sky=mix(probe.sky,1.f,outside);
    }
    // Beyond the sun pass, keep the baked direct-light visibility. This
    // preserves shade in stands of trees as the live map recenters.
    float3 sunUVW = (f.sunView*float4(i.p,1)).xyz;
    vis *= mix(1.f,probe.direct,smoothstep(.84,1.,max(abs(sunUVW.x),abs(sunUVW.y))));
    if (f.race.z > 0.) {
        // shade() returns full visibility outside the light's depth range.
        // Finish blending *from* the live shadow before that hard clip.
        // This interval lies beyond the separate near-kart map.
        float zFade = smoothstep(.82f,.995f,abs(2.f*sunUVW.z-1.f));
        float direct = probe.direct*(1.f-saturate(f.weather.w*1.05f+.15f*f.weather.x));
        vis = mix(vis,direct,zFade);
    }
    float3 mat = 0., glow = 0.;
    float ao = 1., shine = .012;
    if (k == 1) {
        n = landFacing(i.p,n,v,.045);
        mat = raceGround(i,n,f,stone,slopeMap);
        ao = (.55+.45*i.tint.b)*(.468+.602*dot(i.feather,float2(.57,.43)));
        if (f.race.x==13.f) {
            // Past the individual pinyons, the light survey and fine
            // occlusion are both too coarse for individual tree shadows.
            float far=smoothstep(203.f,423.f,distance(i.p,f.eye.xyz));
            ao=mix(ao,1.f,.81f*far);
        }
    } else if (k == 2 && f.race.x == 4.f) {
        // bryce/landmarks.gd and spire.gdshader. The alpha channel
        // distinguishes the path, firs and woodwork, and Claron strata.
        n=landFacing(i.p,n,v,.43f);
        float2 st=float2(dot(i.local.xz,float2(1,.67)),i.local.y);
        float frost=stone.sample(repeatLinear,st*.41f).r-.5f;
        float wear=stone.sample(repeatLinear,st*.083f).r-.5f;
        float rib=stone.sample(repeatLinear,st*float2(.335,.053)).r-.5f;
        float y=i.local.y+.052f*i.local.z+.014f*i.local.x+.17f*wear+.027f*frost;
        float near=1.f-smoothstep(.049f,.29f,fwidth(y));
        float striation=(.054f*sin(y*10.8f+3.9f*wear+1.2f*frost)+.053f*sin(y*3.8f))*near;
        float lit=dot(n,f.sun.xyz);
        float edge=pow(1.f-saturate(dot(n,v)),2.f)*smoothstep(-.19f,.46f,lit);
        float rim=smoothstep(-.33f,.28f,lit);
        float3 tint=i.tint;
        if (i.road<.32f) {
            tint*=.89f+.29f*wear+.27f*frost+.31f*rib+striation;
            glow=float3(.098,.046,.025)*tint*(.76f+.43f*rim);
        } else if (i.road>.68f) {
            float cap=stone.sample(repeatLinear,float2(st.x*.036f,y*.092f)).r;
            float band=smoothstep(.36f,.57f,cap+.27f*wear-.19f*rib);
            tint*=mix(float3(.77,.71,.84),float3(1.19,1.05,.95),band);
            tint*=.87f+frost*.37f+rib*.4f+striation+wear*.13f;
            tint=mix(tint,float3(1.,.67,.33),.155f*smoothstep(.01f,.82f,n.y));
            float3 reflected=tint*float3(.163,.055,.048)*(.48f+.5f*rim+.59f*n.y);
            glow=reflected+float3(.14,.05,.015)*saturate(lit)*saturate(lit)*tint.r
                +float3(.218,.115,.026)*tint.r*(.31f*rim+1.31f*edge);
        } else {
            tint*=.95f+.33f*wear+.37f*frost;
            glow=float3(.012,.021,.013)+float3(.27,.139,.016)*edge;
        }
        mat=pow(saturate(tint),float3(2.2));
        ao=.49f+.57f*dot(i.feather,float2(.69,.31));
        glow*=.4f+.6f*ao;
        shine=.004f;
    } else if (k == 2) {
        n = landFacing(i.p,n,v,.117);
        Out rock = i;
        rock.p /= f.race.y;
        rock.tint = float3(i.tint.r,i.uv.x,i.tint.g);
        rock.uv = float2(i.local.y,0);
        mat = landQuartz(rock,n,stone,slopeMap);
        float shelter = mix(.257,1.056,smoothstep(.09,.849,dot(i.feather,float2(.716,.284))));
        ao = mix(.64,1.04,smoothstep(-.97,.48,i.local.y+.23*n.y))*mix(.77,1.,probe.ao)*shelter;
        glow = mat*(float3(.026,.038,.062)*(1.-vis)*shelter+float3(.248,.102,.041)*saturate(i.feather.x-i.feather.y));
        if (f.race.x != 1) mat *= float3(.74,.98,1.16);
    } else if (k == 3) {
        mat = raceDirt(i,n,f,stone,slopeMap);
        ao = mix(.84,1.,probe.ao);
    } else if (k == 4 || (k >= 7 && k <= 10)) {
        n = landFacing(i.p,n,v,.221);
        return raceHaze(raceGrove(i,n,v,f,vis,probe,stone,spray,coverage),i.p,f);
    } else if (k==5 && i.road<0.f && f.race.x==13.f) {
        n=landFacing(i.p,n,v,.071);
        float shelter=smoothstep(.04,.91,dot(i.feather,float2(.56,.44)));
        if (i.road< -1.5f) {
            float chip=stone.sample(repeatLinear,i.local.xz*.29+i.local.y*.26).r;
            mat=i.tint*(.79f+.47f*chip)*mix(.59f,1.f,smoothstep(-.11f,.55f,i.local.y));
            n=normalize(n+float3(0,.61,0));
            glow=mat*.094;
        } else {
            mat=lavaFlow(i,n,stone);
            glow=mat*float3(.123,.127,.149)*(.484+.516*shelter);
        }
        shine=.009;
        ao=.633+.439*shelter;
    } else if (k == 5 || k == 6) {
        n = landFacing(i.p,n,v,.074);
        float4 timber = cedar.sample(repeatLinear,i.uv/float2(1.28,3.2));
        float4 grain = landTri(loom,i.p*1.61,landAxes(n));
        float4 board = stone.sample(repeatLinear,float2(i.p.x+i.p.z*.81,i.p.y*.316)*.95);
        float a = i.road, h = 0.;
        mat = i.tint;
        // roadside.gd's carved gate has its own paint and trim pigments.
        // Its UVs are cross-section distance and signed metres along the
        // bowed arch. Follow that surface at every view angle, including
        // passing under it, retaining the existing grain and contact shade.
        if (k == 5 && a>.93f) {
            if (all(abs(i.tint*255.f-float3(38,71,51))<.55f)) {
                mat=float3(56,28,42)/255.f;
                float2 signUV=float2(abs(i.uv.y-2.55764f),i.uv.x-.85042f);
                if (signUV.x>3.086f && signUV.x<3.642f && abs(signUV.y)<.218f) {
                    mat=(signUV.y>.072f ? float3(255,209,73):
                         signUV.y<-.072f ? float3(237,76,39):float3(255,136,53))/255.f;
                }
            } else if (all(abs(i.tint*255.f-float3(191,132,81))<.55f)) {
                mat=float3(243,114,48)/255.f;
            }
        }
        if (k == 6) {
            float fibre = cedar.sample(repeatLinear,i.uv*float2(1.34,1.51)).g-.5;
            mat *= 1.+.71*fibre;
            h = .002*fibre;
        } else if ((f.race.x==4.f || f.race.x==13.f) && abs(a-.25f)<.01f) {
            // roadside.gd gives the bank a white carrier colour and
            // station/depth UVs. Fade the joints before they go subpixel.
            float2 q=i.uv*float2(.863,1.96);
            float2 span=fwidth(q);
            float detail=1.f-smoothstep(.18f,.83f,max(span.x,span.y));
            float ash=stone.sample(repeatLinear,i.uv*.9).r;
            q.y+=.135f*(ash-.5f)+.119f*(board.r-.5f);
            q.x+=floor(q.y)*.477f+.04f*board.b;
            float2 joints=abs(fract(q)-.5f);
            float bevel=max(joints.x,joints.y);
            float seam=smoothstep(.428f,.495f,bevel);
            float block=fract(sin(dot(floor(q),float2(1.49,7.1)))*884.7f);
            mat=mix(float3(.603,.299,.166),float3(.901,.611,.378),mix(.5f,block,detail));
            mat*=.89f+.12f*board.r+.17f*ash-.22f*saturate(i.uv.y/3.4f);
            mat*=1.f+detail*(.12f*smoothstep(.33f,.427f,bevel)-.46f*seam);
            h=.018f*detail*(ash-seam);
            shine=.003f;
        } else if (a > .93 || a < .35) {
            float curve = 108.*(i.p.x+.359*i.p.z)+9.*board.r+1.79*sin(i.p.y*5.11)+12.*board.g;
            float lines = .63*sin(curve)+.271*cos(2.78*curve);
            float rad = length(i.uv)+.025*(board.r-.5)+.004*(timber.r-.5);
            float ring = cos(557.*rad+2.44*board.g)*(1.-smoothstep(.001,.011,fwidth(rad)));
            float worn = a > .921 && a < .963 ? smoothstep(.11,.83,timber.a) : 0.;
            float end = a > .962 && a < .988 ? 1. : 0.;
            mat = mix(mat,float3(.736,.513,.328),.778*worn);
            mat *= mix(.991+1.056*(timber.r-.5),.8+.319*timber.r+.14*ring-.129*max(0.f,-ring),end);
            mat *= (.957+.044*lines+.338*(board.g-.444))*float3(.961,1.,1.043);
            h = .00031*lines+.0037*board.r+.0051*timber.b-.00129*worn+.00052*ring*end;
        } else if (abs(a-.61) < .024) {
            glow = float3(3.68,1.42,.253)*(.43+.696*saturate(dot(n,v)));
        } else if (abs(a-.88) < .03 || abs(a-.74) < .034 || abs(a-.65) < .026) {
            shine = .32;
            glow = .18*mat*(probe.bounce+float3(.53,.66,.98)*saturate(reflect(-v,n).y));
        } else if (abs(a-.8) < .028) {
            h = grain.r*.003;
            mat *= .82+.43*grain.r;
        }
        n = landRelief(i.p,n,h,.86);
        mat = pow(max(mat,0.f),float3(2.18));
        ao = .484+.565*i.feather.x;
    } else if (k == 11) {
        float2 waves = stone.sample(repeatLinear,i.p.xz*float2(.16,.31)+f.race.w*.013).rg-.5;
        n = normalize(n+float3(waves.x,0,waves.y)*.23);
        float fresnel = pow(1.-saturate(dot(n,v)),3.f);
        mat = mix(float3(.029,.119,.135),float3(.20,.444,.614),.26+.74*fresnel);
        glow = float3(.135,.247,.394)*(.12+.67*fresnel)*probe.sky;
        shine = .65;
    } else {
        // A depth-tested coverage mask avoids opaque rectangles on the
        // transparent waterfall and geothermal mist meshes.
        float2 q = i.uv;
        float mist = stone.sample(repeatLinear,q*float2(.32,.51)+float2(.018,-.054)*f.race.w).r;
        float cover = (1.-smoothstep(.01,.272,dot(q-.5,q-.5)))*smoothstep(.253,.732,mist)*.37;
        if (k == 13) {
            float plunge = sqrt(max(.001f,q.y+.001f));
            float x = q.x+smoothstep(.14,.79,q.y)*(.21*(mist-.5)+.045*sin(plunge*17.-1.52*f.race.w));
            float ribbon = stone.sample(repeatLinear,float2(x*.74,(plunge-f.race.w*.087)*.41)).r;
            cover = (1.-smoothstep(.045,.45,abs(x*2.-1.)-.28*mist-.33*ribbon))*(1.-smoothstep(.87,1.,q.y));
        }
        float threshold = fract(52.982*fmod(dot(floor(i.position.xy),float2(.06711,.00584)),1.f));
        if (f.race.z > 0.f && f.clock.w > .5f) coverage = saturate(cover);
        else if (cover <= threshold) coverage = 0.f;
        return raceHaze(float3(.77,.84,.9)*(.73+.54*mist),i.p,f);
    }
    float hemi = .14+.86*saturate(n.y*.5+.5);
    float3 bounce = probe.bounce*(1.05-.49*n.y)*float3(.929,.937,.977);
    float3 ambient = hemi*float3(.237,.281,.452)*mix(.29f,1.f,probe.sky)+bounce+float3(.057,.033,.021);
    float nl = saturate(dot(n,f.sun.xyz));
    float3 direct = float3(2.816,1.896,1.188)*nl*vis;
    float3 lit = mat*(ambient*mix(.55f,1.f,probe.ao)+direct)*ao+glow;
    float nh = saturate(dot(n,normalize(f.sun.xyz+v)));
    lit += float3(1.,.775,.521)*vis*shine*pow(nh,k == 11 ? 96.f : 16.f);
    return raceHaze(lit,i.p,f);
}

// The race pin is the original 48-segment brass blank in each course VB.
// Compact instance data lives only for this render command, leaving the
// immutable course transforms and the simulation untouched.
struct RaceStamp { float4 a,b,c,d; };
struct RaceEnamel {
    float4 position [[position]];
    float3 p;
    float2 uv, ink;
    float2 badge [[flat]];
};
vertex RaceEnamel racePinVertex(uint id [[vertex_id]], uint key [[instance_id]],
                                const device RaceVertex *vertices [[buffer(0)]],
                                constant Frame& f [[buffer(1)]], constant RaceStamp *pins [[buffer(6)]]) {
    RaceVertex raw = vertices[id];
    RaceStamp pin = pins[key];
    float3 right = normalize(f.inverseViewProjection[0].xyz), up = normalize(f.inverseViewProjection[1].xyz);
    float3 x = normalize(mix(pin.a.xyz,right,.43f));
    float3 z = normalize(cross(x,mix(pin.b.xyz,up,.43f)));
    float3 y = cross(z,x);
    float phase = pin.c.w;
    float3 q = float3(raw.position)*pin.a.w;
    float roll = .07*sin(phase*2.1);
    q.xy = float2(q.x*cos(roll)-q.y*sin(roll),q.x*sin(roll)+q.y*cos(roll));
    q.yz = float2(q.y*cos(.095f)+q.z*sin(.095f),q.z*cos(.095f)-q.y*sin(.095f));
    q.xz = float2(q.x*cos(pin.b.w)+q.z*sin(pin.b.w),q.z*cos(pin.b.w)-q.x*sin(pin.b.w));
    float3 p = pin.d.xyz+x*q.x+y*q.y+z*q.z;
    return { f.viewProjection*float4(p,1),p,float2(raw.uv),float2(raw.pigment.xy)/255.f,float2(pin.d.w,phase) };
}
static float3 raceBadge(texture2d<float> sheet, float2 uv, float id) {
    float2 q = clamp(uv,.003f,.997f);
    return sheet.sample(clampLinear,float2((q.x+id)*.125,q.y),bias(-.42f)).rgb;
}
fragment half4 racePinFragment(RaceEnamel i [[stage_in]], constant Frame& f [[buffer(1)]],
                               texture2d<float> sheet [[texture(12)]]) {
    float3 label = raceBadge(sheet,i.uv,i.badge.x);
    float3 metal = mix(float3(.475,.146,.032),float3(.989,.669,.228),i.ink.y);
    float3 base = mix(metal,label,i.ink.x);
    float shine = 1.-smoothstep(.0,.089,abs(i.uv.x+i.uv.y*.42+1.-3.82*fract(i.badge.y*.292)));
    float3 lit = base*(1.29+.53*i.ink.x)+float3(.64,.502,.34)*shine;
    return half4(half3(raceHaze(lit,i.p,f)),1.h);
}

struct RaceSprite {
    float4 position [[position]];
    float2 q;
    float4 ink [[flat]];
    float3 event [[flat]];
};
vertex RaceSprite raceMarkVertex(uint id [[vertex_id]], uint key [[instance_id]],
                                 constant Frame& f [[buffer(1)]], constant RaceStamp *marks [[buffer(6)]]) {
    constexpr float2 corners[] = {{-1,-1},{1,-1},{1,1},{1,1},{-1,1},{-1,-1}};
    float2 q = corners[id];
    RaceStamp m = marks[key];
    float3 p = m.a.xyz;
    float3 event = float3(m.a.w,m.c.xy);
    if (m.a.w == 0.) {
        p += q.x*m.b.xyz + q.y*m.c.xyz;
        event.yz = float2(m.b.w,m.c.w);
    } else {
        float3 x = normalize(f.inverseViewProjection[0].xyz);
        float3 y = normalize(f.inverseViewProjection[1].xyz);
        float squash = m.a.w == 4. ? max(.125f,abs(cos(3.14159265f*m.c.x))) : 1.f;
        p += m.b.w*(q.x*x*squash+q.y*y);
        if (m.a.w == 2.) {
            float a = m.c.x;
            q = float2(cos(a)*q.x+sin(a)*q.y,cos(a)*q.y-sin(a)*q.x);
        }
    }
    return { f.viewProjection*float4(p,1),q,m.d,event };
}
fragment half4 raceMarkFragment(RaceSprite i [[stage_in]], texture2d<float> sheet [[texture(12)]]) {
    float2 q = i.q;
    float r = length(q), phase = i.event.y;
    uint type = uint(i.event.x);
    float3 c = i.ink.rgb;
    float alpha = i.ink.a, coverage = 0.;
    if (type == 0) {
        float width = clamp(fwidth(r),.009f,.08f);
        float arc = smoothstep(-.96,-.62,cos(atan2(q.y,q.x)*3.+phase*1.86));
        float loop = 1.-smoothstep(.021,.021+width,abs(r-.604));
        float inner = 1.-smoothstep(.008,.008+width,abs(r-.47));
        float shadow = (1.-smoothstep(.0,.64,r))*(.25+.28*alpha);
        float lit = loop*arc*(.23+.67*alpha)+inner*.29*alpha;
        lit += (1.-smoothstep(.025,.025+width,abs(r-.52-.37*i.event.z)))*(1.-i.event.z);
        c = mix(float3(.04,.011,.024),c*.89+.24,saturate(1.6*lit));
        alpha = min(.96f,shadow+lit);
        coverage = alpha;
    } else if (type == 1) {
        float a = phase*1.26;
        float rim = pow(saturate(1.-3.1*abs(r-.56)),3.f)*.38;
        float2 star = abs(q-.536*float2(cos(a),sin(a)));
        float twinkle = 1.-smoothstep(.32,1.,(star.x+star.y+star.x*star.y*98.)*7.);
        twinkle *= smoothstep(-.22,.66,cos(a*3.));
        c += twinkle*float3(1.75,1.62,1.35);
        alpha *= rim+twinkle;
    } else if (type == 2) {
        float2 p = abs(q);
        float core = 1.-smoothstep(.13,.839,p.x+p.y+10.*p.x*p.y);
        c += float3(1.296,1.135,.73)*core;
        alpha *= .918*core+.572*pow(saturate(1.-r),4.f);
    } else if (type == 3) {
        alpha *= pow(saturate(1.-r*r),5.f)*.67;
    } else if (type == 4) {
        float3 art = raceBadge(sheet,float2(q.x,-q.y)*.5+.5,i.event.z);
        c = mix(1.15*art,float3(1.63,1.01,.306)*(.68+.25*q.y),smoothstep(.936,.947,r));
        c += .412*(1.-smoothstep(.02,.21,abs(q.x+q.y*.44-phase*3.35+1.)));
        alpha *= 1.-smoothstep(.979,1.,r);
        coverage = alpha*.86;
    } else {
        float spin = atan2(q.x,q.y)+phase*5.82;
        float husk = .83+.076*sin(spin*13.)+.064*cos(spin*19.);
        float weave = .5+.5*sin(46.*q.y+sin(63.*q.x)+phase*4.);
        bool weed = i.event.z > 3.5;
        c *= (weed ? .238+weave*.59 : .64)*(.817+.392*q.y);
        alpha *= 1.-smoothstep(.0,.072,r-(weed ? husk : .916));
        coverage = alpha*.844;
    }
    return half4(half3(c*alpha),half(coverage));
}

// A physical shell gives the canopy a front and a back. The kart and the
// banked road can occlude either half through the existing scene depth.
struct RaceDome {
    float4 position [[position]];
    float3 normal, view;
    float2 state [[flat]];
};
vertex RaceDome raceDomeVertex(uint id [[vertex_id]], uint key [[instance_id]],
                              constant Frame& f [[buffer(1)]], constant RaceStamp *marks [[buffer(6)]]) {
    constexpr float2 corners[] = {{0,0},{1,0},{1,1},{1,1},{0,1},{0,0}};
    float2 uv = (float2((id/6)%24,id/144)+corners[id%6])/float2(24,12);
    float a = uv.x*6.283185, b = mix(-.673f,1.570796f,uv.y);
    RaceStamp m = marks[key];
    float3 n = (m.b.xyz*cos(a)+cross(m.b.xyz,m.c.xyz)*sin(a))*cos(b)+m.c.xyz*sin(b);
    float3 p = m.a.xyz+n*m.a.w;
    return {f.viewProjection*float4(p,1),n,f.eye.xyz-p,float2(m.b.w,m.d.w)};
}
fragment half4 raceDomeFragment(RaceDome i [[stage_in]]) {
    float3 n = normalize(i.normal);
    float equator = atan2(n.x,n.z)+i.state.x*.638;
    float lat = asin(clamp(n.y,-.999f,.999f));
    float seams = abs(sin(8.*equator+4.64*lat)*sin(8.*equator-4.64*lat));
    float leaf = 1.-smoothstep(.013,.09,seams);
    float rim = pow(1.-saturate(abs(dot(n,normalize(i.view)))),3.f);
    float vault = 1.-smoothstep(.016,.062,abs(n.y-.83-.03*cos(7.*equator)));
    float3 c = mix(float3(.183,1.32,.686),float3(1.32,1.715,.365),.5+.5*n.y);
    c += float3(.671,.677,.371)*(leaf+vault);
    float a = i.state.y*(.016+.32*rim+.12*leaf+.07*vault)*smoothstep(-.63,-.39,n.y);
    return half4(half3(c*a),half(a*.424));
}
