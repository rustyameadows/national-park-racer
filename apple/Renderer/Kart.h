#pragma once
// Dry afternoon version of web/gpu/runtime/shading.wgsl's crew pass.
// The same position in part space always selects the same grain, even
// when a wheel turns or the driver moves into a different part of the park.
static float4 kartField(texture2d<float> map, float3 p, float3 weights) {
    return map.sample(repeatLinear, p.zy + float2(.131,.40))*weights.x
         + map.sample(repeatLinear, p.xz + float2(.424,.03))*weights.y
         + map.sample(repeatLinear, p.xy)*weights.z;
}

static float3 kartSpec(float3 n, float3 v, float3 l, float rough, float3 f0) {
    float3 h = normalize(v+l+1e-8f);
    float nl = saturate(dot(n,l)), nv = max(.055f,dot(n,v));
    float vh = saturate(dot(v,h)), nh = saturate(dot(n,h));
    float a = max(.14f, rough);
    float a2 = a*a*a*a;
    float div = 1.f + nh*nh*(a2-1.f);
    float distribution = a2 / (M_PI_F*div*div);
    float shadow = nl*sqrt(nv*nv*(1.f-a2)+a2) + nv*sqrt(nl*nl*(1.f-a2)+a2);
    float3 fresnel = f0+(1.f-f0)*pow(1.f-vh,5.f);
    return min(float3(11), fresnel*distribution*.5f*nl/max(.001f,shadow));
}

static float3 kartRelief(float3 p, float3 n, float h) {
    // The original derivative is in the enlarged Godot world space.
    float3 a = dfdx(p)*1.62f, b = dfdy(p)*1.62f;
    float3 x = cross(b,n), y = cross(n,a);
    float area = dot(a,x);
    float3 slope = (dfdx(h)*x+dfdy(h)*y)*sign(area)/max(1e-9f,abs(area));
    return normalize(n-.95f*slope*rsqrt(1.f+1.37f*dot(slope,slope)));
}

