#pragma once

// The two entries on Loop Road share one continuous material. The other
// sheets use the same height datum and different local east/south bounds.
static inline float2 plateauUV(float2 p,float style) {
    if (style==-14.f) return p/16384.f+.5f;
    if (style==-15.f) return p/32768.f+.5f;
    return (p+float2(20480,28672))/40960.f;
}

static inline float3 plateauSky(float3 ray,constant Frame& f) {
    float h=max(0.f,ray.y);
    float front=saturate(dot(ray,f.sun.xyz));
    float3 pale=mix(float3(.483,.679,.968),float3(1.362,1.106,.719),pow(front,6.f));
    float3 blue=mix(float3(.045,.308,.726),float3(.017,.096,.269),smoothstep(.25f,.91f,h));
    float3 sky=mix(pale,blue,smoothstep(-.05f,.392f,h));
    float2 st=ray.xz/(.171f+h)*float2(2.11f,2.95f)+float2(.00198,-.0011)*f.clock.x;
    float billow=.481f*airNoise(st)+.272f*airNoise(st*1.92f)+.131f*airNoise(st*4.17f)
                +.071f*airNoise(st*8.64f)+.045f*airNoise(st*26.4f);
    float crest=smoothstep(.534f,.66f,billow)*smoothstep(.004f,.115f,h);
    float3 cloud=mix(float3(.581,.683,.824),float3(1.585,1.496,1.316),smoothstep(.561f,.712f,billow));
    sky=mix(sky,cloud,.879f*crest);
    return sky+float3(1.15,.768,.384)*pow(front,49.f)+float3(14.,10.,6.)*smoothstep(.99951f,.9998f,front);
}

static inline float3 plateauAir(float3 c,float d,float3 ray,constant Frame& f) {
    float sun=saturate(dot(ray,f.sun.xyz));
    float far=smoothstep(3400.f,26700.f,d);
    float3 haze=mix(float3(.107,.173,.365),float3(.381,.529,.841),.76f*far);
    haze=mix(haze,float3(1.012,.709,.445),pow(sun,6.f)*.71f);
    float fog=1.f-exp2(-d*(.000038f+.000021f*sun*sun));
    if (f.race.x==-16.f) {
        haze=mix(haze,float3(.081,.149,.326),.55f*(1.f-.68f*far));
        fog*=.81f;
        // Keep air between the successive ridges of the inner gorge.
        float low=1.f-smoothstep(-1360.f,-25.f,f.eye.y + ray.y*d);
        fog=1.f-(1.f-fog)*exp2(-.000031f*d*low);
    }
    c=mix(c,haze,fog);
    // At Wupatki the San Francisco Peaks are 32 km away. Fade to
    // the sky at the actual 32 m survey edge, including from free flight.
    if (d>10200.f) {
        float4 extent=f.race.x==-14.f ? float4(-40960,-40960,32768,16384)
                      :f.race.x==-15.f ? float4(-45056,-40960,40960,32768)
                                        :float4(-53248,-49152,53248,36864);
        float2 p=f.eye.xz+ray.xz*d;
        float2 gap=min(p-extent.xy,extent.zw-p);
        float outer=max(1.f-smoothstep(64.f,6980.f,min(gap.x,gap.y)),smoothstep(35100.f,52600.f,d));
        c=mix(c,plateauSky(ray,f),outer);
    }
    return c;
}