static float3 kartRadiance(Out i, float3 n, float3 v, constant Frame& f, float vis,
                           texture2d<float> stone, texture2d<float> loom, texture2d<float> nap,
                           float3 localBounce, float skyExposure) {
    int finish = int(i.kind) - (i.kind >= 64 ? 47 : 16);
    int species = int(f.motion.w + .5f);
    bool heavy = species == 2 || species == 9;
    bool bird = species == 4 || species == 11;
    bool face = i.uv.x > 1.5f;
    bool axle = i.uv.y >= 0.f;
    float ao = saturate(i.uv.x - (face ? 2.f : 0.f));
    float3 p = i.local;
    float3 raw = max(i.tint,0.f);
    float3 mat = raw;
    float3 light = 0;
    float rough = .557f, metal = 0, h = 0, gloss = .033f, coat = 0, sheen = 0;
    float edge = 1.f-saturate(dot(n,v));
    float span = length(fwidth(p));
    float closeUp = 1.f-smoothstep(.0016f,.013f,span);
    float field = 1.f-smoothstep(.018f,.062f,span);
    float detail = 1.f-smoothstep(.0035f,.025f,span);

    // Derive the projection axes before the model and hub transforms.
    // Smooth lighting still uses the authored inverse-transpose normal.
    float3 plane = cross(dfdy(p), dfdx(p));
    plane *= rsqrt(max(1e-20f,dot(plane,plane)));
    float3 axes = plane*plane;
    axes = axes*axes / max(.001f,dot(axes,axes));
    float4 broad = kartField(stone,p*1.14f,axes);
    float4 canvas = kartField(loom,p*2.15f,axes);
    float wave = sin(19.f*p.y+6.f*p.z)*sin(36.f*p.x+7.f*p.y);
    float3 combed = p;
    if (finish == 5) {
        if (face) {
            float flow = smoothstep(.108f,.369f,-p.z);
            float ear = smoothstep(.014f,.288f,abs(p.x));
            float radial = sqrt(p.x*p.x+.000627f);
            float3 sweep = float3(radial*(1.f-.484f*flow)+p.y*flow*.72f+.213f*p.z,
                                  p.y-.373f*radial*flow, p.z+.553f*p.y*ear);
            combed = mix(p,sweep,1.f-.928f*smoothstep(.04f,.238f,-p.y));
        }
        combed += .0031f*wave;
    }
    float4 fibres = kartField(nap,combed*float3(2.83,1.74,2.83),axes);
    float4 down = kartField(nap,combed*float3(.926,.697,.816),axes);

    if (finish == 5) {
        // Short underfur between the separately drawn guide hairs.
        float clump = down.r-.5f, strand = fibres.r-.5f;
        float splay = .496f+.54f*clump+.73f*strand;
        float comb = .77f*wave+.62f*clump;
        mat *= 1.f+detail*(.369f*clump+.537f*strand+.04f*comb)+.124f*(broad.g-.47f);
        mat += float3(.019,.017,.017)*(1.f-mat.g)*(.636f+.639f*splay);
        h = detail*(.00106f*strand+.00147f*clump+.00042f*comb)*(heavy ? 1.39f : 1.f);
        rough = .81f-.123f*strand;
        sheen = .362f+.471f*splay;
        gloss = .019f;
    } else if (finish == 17) {
        // The two sides of each original vane fan out from a polished quill.
        float2 footprint = fwidth(i.feather);
        float x = abs(i.feather.x), t = -i.feather.y;
        float phase = t-.184f*x-.032f*x*x+.004f*(fibres.g-.5f);
        float visible = 1.f-smoothstep(.011f,.031f,footprint.y+.216f*footprint.x);
        float barb = (.64f*sin(phase*205.f)+.36f*sin(phase*361.f))*visible;
        float quill = 1.f-smoothstep(.009f,.049f+min(.126f,footprint.x*.44f),x);
        float hollow = smoothstep(.74f,1.f,x);
        float rim = smoothstep(.22f,.86f,t)*(1.f-smoothstep(.71f,.94f,t));
        float glossy = 1.f-.57f*hollow-.27f*quill;
        float3 tint = species == 4 ? float3(.004,.019,.029) : float3(.064,.025,.012);
        mat *= 1.f+.069f*barb+.099f*(fibres.g-.5f)+.15f*quill*rim+.133f*hollow;
        mat += tint*edge*edge*glossy;
        h = (.0011f*quill*rim+.000193f*barb+.000071f*(down.g-.5f))*detail;
        coat = .122f*glossy;
        rough = .526f+.063f*barb;
        gloss = .021f;
        sheen = .228f+.193f*hollow;
    } else if (finish == 7) {
        // Tire coordinates are relative to each axle before the unequal
        // front and rear hub scales, so the same tread fits all four tires.
        float radius = length(p.yz), x = abs(p.x);
        float wall = smoothstep(.109f,.166f,x);
        float tread = smoothstep(.295f,.334f,radius)*(1.f-wall);
        float groove = 1.f-smoothstep(.001f,.005f,abs(radius-.275f));
        float abrasion = 1.f-smoothstep(0.f,.005f,abs(radius-.247f));
        float crown = smoothstep(.302f,.333f,radius)*(1.f-smoothstep(.131f,.161f,x));
        float channel = 1.f-smoothstep(.004f,.012f,abs(x-.0595f));
        float cuts = abs(fract(atan2(-p.y,p.z)*4.13803f-.38f*x/.15f+.08f*step(0.f,p.x))-.5f);
        float rib = (1.f-smoothstep(.042f,.093f,cuts))*smoothstep(.021f,.062f,x);
        float track = saturate(rib+.977f*channel)*crown;
        float fleck = fibres.b-.5f;
        float dry = .36f+.64f*max(0.f,1.f-plane.y);
        mat *= 1.f+detail*(.77f*fleck+.133f*(broad.g-.483f)-groove*.21f+.16f*abrasion);
        mat = mix(mat,float3(.612,.392,.221),dry*(.11f+.076f*tread)*(.462f+broad.r));
        mat *= 1.f-track*.531f*detail;
        mat += float3(.038,.042,.046)*crown*(1.f-track);
        gloss = .061f+.05f*crown*(1.f-track);
        rough = .634f-.173f*tread+fleck*.27f+.18f*track;
        h = (.00184f*fleck-.0017f*groove+.00129f*abrasion-.0086f*track)*detail;
    } else if (finish == 3 || finish == 4 || finish == 1) {
        // The actual hat binding and stitches are modeled. Apply a smaller
        // looping yarn grain here, fading it as a stitch goes subpixel.
        float weave = (finish == 1 ? fibres.a : finish == 4 ? canvas.r : canvas.g)-.5f;
        float twill = sin(259.f*(p.y+.326f*p.x)+3.4f*broad.g);
        float lint = .357f*(broad.g-.491f)+1.16f*weave+.066f*twill;
        float crossing = sin(98.f*p.y-18.f*p.x+1.7f*broad.g)*sin(111.f*p.x+18.f*p.y+2.6f*broad.b);
        float tuft = (.416f*(broad.g-.491f)+.403f*weave+.067f*crossing)*field;
        float grain = finish == 1 ? .584f : 1.f;
        mat *= 1.f+grain*mix(tuft,lint,closeUp);
        h = grain*(.00286f*weave+.00038f*twill*detail+.00039f*crossing*field);
        if (finish == 4) {
            float course = cos(p.y*271.f);
            float yarn = (.55f*sin(p.z*192.f+2.f*course)+.45f*course)*detail;
            mat *= .991f+.201f*yarn;
            h += .0025f*yarn;
        }
        rough = finish == 1 ? .522f : .843f;
        coat = finish == 1 ? .136f : 0.f;
        sheen = finish == 1 ? .084f : .236f;
    } else if (finish == 10 || finish == 11) {
        float3 timber = finish == 11 ? p.zyx : p;
        float2 pos = timber.xy + float2(.341f+.015f*sin(timber.z*7.f),.194f+.009f*cos(timber.z*9.f));
        float arc = length(pos*float2(1,1.387))*163.f+broad.r*9.4f+1.73f*down.g;
        float rings = sin(arc)+.35f*sin(arc*2.09f)+.17f*sin(arc*4.018f);
        float lines = pow(.5f+.5f*sin(arc),6.f);
        float across = length(pos*float2(1,1.344))*61.5f+broad.r*6.f+.71f*down.b;
        float grain = .082f*sin(across)+.049f*sin(1.62f*across+.58f);
        float depth = field*(1.f-.68f*detail);
        float cut = abs(finish == 11 ? plane.x : plane.z);
        mat *= 1.f+depth*grain*(axle ? 1.49f : 1.f);
        mat *= 1.026f+detail*(.078f*rings+.31f*(canvas.b-.48f))+.29f*(broad.g-.514f)-.093f*cut;
        mat *= mix(float3(1),float3(.783,.714,.628),lines*detail);
        h = (.000672f*rings+.00038f*lines+.0017f*broad.r)*detail+.0073f*grain*depth;
        rough = .554f+.088f*cut;
        coat = .127f;
    } else if (finish == 2) {
        float brush = sin(420.f*(p.y+.36f*p.z)+2.6f*canvas.b)*closeUp;
        rough = .271f+.146f*(canvas.b-.463f)+.17f*(broad.g-.427f)+.036f*brush;
        metal = .723f;
        gloss = .062f;
        h = .00037f*canvas.b*detail+.000084f*brush;
        mat *= 1.f+.15f*(broad.g-.43f)+.033f*brush;
    } else if (finish == 9 || finish == 13) {
        rough = .16f;
        gloss = .051f;
        coat = .386f;
        float3 ray = reflect(-v,n);
        float shine = smoothstep(.936f,.998f,dot(ray,normalize(float3(.52,.31,.69))));
        light = float3(.021,.024,.027)*smoothstep(.16f,.66f,ray.y)+float3(.39,.41,.449)*shine;
        light += float3(.465,.408,.322)*smoothstep(.873f,.931f,raw.b);
    } else if (finish == 16) {
        float pores = fibres.b-.493f, dimple = canvas.b-.5f;
        mat *= .983f+detail*(.174f*pores+.096f*dimple+.129f*(broad.r-.48f));
        mat += float3(.009,.003,.002)*saturate(.34f-raw.b);
        coat = species == 8 ? .03f : .194f;
        rough = (species == 8 ? .58f : .38f)+.072f*dimple;
        gloss = species == 8 ? .031f : .052f;
        h = detail*(.000527f*pores+.00029f*dimple);
    } else if (finish == 15) {
        float growth = dot(p,float3(.32,1,.3));
        float grain = bird ? 442.f*(p.z+.36f*abs(p.x)) : 316.f*growth;
        float horn = sin(grain+.53f*sin(149.f*p.y)+5.f*broad.r);
        float polish = .612f*(broad.r-.5f)+.22f*(canvas.b-.5f)+.093f*horn;
        mat *= 1.f+detail*.32f*polish;
        rough = .424f+polish*.104f;
        gloss = .046f;
        h = detail*(.00032f*polish+.00021f*(fibres.b-.5f));
        coat = .168f;
    } else if (finish == 14) {
        float enamel = smoothstep(.52f,.88f,raw.g);
        float tongue = smoothstep(.39f,.779f,raw.r)*(1.f-enamel);
        float stipple = fibres.b-.5f;
        mat *= .964f+.089f*enamel+detail*(.095f*stipple+.075f*(broad.g-.5f))*tongue;
        rough = .575f-.177f*tongue-.261f*enamel+.046f*stipple;
        gloss = .018f+.019f*tongue+.039f*enamel;
        coat = .194f*tongue+.14f*enamel;
        h = detail*.00018f*tongue*stipple;
    } else if (finish == 8 || finish == 6) {
        float lens = .241f+1.221f*saturate(dot(v,n));
        float fluting = sin(312.f*p.y)*sin(206.f*p.x)*closeUp;
        light = raw.g > .37f ? float3(1,.575,.136)*lens : float3(1,.041,.012)*lens*(.149f+.025f*fluting);
        rough = .207f;
        gloss = .068f;
        coat = .51f;
        h = .00024f*fluting;
    } else {
        // Scratches through the clear coat reveal stained wood below.
        float wear = smoothstep(.682f,.84f,canvas.a*.62f+.38f*broad.g);
        mat = mix(mat,float3(.666,.411,.254),wear*.741f*detail);
        rough = .325f+.372f*wear;
        coat = .54f;
        h = .0005f*canvas.b-.0014f*wear;
    }

    // Baked part occlusion supplies the dark seams and the hat shadow.
    // The direct and sky terms are linear. The caller handles output mapping.
    n = kartRelief(i.p,n,h);
    float3 rgb = pow(max(mat,0.f),float3(2.18));
    float3 sun = f.sun.xyz;
    float3 ray = reflect(-v,n);
    float3 bounce = mix(float3(.269,.167,.106),localBounce,.67f);
    float hemi = .14f+.86f*saturate(n.y*.5f+.5f);
    float3 indirect = hemi*float3(.237,.281,.452)*(.46f+.54f*skyExposure)+bounce*(1.05f-.49f*n.y)+float3(.057,.033,.021);
    float3 direct = float3(2.816,1.896,1.188)*saturate(dot(sun,n))*vis;
    float3 card = float3(.774,.66,.463)*smoothstep(.78f,.978f,dot(ray,float3(-.51,.72,.47)));
    float3 sky = mix(bounce+float3(.124,.089,.072),float3(.53,.66,.98)+card,smoothstep(-.081f,.14f,ray.y));
    float above = (i.p.y-f.kart.y)*(1.62f/.62f);
    float lower = .71f+.29f*smoothstep(.04f,.766f,above);
    float occlusion = (.832f+.21f*max(0.f,plane.y))*mix(lower,1.f,smoothstep(5.f,9.f,distance(i.p,f.eye.xyz)*1.62f));
    float3 lit = rgb*(indirect+direct)*occlusion*(1.f-.69f*metal);
    float penumbra = smoothstep(.08f,.93f,ao);
    float3 top = normalize(float3(-.783,.595,.283));
    float glow = pow(saturate(.83f*dot(n,top)+.15f),2.f);
    float broadLobe = pow(saturate(dot(ray,top)),mix(118.f,4.5f,rough));
    float3 skylight = float3(.517,.642,.881), warm = float3(1,.59,.261);
    float3 f0 = mix(float3(gloss),rgb,metal);
    float fresnel = edge*edge*edge;
    lit += rgb*(.031f+.57f*skylight*glow+.076f*n.y+.14f*saturate(n.y));
    lit += skylight*broadLobe*(.024f+.921f*metal+.181f*coat)*(.961f-rough);
    lit += kartSpec(n,v,sun,rough,f0)*float3(3.78,2.511,1.46)*vis;
    lit += sky*f0*(metal*.79f+.086f+.286f*fresnel)*(1.14f-rough*.74f);
    if (sheen>0) {
        float3 fibreGlow = mix(float3(.873,.891,1),float3(1,.724,.436),vis);
        float back = pow(saturate(dot(-v,sun)),3.f)*vis;
        float halo = pow(edge,2.12f)*(.061f+.476f*back+.613f*saturate(dot(n,sun))*vis+.321f*glow);
        lit += fibreGlow*(.62f+sqrt(rgb))*sheen*(halo+float3(.019,.018,.016)*(.68f+.33f*n.y));
        lit += pow(rgb,float3(.671))*(.071f+.127f*back+.182f*glow)*sheen;
    }
    lit += coat*(sky*(.015f+.136f*fresnel)+float3(.044,.039,.037)*kartSpec(n,v,sun,.165f,float3(.21))*vis);
    float velvet = pow(saturate(dot(n,normalize(float3(.717,.313,-.717)))),4.f);
    float shine = pow(saturate(dot(ray,normalize(float3(-.519,.786,-.337)))),mix(72.f,8.f,rough));
    lit += warm*velvet*(.19f*rgb+.031f*sheen)+shine*warm*(.033f+.13f*coat+.27f*metal);
    float3 soft = normalize(mix(v,normalize(float3(-.693,.461,.493)),.405f));
    float key = saturate(dot(soft,n));
    float fill = (.661f+.339f*penumbra)*(1.f-.64f*vis)*key*key;
    lit += float3(.68,.484,.293)*fill*(rgb*(1.f-metal*.73f)+.029f*sheen);
    lit += kartSpec(n,v,soft,rough,rgb*.15f+gloss)*fill*float3(.82,.684,.552)*.711f;
    lit *= mix(finish == 5 || finish == 9 || finish == 13 ? .671f : .382f,1.04f,penumbra);
    if (axle) lit *= 1.f-.549f*(1.f-smoothstep(.002f,.164f,above));

    if (finish == 13 || finish == 9) {
        // The cornea gets its own transparent draw. Preserve the dark,
        // recessed pupil and the warm iris fibres underneath the lens.
        if (finish == 13) {
            float radial = smoothstep(.126f,.364f,raw.r);
            float3 pupil = float3(.0031,.00167,.0013)+float3(.0038,.0031,.0027)*saturate(n.y+.1f);
            float3 amber = pow(raw*float3(1.141,1.104,.934)+float3(.048,.021,.012),float3(2.18));
            float3 milk = float3(.63,.57,.41)*smoothstep(.62f,.951f,raw.b);
            float3 iris = mix(pupil,amber*(.366f+.632f*saturate(.39f-.928f*plane.y)),radial);
            lit = lit*float3(.262,.185,.126)+iris+milk;
            light *= .103f+.732f*smoothstep(.861f,.988f,raw.g);
        } else {
            lit *= 1.f-.183f*smoothstep(.049f,.089f,length(p.xy))-.156f*smoothstep(.029f,.086f,p.y);
            light *= .32f;
        }
    }
    // Sky reflected along the curved enamel and tiny convex lamp covers.
    if (finish == 6 || finish == 8 || (finish == 2 && !axle)) {
        float horizon = smoothstep(-.12f,.19f,ray.y);
        float3 environment = mix(float3(.137,.071,.035),float3(.42,.66,1.03),horizon);
        float accent = pow(saturate(dot(ray,normalize(float3(.23,.793,-.58)))),38.f);
        lit += (environment*.042f+accent*float3(.96,.85,.64))*(.42f+.58f*penumbra);
    }
    return max(float3(0),lit+light);
}