// Eroded bands are keyed to absolute height, so a ledge continues across
// neighbouring triangles and survives a change in tessellation. The palette
// and contacts are art direction. This is not a mapped formation inventory.
static inline float3 plateauWall(float3 p,float3 ledge,float3 run,float3 chip,float front) {
    float bed=p.y+2100.f+.008f*p.x-.011f*p.z+8.7f*(run.r-.48f)+3.8f*(chip.g-.5f);
    float breakup=.62f*(ledge.b-.5f)+1.83f*(run.g-.5f)+.92f*(chip.r-.5f);
    bed+=breakup*16.8f;
    float edge=max(5.2f,fwidth(bed)*1.32f);
    float3 wall=mix(float3(.153,.073,.089),float3(.381,.186,.112),smoothstep(761.f,864.f,bed));
    wall=mix(wall,float3(.511,.317,.174),smoothstep(968.f-edge,968.f+edge,bed));
    wall=mix(wall,float3(.346,.169,.127),smoothstep(1085.f-edge,1085.f+edge,bed));
    wall=mix(wall,float3(.624,.413,.268),smoothstep(1221.f-edge,1221.f+edge,bed));
    wall=mix(wall,float3(.494,.128,.057),smoothstep(1312.f-edge,1312.f+edge,bed));
    wall=mix(wall,float3(.652,.247,.092),smoothstep(1461.f-edge,1461.f+edge,bed));
    wall=mix(wall,float3(.531,.179,.091),smoothstep(1660.f-edge,1660.f+edge,bed));
    wall=mix(wall,float3(.425,.107,.061),smoothstep(1814.f-edge,1814.f+edge,bed));
    wall=mix(wall,float3(.822,.545,.33),smoothstep(1884.f-edge,1884.f+edge,bed));
    wall=mix(wall,float3(.595,.306,.176),smoothstep(1998.f-edge,1998.f+edge,bed));
    wall=mix(wall,float3(.745,.534,.319),smoothstep(2086.f-edge,2086.f+edge,bed));
    // Broad benches break into smaller, harder shelves. Filter in world
    // metres per pixel so a thin seam fades away before it can shimmer.
    float footprint=fwidth(bed);
    float ridge=.349f*bed+.634f*(chip.b-.5f)+1.73f*(run.g-.5f)
               +1.67f*sin(.085f*bed)+1.49f*sin(.129f*bed);
    float layer=.5f+.5f*cos(ridge);
    float end=smoothstep(.41f,.64f,run.r+.36f*(ledge.b-.46f));
    float line=pow(layer,3.f)*(1.f-smoothstep(1.25f,5.86f,footprint));
    float ledgeLight=smoothstep(.12f,.91f,sin(ridge))*(1.f-smoothstep(1.f,5.5f,footprint));
    wall*=1.f+front*(.195f*ledgeLight+.073f*end);
    float seam=smoothstep(.35f,.69f,run.r+.49f*(chip.b-.52f));
    float cuts=1.f-(.285f+.183f*end)*line*front-.442f*smoothstep(.498f,.696f,run.b)*front;
    float chips=clamp(.895f+.28f*seam+.82f*breakup,.376f,1.291f);
    return wall*cuts*chips*(.68f+ledge.b*.63f+.56f*(chip.r-.5f));
}

static inline float3 plateauGround(float3 p,thread float3& n,float d,float3 tint,float3 grain,float3 dust,
                                    float style,texture2d<float> stone,texture2d<float> habitat,
                                    texture2d<float> tufts,texture2d<float> walls,texture2d<float> roots,float3 sun,
                                    thread float& projected) {
    float2 st=plateauUV(p.xz,style);
    float field=1.f-smoothstep(.466f,.5f,max(abs(st.x-.5f),abs(st.y-.5f)));
    float4 light=walls.sample(clampLinear,st);
    float2 along=light.rg*2.f-1.f;
    float3 terrain=float3(along.x,sqrt(max(.02f,1.f-dot(along,along))),along.y);
    float weightMap=field*smoothstep(108.f,570.f,d);
    n=normalize(mix(n,terrain,.935f*weightMap));
    float reach=field*smoothstep(18.f,72.f,d);
    projected=mix(1.f,mix(.042f,1.f,mix(light.a,light.b,smoothstep(.225f,.411f,sun.y))),reach);
    float3 weight=n*n;
    weight*=weight;
    weight/=max(.01f,weight.x+weight.y+weight.z);
    // Stagger the windward and side faces. The far walls span hundreds
    // of copies of a stone sample. Bend its coordinates before the three
    // projections so every wall has a different cut through the same rock.
    float3 outcrop=p;
    if (style==-16.f) {
        float3 broad=sin(p*float3(.0051f,.0043f,.0063f)+p.zxy*float3(-.0094f,.0061f,.0104f));
        float3 cut=sin(p.zxy*float3(.042f,.0106f,.0531f)+p*float3(.0127f,.0191f,-.0223f)+broad);
        outcrop+=float3(38.f,7.9f,29.f)*broad+float3(6.4f,2.6f,7.6f)*cut;
    }
    float3 ledge=bendStrata(stone,outcrop*float3(.0031,.0167,.0031),weight);
    float3 flank=outcrop;
    if (style==-16.f) {
        flank+=float3(37.f,16.f,30.f)*(ledge.gbr-.48f);
        flank.xz+=.203f*float2(-outcrop.z,outcrop.x);
    }
    float3 face=bendStrata(stone,flank*float3(.0179,.0044,.0179),weight);
    float3 chip=bendStrata(stone,outcrop*float3(.074,.128,.074),weight);
    float4 land=habitat.sample(clampLinear,st);
    float high=smoothstep(-527.f,-45.f,p.y);
    land=mix(float4(.056+.42*high,.454,.5,.0),land,field);
    float slope=1.f-smoothstep(.45f,.959f,n.y);
    float heat=saturate(.53f+1.14f*(ledge.g-.5f)+.87f*(face.b-.51f)+.72f*(land.g-.47f));
    float3 floor=mix(float3(.172,.082,.036),float3(.573,.382,.183),heat);
    float3 rock=mix(float3(.452,.262,.156),float3(.814,.62,.413),heat);
    float canopy=saturate(land.r*.83f+.21f*tint.x);
    float3 moss=mix(float3(.095,.099,.026),float3(.28,.307,.062),heat);
    float3 woods=mix(float3(.032,.067,.042),float3(.166,.183,.048),saturate(.53f+.93f*(chip.g-.51f)+.71f*(face.r-.5f)));
    float open=1.f-smoothstep(.09f,.64f,canopy);
    float3 straw=mix(float3(.211,.131,.069),float3(.648,.421,.186),heat);
    float basalt=0.f;
    if (style==-15.f) {
        float cone=1.f-smoothstep(630.f,1340.f,length((p.xz-float2(-3760,12432))*float2(.93,1.08)));
        float rust=smoothstep(207.f,318.f,p.y+127.f*(face.r-.53f))*cone;
        basalt=max(saturate(land.a*1.62f),cone*.635f);
        float3 lava=mix(float3(.037,.029,.036),float3(.189,.106,.073),heat);
        lava=mix(lava,float3(.486,.104,.047)*(.64f+.75f*face.g),rust);
        // Preserve the broad pale islands between the Painted Desert
        // drainages. NIR separates the brush, visible luma picks up the
        // transition from ochre cinders to the straw-coloured road flats.
        float wash=smoothstep(.348f,.617f,land.g+.328f*(ledge.b-.48f));
        float3 grass=mix(straw,float3(.482,.156,.084),smoothstep(.49f,.694f,ledge.b)*.62f);
        grass*=mix(float3(.76,.69,.71),float3(1.32,1.39,1.48),wash);
        floor=mix(grass,floor,high*.764f);
        floor=mix(floor,lava,basalt);
        rock=mix(float3(.591,.196,.097),lava,basalt);
        canopy*=1.f-rust*.79f;
    } else if (style==-16.f) {
        rock=plateauWall(p,ledge,face,chip,slope);
        // The gentler ground picks up scree and brush. Saturation and
        // brightness follow the aerial relief, with the strongest red
        // reserved for exposed rock. Keep the pale shoulders between cuts.
        float burial=1.f-smoothstep(-258.f,-26.f,p.y);
        float apron=(1.f-smoothstep(.072f,.626f,slope))*burial;
        float luma=dot(rock,float3(.3,.55,.15));
        float3 rubble=luma*float3(1.285,1.015,.754);
        float dusting=saturate(.34f+2.4f*(ledge.r-.44f)+.66f*(land.g-.45f));
        rock=mix(rock,mix(float3(.295,.251,.149),rubble,dusting),.74f*apron);
        float broken=clamp(1.f+1.62f*(face.g-.491f)+.92f*(ledge.g-.473f),.454f,1.58f);
        rock*=mix(1.f,broken,.66f*burial);
        float flare=dot(n,sun);
        float cut=(1.f-smoothstep(.028f,.322f,flare));
        projected*=1.f-.873f*burial*cut;
        float shelf=1.f-smoothstep(-99.f,47.f,p.y+33.f*(face.r-.43f));
        floor=mix(floor,rock,shelf);
        canopy*=1.f-.963f*shelf;
        floor=mix(floor,float3(.22,.154,.073),.44f*shelf*(1.f-slope)*smoothstep(.43f,.57f,chip.g));
    } else {
        float bed=p.y+.012f*p.x-.009f*p.z+1.2f*sin(p.x*.026f-.014f*p.z)+chip.b*.74f;
        float band=.41f+.31f*cos(bed*.861f)+.29f*chip.b;
        float notch=smoothstep(.27f,.91f,cos(bed*1.722f))*(1.f-smoothstep(.54f,2.18f,fwidth(bed)));
        rock=mix(float3(.284,.171,.126),float3(.865,.689,.468),band);
        rock*=.85f-.34f*notch+.39f*face.r;
        canopy=saturate(canopy*1.19f+.089f);
    }
    float2 uv=p.xz/92.f+float2(.00391,-.00327)*p.y;
    float4 tufts0=tufts.sample(repeatLinear,uv);
    float4 tufts1=tufts.sample(repeatLinear,float2(.83*uv.x+.56*uv.y,.83*uv.y-.56*uv.x)*.403f);
    float patch=saturate(.38f+1.22f*(face.g-.479f)+.64f*(ledge.b-.51f));
    float3 ground=mix(floor,moss,.716f*canopy*patch*(1.f-basalt));
    float close=1.f-smoothstep(126.f,1110.f,d);
    float distant=smoothstep(80.f,262.f,d);
    float bunch=smoothstep(.105f,.62f,tufts0.r+.41f*tufts1.r+.33f*(patch-.5f));
    float stain=saturate((canopy-.10f)*1.3f+.127f*high);
    float cover=saturate(stain*(.771f+.234f*bunch+.32f*(face.g-.548f)));
    ground=mix(ground,woods,cover*mix(.234f,1.f,distant));
    ground*=1.f-.32f*close*tufts0.b-.13f*tufts1.b;
    ground=mix(ground,straw,.51f*tufts0.a*(1.f-basalt)*close*open);
    ground=mix(ground,rock,slope);
    ground=mix(ground,floor*(.88f+.32f*dust.r),tint.y*.85f);
    ground*=.7f+.63f*chip.g+.72f*(grain.r-.53f)+.38f*(dust.g-.463f);
    ground*=clamp(1.61f-1.32f*land.b,.31f,1.195f);
    if (style==-15.f) {
        // Loop Road. Keep the contact field stationary on the slope as
        // the directional shadows and the fine ground inserts fade out.
        float2 uv=(p.xz-float2(-11008.f,8192.f))/float2(15360.f,6400.f);
        float2 edge=min(uv,1.f-uv)*float2(15360.f,6400.f);
        float blend=smoothstep(0.f,224.f,min(edge.x,edge.y));
        float2 shade=roots.sample(clampLinear,uv).rg;
        // Juniper clusters end at 761 m. Pines end at 1140 or 1270 m.
        // Allow for the furthest tree from the centre of each draw.
        float juniper=shade.r*(1.f-smoothstep(504.f,686.f,d));
        float pine=shade.g*(1.f-smoothstep(793.f,1068.f,d));
        float shelter=max(juniper,pine)*blend*smoothstep(42.f,158.f,d);
        ground*=1.f-.54f*shelter;
        projected*=1.f-.72f*shelter;
    }
    if (style==-16.f || style==-14.f) {
        float ridge=max(slope,.64f*(1.f-smoothstep(-283.f,31.f,p.y)));
        float cleft=smoothstep(.41f,.69f,face.b+.43f*(chip.g-.5f)+.39f*(land.b-.51f));
        float mossy=smoothstep(.414f,.652f,tufts1.g+.67f*(ledge.r-.48f)+.26f*(face.g-.5f));
        float scree=(1.f-smoothstep(.2f,.62f,slope))*mossy*smoothstep(-1070.f,-260.f,p.y);
        ground=mix(ground,float3(.15,.116,.074),scree*ridge*.48f);
        ground*=1.f-.37f*ridge*cleft;
        n=normalize(n+ridge*.27f*float3(face.b-.5f,chip.b-.51f,face.g-.48f));
    }
    if (style==-14.f) {
        // Keep a short, soft shadow under the roots and recessed beds.
        // The area between the two approaches is lit in real time nearby.
        float2 uv=(p.xz-float2(-992,1280))/1536.f;
        float fade=1.f-smoothstep(.43f,.498f,max(abs(uv.x-.5f),abs(uv.y-.5f)));
        float contact=habitat.sample(clampLinear,uv).a*fade;
        float far=smoothstep(36.f,129.f,d);
        float block=far*contact;
        float scar=smoothstep(.268f,.663f,ledge.g+.73f*(face.b-.50f)+.54f*(chip.g-.5f));
        float apron=far*smoothstep(.068f,.568f,slope);
        float stain=tufts1.g+.61f*tufts0.g+.73f*(chip.g-.48f)+.28f*canopy;
        float scrub=smoothstep(.27f,.64f,stain)*far*(1.f-.61f*slope);
        ground=mix(ground,mix(float3(.079,.069,.039),float3(.186,.169,.052),scar),scrub*.78f);
        ground*=1.f-.53f*block-.32f*apron*(1.f-scar);
        projected*=1.f-.68f*block;
        // Bridge the last visible crowns with the near-infrared cover.
        float endTrees=smoothstep(571.f,1076.f,d);
        float grove=smoothstep(.167f,.576f,canopy+.176f*(tufts1.r-.43));
        float4 groveTex=tufts.sample(repeatLinear,float2(uv.y-.34*uv.x,-uv.x-.34*uv.y)*.47f);
        float dapples=.36f+.21f*bunch+.53f*tufts0.g+.204f*chip.b+.418f*groveTex.r;
        float3 forest=mix(float3(.038,.069,.033),float3(.123,.168,.084),tufts1.g);
        ground=mix(ground,forest*dapples,endTrees*grove*(1.f-.73f*slope));
    }
    if (style==-16.f) {
        // A narrow brush line follows the measured cover on the benches
        // where the rock face steps back. Use an extra rotated projection
        // to keep the flecks of sage out of the flat, recessed shadows.
        float fall=1.f-smoothstep(.111f,.541f,slope);
        float level=1.f-smoothstep(-245.f,-57.f,p.y);
        float sage=land.r*fall*level;
        float clump=tufts1.g+.87f*tufts0.r+.61f*(chip.g-.5f)+.48f*(face.g-.46f);
        float speck=smoothstep(.084f,.48f,sage*(.821f+1.46f*clump));
        float3 shrub=mix(float3(.081,.086,.037),float3(.215,.173,.082),saturate(.91f-.64f*clump));
        ground=mix(ground,shrub*(.51f+chip.g),speck*.79f);
        // The alpha channel gives signed distance to the surveyed river
        // banks, in metres. The wet flag on a distant ground vertex can
        // cover a whole hillside when the terrain tessellation coarsens.
        float bank=(land.a-.5f)*72.f;
        float edge=clamp(.81f*fwidth(bank),2.f,6.f);
        float wet=smoothstep(-edge,edge,bank)*smoothstep(.58f,.914f,n.y);
        float shallows=1.f-smoothstep(0.f,18.f,bank+8.f*(face.g-.5f));
        float3 river=mix(float3(.052,.155,.126),float3(.302,.258,.155),.81f*shallows);
        float glint=airNoise(p.xz*.029f+.86f*ledge.gb);
        river*=.68f+.57f*glint+1.12f*(chip.r-.47f);
        ground=mix(ground,river,wet);
        n=mix(n,float3(0,1,0),wet*.94f);
    }
    n=normalize(n+close*.106f*(chip-.51f)+.07f*(face-.5f));
    return max(.008f,ground);
}
