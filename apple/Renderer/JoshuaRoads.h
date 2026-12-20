#pragma once
// Metal translation of the Joshua Tree road surfaces and survey-space
// markings in web/gpu/runtime/country.wgsl. Use metres throughout, even
// with the Skull Rock origin. Keep IDs aligned with fieldWay's low bits.
static float roadSquare(float v) { return v*v; }
// Faded dividers. Segment ends are surveyed in the same local metres as
// the pavement. The extent across each bay is signed toward the lane.

static float bays(float2 p, float2 start, float2 end, float count, float depth, float slant, float4 grad) {
    const auto axis=end-start;
    const auto l=length(axis);
    const auto unit=axis/l;
    const auto offset=p-start;
    const auto side=dot(offset,float2(-unit.y,unit.x))*sign(depth);
    if(side<0.||side>abs(depth)){return 0.;}
    const auto dir=unit-slant*sign(depth)*float2(-unit.y,unit.x);
    const auto pixel=clamp((abs(dot(grad.xy,dir))+abs(dot(grad.zw,dir)))*.54,.009,.45);
    const auto u=dot(offset,unit)-side*slant;
    const auto gap=l/count;
    const auto d=abs(u-gap*clamp(round(u/gap),0.,count));
    return (1.-smoothstep(.043-pixel,.058+pixel,d))*min(1.,.112/pixel);
}
// Approach paint follows the curve out of the existing centreline.
// The low concrete aprons extend a little beyond the shade decks.

static float thinLine(float d, float r, float pixel) {
    return (1.-smoothstep(r-pixel,r+pixel,abs(d)))*min(1.,r*1.53/pixel);
}

static float3 plazaMark(float2 xz, float2 t, float4 grad, float3 base, float age, float grit) {
    const auto axis=float2(t.y,-t.x);
    const auto q=float2(dot(xz,t),dot(xz,axis));
    const auto e=float4(dot(grad.xy,t),dot(grad.xy,axis),dot(grad.zw,t),dot(grad.zw,axis));
    const auto dx=clamp(.56*(abs(e.x)+abs(e.z)),.008,.46);
    const auto dz=clamp(.56*(abs(e.y)+abs(e.w)),.008,.56);
    const auto a=q.x;const auto b=q.y;
    const auto curb=smoothstep(-79.,-38.,b)*(1.-smoothstep(21.,68.,b));
    const auto seam=thinLine(abs(fract((b+.418)/3.76)-.5)*3.76,.012,dz);
    const auto scored=thinLine(abs(fract((a+1.)/3.755)-.5)*3.755,.011,dx);
    const auto apron=max(max(-1.-a,a-12.85),max(-15.59-b,b-14.58));
    const auto carport=1.-smoothstep(-.06,.08,apron);
    const auto concrete=float3(.408,.373,.332)*(.68+.42*grit+.774*base.r)*(1.-.375*max(seam,scored));
    auto asphalt=mix(base*1.138,concrete,carport);
    const auto yellow=mix(.945,-1.,smoothstep(-65.,-46.,b))+
        1.904*smoothstep(24.,46.,b);
    const auto leftStripe=thinLine(abs(a-yellow)-.132,.06,dx);
    const auto white=float3(.749,.732,.659);
    const auto ochre=float3(.893,.487,.039);
    const auto split=(1.-smoothstep(-62.27,-62.14,b))+smoothstep(40.,40.14,b);
    asphalt=mix(asphalt,ochre,leftStripe*age*split);
    const auto opening=saturate((b+62.24)/15.62);
    const auto stripes=thinLine(abs(a-yellow)-(.227+1.415*opening),.083,dx);
    const auto inside=step(abs(a-yellow),.227+1.415*opening);
    const auto hatch=thinLine((fract((b-abs(a-yellow)*.48)/1.9)-.5)*1.9,.097,dz);
    auto paint=max(stripes,inside*hatch)*step(-62.23,b)*step(b,-45.51);
    const auto sep=5.085+1.419*opening;
    const auto entrance=thinLine(a-sep,.074,dx)*step(-61.,b)*step(b,-46.);
    paint=max(paint,entrance);
    const auto edge=thinLine(a+6.988,.064,dx)*step(-32.,b)*step(b,27.);
    paint=max(paint,edge);
    const auto staff=bays(q,float2(-20.9,-24.1),float2(-20.9,5.77),9.,-4.878,.539,e);
    const auto entryMark=thinLine(a+11.48,.053,dx)*step(-24.87,b)*step(b,5.77);
    const auto crosswalk=thinLine((fract((a-.064)/.826)-.5)*.826,.224,dx)*
        step(-20.61,a)*step(a,.01)*step(abs(b-1.1),1.191);
    paint=max(paint,max(staff,max(crosswalk,entryMark)));
    // Return to the highway edge markings as the bypass diverges.
    const auto outer=abs(a-.94-1.981*curb)-3.26-11.003*curb;
    paint=max(paint,thinLine(outer,.059,dx)*smoothstep(24.,49.,abs(b+8.)));
    return mix(asphalt,white,clamp((.453+.853*age)*paint,0.,1.));
}
// Long, narrow road stencil as seen from the incoming lane. Draw from
// distances to the skeleton of each stroke so it can wear with the tar.

static float paintedSegment(float2 p, float2 a, float2 b) {
    const auto dir=b-a;
    return length(p-a-dir*saturate(dot(p-a,dir)/dot(dir,dir)));
}
// Angled stalls flank a break in the row at the Bajada trailhead.
// Preserve a clear aisle beside the two blue wheelchair markings.

static float3 bajadaPaint(float2 p, float4 grad, float3 base, float age) {
    const auto px=clamp(.61*(length(grad.xy)+length(grad.zw)),.012,.516);
    const auto q=float2(p.x-.035*p.y,p.y);
    const auto white=max(bays(q,float2(-.28,-26.7),float2(-.28,-13.5),4.,5.12,.66,grad),
                                                            bays(q,float2(-.28,10.36),float2(-.28,26.86),5.,5.12,.66,grad));
    const auto slope=q.y+.66*(q.x+.28);
    const auto rim=thinLine(q.x+.356,.056,px)*max(step(10.36,slope)*step(slope,26.86),step(-26.7,slope)*step(slope,-13.5));
    auto out=mix(base,float3(.887,.854,.748),max(white,rim)*age);
    const auto blue=float3(.019,.09,.487);
    const auto line=min(abs(slope+13.5),abs(slope-10.36));
    const auto side=abs(q.x+2.73);
    if(line<3.7&&side<2.53){
        const auto border=max(thinLine(side-2.3,.087,px),thinLine(line-3.285,.09,px));
        const auto aisle=max(abs(line-1.615)-1.62,side-2.316);
        const auto inside=select(0.,1.,(slope< -9.7&&slope> -13.5)||(slope>7.05&&slope<10.36));
        const auto hatching=thinLine(fract(.967*(q.y-.43*q.x))-.5,.066,px)*step(aisle,.0);
        out=mix(out,blue,max(border,hatching)*inside*age);
    }
    const auto d=select(q-float2(-3.19,-13.23),q-float2(-3.19,13.94),q.y>0.);
    const auto st=float2(.554*d.x+.832*d.y,-.832*d.x+.554*d.y);
    const auto tile=max(abs(st.x),abs(st.y));
    if(tile<1.38){
        const auto shape=1.-smoothstep(.921-px,.921+px,tile);
        const auto hoist=st-float2(-.212,.216);
        const auto rimRing=select(9.,abs(length(hoist)-.464),hoist.x< -.113||hoist.y>.067);
        const auto back=paintedSegment(st,float2(-.171,-.357),float2(-.073,.064));
        const auto seat=paintedSegment(st,float2(-.083,.064),float2(.346,.064));
        const auto foot=paintedSegment(st,float2(.346,.064),float2(.554,.514));
        const auto tip=paintedSegment(st,float2(.554,.514),float2(.686,.448));
        const auto elbow=paintedSegment(st,float2(-.149,-.223),float2(.251,-.223));
        const auto stripes=thinLine(min(min(foot,back),min(tip,min(elbow,min(seat,rimRing)))),.069,px);
        const auto head=1.-smoothstep(.163-px,.163+px,length(st-float2(-.224,-.584)));
        out=mix(out,mix(blue,float3(.976,.938,.803),max(head,stripes)),shape*age);
    }
    return out;
}


static float stopMark(float2 st, float pixel) {
    const auto t=st*float2(2.,.849);
    const auto dx=t.x-1.51;
    const auto arc=abs(length(float2(max(0.,abs(t.x-.486)-.083),max(0.,abs(t.y)-.567)))-.257);
    const auto r=abs(abs(t.y-.433)-.387);
    const auto p=min(max(abs(dx+.269),abs(t.y)-.812),
                                max(-dx+.047,abs(length(float2(dx-.041,t.y-.433))-.377)));
    const auto end=max(abs(dx+.114)-.171,r);
    const auto bar=min(max(abs(t.y-.803),abs(t.x+.532)-.375),max(abs(t.x+.532),abs(t.y)-.819));
    const auto sx=t.x+1.481;
    const auto left=abs(length(float2(max(abs(sx)-.063,0.),max(abs(t.y-.403)-.187,0.)))-.212);
    const auto right=abs(length(float2(max(abs(sx)-.063,0.),max(abs(t.y+.403)-.187,0.)))-.212);
    const auto a=max(left,min(sx+.045,.619-t.y));
    const auto b=max(right,min(-sx+.045,t.y+.619));
    const auto d=min(min(bar,arc),min(min(a,b),min(p,end)));
    return thinLine(d,.084,pixel);
}

static float3 northMark(float2 xz, float4 grad, float3 base, float age) {
    const auto right=float2(-0.999559860,0.029666244);
    const auto up=float2(right.y,-right.x);
    const auto q=float2(dot(xz,right),dot(xz,up));
    const auto aa=float4(dot(grad.xy,right),dot(grad.xy,up),dot(grad.zw,right),dot(grad.zw,up));
    const auto dx=clamp(.55*(abs(aa.x)+abs(aa.z)),.008,.46);
    const auto dy=clamp(.55*(abs(aa.y)+abs(aa.w)),.008,.46);
    const auto y=q.y;const auto x=q.x;
    const auto fork=smoothstep(-39.1,-12.21,y)*(1.-smoothstep(13.33,40.7,y));
    const auto offset=clamp(-.231-.005*y,-.43,.044)*(1.-fork);
    const auto join=abs(x-offset);
    const auto side=sign(x-offset);
    const auto split=1.989*fork;
    const auto doubleStripe=thinLine(abs(join-split)-.151,.052,dx);
    const auto shoulder=thinLine(join-split-3.293,.056,dx);
    const auto white=float3(.883,.83,.745);
    const auto ochre=float3(.939,.535,.04);
    auto t=mix(base,ochre,doubleStripe*age);
    auto mark=shoulder;
    const auto end=y*side;
    if(join>2.031&&join<5.251){
        const auto across=thinLine(end+2.247,.181,dy);
        mark=max(mark,across);
        if(abs(end+4.315)<1.34){
            const auto label=stopMark(float2((join-3.65)*.814,end+4.315),max(dx*1.6,dy));
            mark=max(mark,label);
        }
    }
    if(join>split+.195&&join<split+3.25){
        const auto gap=min(abs(end+23.39),abs(end+33.47));
        const auto strips=step(gap,1.32)*thinLine(fract(gap/.48+.5)*.48-.24,.07,dy);
        t=mix(t,float3(.249,.224,.201),strips*age);
    }
    const auto west=bays(q,float2(12.58,4.914),float2(10.55,16.234),4.,4.443,.082,aa);
    mark=max(mark,west);
    return mix(t,white,mark*min(1.,.14+age));
}

static float pulloutPaint(float2 p, float4 aa) {
    if(abs(p.x-729.)<11.&&abs(p.y-2208.)<19.){
        return bays(p,float2(730.47,2193.),float2(725.54,2222.),11.,5.47,.0,aa);
    }
    if(abs(p.x-731.)<31.&&abs(p.y-2830.)<46.){
        const auto a=bays(p,float2(714.,2803.5),float2(732.5,2799.),7.,5.27,.0,aa);
        const auto b=bays(p,float2(713.5,2852.5),float2(710.5,2834.),7.,5.31,.0,aa);
        const auto c=bays(p,float2(751.,2825.),float2(753.,2846.),8.,5.2,.0,aa);
        const auto d=bays(p,float2(753.,2846.),float2(752.,2860.),5.,5.35,.0,aa);
        const auto e=bays(p,float2(726.,2818.),float2(729.4,2846.),6.,-10.44,.46,aa);
        return max(max(a,b),max(max(c,d),e));
    }
    if(abs(p.x-2473.)<48.&&abs(p.y-1758.)<48.){
        return bays(p,float2(2444.,1782.),float2(2486.,1731.5),22.,5.2,.04,aa);
    }
    if(abs(p.x-3254.)<72.&&abs(p.y-1311.)<18.){
        const auto a=bays(p,float2(3191.5,1300.),float2(3218.,1312.),11.,-5.4,.0,aa);
        const auto b=bays(p,float2(3218.,1312.),float2(3241.5,1321.),9.,-5.4,.0,aa);
        const auto c=bays(p,float2(3241.5,1321.),float2(3264.,1325.),8.,-5.4,.0,aa);
        const auto d=bays(p,float2(3264.,1325.),float2(3281.,1325.),6.,-5.4,.0,aa);
        const auto e=bays(p,float2(3281.,1325.),float2(3313.,1316.5),11.,-5.4,.0,aa);
        return max(max(a,b),max(max(c,d),e));
    }
    return 0.;
}

// The Cholla lot is a binary half-metre mask. Its outside samples can
// contain a distant access road or the empty sentinel. Reconstruct the
// parking coverage separately so those values never create a sawtooth edge.
static float chollaApron(float2 uv, texture2d<float> lanes, float grit) {
    float2 texel=uv*1024.-.5;
    int2 start=int2(floor(texel))-1;
    float coverage=0., weight=0.;
    for (int y=0;y<4;y++) {
        for (int x=0;x<4;x++) {
            int2 at=start+int2(x,y);
            float2 d=texel-float2(at);
            float w=exp2(-1.21*dot(d,d));
            uint material=uint(round(lanes.read(uint2(clamp(at,int2(0),int2(1023)))).g*255.))&7u;
            coverage+=material==3 ? w:0.;
            weight+=w;
        }
    }
    return smoothstep(.23,.77,coverage/weight+.105*(grit-.5));
}

static float4 joshuaSurface(float3 p, float3 color, float dist, float variation, float4 m,
                            float2 veins, float4 rock, float4 fines, float4 grit, float4 a,
                            float kind, float width, float gap, float east, float3 roads,
                            float exists, float2 farInk, float normalizedRange, texture2d<float> stone, float2 uv, texture2d<float> lanes) {
    float outside=width-gap;
    const auto band=float3(3.64+.17*east,2.85,2.35)-roads;
    const auto outerLane=max(band.y,band.z);
    const auto envelope=max(band.x,outerLane);
    const auto overlap=max(min(band.y,band.z),min(band.x,outerLane));
    const auto joint=select(0.,smoothstep(-2.4,-.85,overlap),kind>3.5);
    const auto pavedBed=max(band.x,band.y);
    const auto marked=kind>5.49;
    if(marked){gap=mix(gap,roads.x,joint*smoothstep(1.3,2.42,roads.x));}
    outside=mix(outside,envelope,joint);
    const auto aa=clamp(.65*fwidth(gap),.019,.467);
    const auto rimAA=clamp(.59*fwidth(outside),.022,.39);
    const auto apronAA=clamp(.63*fwidth(pavedBed),.061,.37);
    const auto margin=(1.-smoothstep(.054-aa,.064+aa,abs(gap-(3.26+.136*east))))*
                (1.-joint*smoothstep(-1.08,-.18,outerLane));
    const auto wayside=abs(p.x+1381.)<59.&&abs(p.z-9785.)<51.;
    const auto program=p.x>1186.&&p.x<1218.&&p.z> -9042.&&p.z< -8874.;
    const auto walk=p.x>33403.&&p.x<33471.&&p.z>29610.&&p.z<29693.59;
    const auto groupWalk=p.x>33296.&&p.x<33421.&&p.z>29693.4&&p.z<29826.;
    const auto shaded=p.x>33281.&&p.x<33303.&&p.z>29717.7&&p.z<29767.49;
    const auto scalePath=select(select(1.,1.-.542*smoothstep(29694.,29713.,p.z),groupWalk),.498,program);
    const auto path=exists*(1.-smoothstep(.63,.97,a.a*.125*scalePath+.237*(grit.g-.5)));
    const auto deck=max(max(length(p.xz-float2(-1398.8,9801.05))-6.16,9799.1-p.z),p.x+1395.28);
    const auto terrace=1.-smoothstep(-.059,.039,deck);
    const auto concrete=select(.0,exists*max(terrace,1.-smoothstep(.933,1.042,a.a*.125+.027*(grit.g-.5))),wayside);
    float nearRoad=exists*smoothstep(1.72,2.,kind)*(1.-smoothstep(-.071-rimAA,.138+rimAA,-outside+(grit.r-.47)*.13));
    const auto stripe=(1.-smoothstep(.046-aa,.058+aa+.021*east,abs(gap-(.142-.028*east))))*min(1.,(.074+east*.097)/aa);
    const auto shoulder=exists*smoothstep(3.72,4.,kind)*(1.-smoothstep(.318,1.87,-outside+(fines.r-.49)*.87+(grit.r-.5)*.28));
    const auto gravel=mix(float3(.184,.114,.069),float3(.542,.347,.195),.52*variation+.48*grit.g);
    color=mix(color,gravel*(.678+.67*grit.g),shoulder*.75);
    bool paved=kind>4.49||kind==3.||kind==2.;
    if (exists>0. && abs(p.x-22501.)<56. && abs(p.z-9716.)<51.) {
        float apron=chollaApron(uv,lanes,grit.r);
        if (kind==3.) nearRoad=exists*apron;
        else if (apron>0.) {
            nearRoad=max(nearRoad,exists*apron);
            paved=true;
        }
    }
    const auto transition=smoothstep(-.18-apronAA,.159+apronAA,pavedBed+(grit.g-.48)*.265);
    // At Belle and White Tank a soft gravel edge follows the subpixel contours of the
    // bitumen even where the turnout crosses the half-metre road texels.
    const auto belle=abs(p.x-13911.)<57.&&abs(p.z-1289.)<50.&&kind>3.5;
    const auto tankEntry=abs(p.x-14305.)<58.&&abs(p.z-3262.)<44.&&kind>3.5;
    const auto edgeBlend=select(joint,1.,belle||tankEntry);
    auto asphalt=mix(gravel,float3(.084,.079,.083),mix(select(.0,1.,paved),transition,edgeBlend));
    asphalt*=max(.51,.578+.339*veins.g+.365*fines.g+.247*grit.a+.113*(grit.r-.51));
    const auto wear=.42*smoothstep(.45,.89,fines.r+.34*(grit.g-.411));
    const auto chip=stone.sample(repeatLinear,p.xz*.302+.004*grit.r);
    const auto scatter=saturate(.52+1.516*(chip.a-.449)+.937*(fines.g-.47));
    const auto fade=smoothstep(.17,.65,chip.g+.066*(rock.r-.503));
    const auto age=mix(saturate(.482+.448*(grit.r-.51)+.344*fines.g-wear)*(.48+.57*fade),.82+.12*scatter,east);
    const auto tireLane=exp(-roadSquare((abs(gap-width*.5)-.712)*3.1));
    const auto sealing=.084*(1.-smoothstep(.087,.287,chip.r+.084*(fines.r-.557)));
    const auto stain=.617+.53*scatter+.22*(grit.b-.32)+.342*(fines.a-.421)+.46*(rock.g-.426);
    const auto ragged=1.-smoothstep(.0,1.11,outside+.14*(rock.g-.47));
    asphalt*=max(.28,stain-.094*tireLane+.24*(m.g-.39)+.38*(grit.b-.33)-sealing);
    asphalt=mix(asphalt,gravel,ragged*(.034+.223*(1.-scatter)));
    const auto groundPixel=float4(dfdx(p.xz),dfdy(p.xz));
    // Windblown grit creeps over the oil seal on both Cottonwood loops.
    // Short, irregular repair lines use the park grid so they stay put
    // across an atlas jump, a change in detail or a new terrain page.
    if((kind==3.||kind==5.)&&abs(p.x-33489.)<150.&&abs(p.z-29550.)<136.){
        const auto span=max(abs(p.x-33489.)*.886,abs(p.z-29550.));
        const auto focus=1.-smoothstep(117.,135.,span);
        const auto pt=p.xz-float2(33505.,29500.);
        const auto granular=.63*(chip.r-.508)+.741*(grit.g-.49)+.502*(rock.b-.468)+.17*(fines.a-.54);
        const auto edge=outside+.56*granular-.604*roadSquare(fines.r)-.213*(grit.b-.41);
        const auto gritFan=smoothstep(.268,.688,.49*rock.g+.14*scatter+.31*grit.b);
        const auto scuff=1.-smoothstep(-.244,1.11+gritFan*.931,edge);
        const auto dust=float3(.537,.39,.264)*clamp(.957+.835*granular+.21*(chip.a-.58),.491,1.26);
        const auto q=pt+1.03*(veins.rg-.5)+.228*(grit.ga-.5)+.035*(chip.rg-.5);
        const auto seam=abs(fract((q.y+.207*q.x+sin(q.x*.992)*.191+.71*sin(q.x*.326))*.1561)-.5)*6.41;
        const auto split=abs(fract((q.x-.517*q.y+.411*sin(q.y*.552)+.14*sin(q.y*1.976))*.1128)-.5)*8.86;
        const auto distToRepair=min(seam,split+.515*smoothstep(.45,.71,veins.g));
        const auto pixel=clamp(.51*(length(groundPixel.xy)+length(groundPixel.zw)),.005,.34);
        const auto seamInk=thinLine(distToRepair,.016+.028*grit.r,pixel)*smoothstep(.357,.65,rock.g+.104*fines.b);
        const auto tarmac=asphalt*float3(1.49,1.582,1.67)*(.946+.352*(veins.r-.47)+.33*(fines.r-.5));
        const auto salt=tarmac*(1.-.56*seamInk)+.023*roadSquare(scatter);
        asphalt=mix(asphalt,mix(salt,dust,saturate(scuff*(.779+.386*(grit.g-.382))+.154*gritFan)),focus);
    }
    // Black Rock's two sun-bleached lanes. Decomposed shoulders sit
    // on the asphalt. Leave the full road width in the tyre solver.
    if(kind==5.&&abs(p.x+20032.)<56.&&abs(p.z+6608.)<73.){
        const auto mask=(1.-smoothstep(19.,53.,abs(p.x+20032.)))*(1.-smoothstep(55.,73.,abs(p.z+6608.)));
        const auto verge=1.-smoothstep(.31,.889,outside+.23*(grit.g-.468)+.354*(chip.r-.526));
        const auto seam=saturate((fines.g-.398)*2.1+.63*rock.g);
        const auto ridge=exp(-roadSquare((gap-.92+.132*(veins.r-.361))*4.1));
        const auto tread=exp(-roadSquare((gap-.852+.214*(chip.g-.471))*1.23));
        const auto ochre=mix(float3(.231,.164,.111),float3(.61,.407,.229),.483*grit.g+.41*variation);
        const auto pebbles=ochre*(.681+.421*grit.g+.492*(chip.r-.409));
        const auto sunburn=asphalt*float3(1.469,1.519,1.473)*(.94+.61*(fines.r-.483)+.54*(chip.r-.469));
        const auto worn=mix(sunburn,pebbles,saturate(.066+.123*seam+.237*ridge*seam+.141*tread));
        asphalt=mix(asphalt,mix(worn,pebbles,verge),mask);
    }
    // Black Rock Horse Camp. Pale granitic sand. The paired tracks
    // spread from the open entrance then disappear at the hitching rails.
    if(kind==4.&&abs(p.x+20237.)<60.&&abs(p.z+6604.)<58.){
        const auto q=p.xz-float2(-20236.6,-6656.);
        const auto approach=q.x+.051*q.y+.041*(chip.g-.5);
        const auto left=abs(approach+.0073*roadSquare(q.y))-1.012;
        const auto right=abs(approach-.00891*roadSquare(q.y))-1.052;
        const auto line=abs(approach-.159*q.y)-.978;
        const auto arc=abs(length(q*float2(1.,.896)-float2(1.72,52.41))-38.83)-.989;
        const auto wheel=max(max(exp(-roadSquare(4.21*line)),exp(-roadSquare(3.35*right))),
            max(exp(-roadSquare(3.75*left)),.88*exp(-roadSquare(3.19*arc))));
        const auto scuffed=wheel*saturate(.758+.863*(grit.g-.541)+.792*(fines.g-.499));
        const auto grain=saturate(.517+.48*(chip.r-.5)+.62*(fines.g-.492)+.514*(variation-.489));
        const auto sand=mix(float3(.264,.178,.111),float3(.732,.554,.359),grain);
        const auto skin=sand*(.87+.315*scatter+.418*(grit.b-.49)+.384*(fines.r-.471)-.321*scuffed);
        const auto edge=1.-smoothstep(47.,57.5,abs(q.y-52.)+.89*(grit.r-.533));
        asphalt=mix(asphalt,skin,(1.-joint*transition)*(.969*edge));
    }
    // Fine, pale wash gravel at Sheep Pass and on Geology Tour Road.
    // The darker compacted ruts follow the measured lane. Fade the pair
    // at intersections and across the wider stopping apron.
    if(kind==4.&&p.x>4650.&&p.x<11000.&&p.z>879.&&p.z<12680.){
        const auto gully=saturate(1.-abs(band.z-outside)*1.6);
        const auto ridge=exp(-roadSquare((gap-.836+.053*(grit.g-.5))*4.12));
        const auto verge=exp(-roadSquare((outside-.24+.15*(chip.g-.5))*2.76));
        const auto gritBed=mix(float3(.321,.212,.132),float3(.646,.509,.344),
            saturate(.274+.362*grit.g+.164*chip.r+.513*(fines.r-.5)+.273*(variation-.5)));
        const auto tracks=1.-.225*ridge*gully-.31*verge-.106*(1.-smoothstep(.1,1.,gap))*gully;
        const auto worn=gritBed*tracks*(.86+.263*scatter+.33*(grit.b-.441)+.217*(chip.g-.532));
        asphalt=mix(asphalt,worn,(1.-joint*transition)*.871);
    }

    if(kind>5.49){
        asphalt=mix(asphalt,mix(float3(.76,.449,.052),float3(.981,.602,.095),east),stripe*age);
        asphalt=mix(asphalt,float3(.757,.743,.663),margin*age);
    }
    if(abs(p.x-34569.6)<5.33&&abs(p.z-36630.)<31.72){
        asphalt=bajadaPaint(p.xz-float2(34572.41,36630.),groundPixel,asphalt,age);
    }
    if(kind==3.&&abs(p.x-12391.49)<21.&&abs(p.z+7024.88)<47.){
        asphalt=northMark(p.xz-float2(12391.49,-7024.88),groundPixel,asphalt,age);
    }
    if(kind==3.&&abs(p.x+8132.9)<85.&&abs(p.z+8261.4)<111.){
        asphalt=plazaMark(p.xz-float2(-8132.9,-8261.4),float2(-0.941470545,0.337095258),groundPixel,asphalt,age,grit.g);
    }
    if(kind==3.&&abs(p.x+20256.)<47.&&abs(p.z+6362.)<19.){
        // Diagonal north parking slots and the south-facing row near the
        // concrete curb, interrupted at the two Joshua islands.
        const auto north=bays(p.xz,float2(-20278.,-6376.7),float2(-20261.85,-6377.41),5.,5.22,.447,groundPixel);
        const auto east=bays(p.xz,float2(-20254.3,-6348.52),float2(-20231.82,-6347.8),8.,-5.57,-.072,groundPixel);
        const auto paint=max(north,east);
        asphalt=mix(asphalt*1.12,float3(.762,.701,.598),paint*min(.923,.147+age));
    }
    if(kind==3.&&dist<143.){
        // Narrow paint remains visible at the two tiled comfort stations.
        auto stall=0.;
        if(abs(p.x-33476.)<10.&&abs(p.z-29612.)<6.){
            stall=bays(p.xz,float2(33472.18,29612.4),float2(33478.67,29615.63),2.,-5.654,.549,groundPixel);
        }
        if(abs(p.x-33515.)<11.&&abs(p.z-29517.)<7.){
            stall=bays(p.xz,float2(33510.91,29516.07),float2(33517.71,29519.63),2.,-4.507,.568,groundPixel);
        }
        asphalt=mix(asphalt,float3(.69,.674,.626),stall*(1.-smoothstep(94.,142.,dist))*min(.873,.118+age));
    }
    if(kind==3.&&abs(p.x-33314.)<31.&&abs(p.z-29760.)<61.){
        // The three groups share the same parking strip.
        const auto west=bays(p.xz,float2(33330.8,29704.),float2(33322.,29734.6),11.,-5.04,.0,groundPixel);
        const auto south=bays(p.xz,float2(33322.,29734.6),float2(33306.2,29789.),19.,-5.09,.0,groundPixel);
        const auto bend=bays(p.xz,float2(33306.2,29789.),float2(33297.45,29811.4),8.,-5.04,.0,groundPixel);
        asphalt=mix(asphalt*1.16,float3(.757,.712,.607),max(max(west,south),bend)*min(.87,.16+age));
    }
    if(kind==3.&&dist<275.&&p.x>680.&&p.x<3380.){
        const auto mark=pulloutPaint(p.xz,groundPixel);
        const auto clarity=1.-smoothstep(100.,274.,dist);
        asphalt=mix(asphalt*(1.+clarity*(.12+.18*grit.r)),float3(.51,.479,.396),mark*age*clarity);
    }
    if(p.x< -1268.&&p.x> -1410.&&p.z>9702.&&p.z<9761.){
        const auto bay=p.xz-float2(-1384.,9754.);
        const auto edge=bay.y+.084*bay.x;
        const auto theta=atan2(p.z-9729.,p.x+1381.);
        const auto arc=length(p.xz-float2(-1381.,9729.));
        const auto radial=abs(fract(8.9*theta)-.5);
        const auto border=abs(fract((bay.x-.084*bay.y)*.373)-.5);
        const auto stroke=1.-smoothstep(.014-aa*.19,.032+aa*.19,border);
        const auto line=select(.0,stroke,bay.x>0.&&bay.x<56.&&((edge< -.86&&edge> -6.)||(edge< -10.78&&edge> -16.)));
        const auto roundel=select(.0,1.-smoothstep(.012-aa*.17,.033+aa*.17,radial),p.x< -1384.&&arc>18.23&&arc<23.87);
        asphalt=mix(asphalt,float3(.542,.49,.432),max(line,roundel)*age*(1.-smoothstep(36.,111.,dist)));
    }
    if(abs(p.x-22450.)<104.&&abs(p.z-9770.)<99.){
        const auto zone=(1.-smoothstep(80.,99.,max(abs(p.x-22450.),abs(p.z-9770.))));
        const auto gritBank=zone*(1.-smoothstep(.87,1.49,a.a*.125+.74*(grit.g-.5)));
        const auto fan=zone*saturate(.7+1.9*(fines.r-.527)+1.32*(rock.g-.48));
        const auto mineralWash=float3(.231,.179,.141)*(.78+.641*grit.b);
        color=mix(color,mineralWash,fan*.64);
        const auto dust=mix(float3(.409,.304,.212),float3(.682,.567,.41),saturate(variation*.59+fines.g*.612));
        color=mix(color,dust*(.68+.489*grit.g+.3*(fines.g-.45)),gritBank*exists);
    }
    color=mix(color,gravel*(.626+.74*fines.r),path);
    if(program){
        const auto compact=saturate(.312+.416*grit.g+.262*fines.r+.128*(rock.g-.452));
        const auto sand=mix(float3(.397,.284,.193),float3(.654,.516,.371),compact);
        const auto edge=a.a*.125*scalePath+.297*(grit.g-.5)+.214*(chip.g-.488);
        const auto verge=1.-smoothstep(.696,1.222,edge);
        const auto core=1.-smoothstep(.617,.839,edge);
        const auto scuff=mix(1.,.847,exp(-roadSquare((edge-.776)*9.)));
        const auto walkSand=sand*max(.46,.983+.46*(grit.r-.494)+.38*(fines.b-.451)-.061*wear)*scuff;
        color=mix(color,walkSand,(verge*.52+core*.469)*exists);
    }

    const auto alignment=farInk;
    const auto reach=(1.-exists)*(1.-smoothstep(.327,.479,normalizedRange*.5));
    const auto farRoad=max(alignment.x,alignment.y)*reach;
    const auto road=min(1.,nearRoad+farRoad);
    const auto tar=mix(float3(.104,.106,.11)*(.77+.51*variation),gravel,alignment.y);
    // The gray entry lane at White Tank fades under a pale fan of sand
    // in front of the pay station. Preserve the road contour where a
    // parking apron touches either side. The inner lanes are light grit.
    const auto tank=abs(p.x-14335.)<172.&&abs(p.z-3177.)<149.&&kind>3.5&&kind<5.5;
    if(tank){
        const auto local=p.xz-float2(14308.,3264.);
        const auto limit=1.-smoothstep(-9.,33.,local.x+1.38*(chip.g-.46)+.67*(grit.g-.468));
        const auto sweep=1.-smoothstep(2.21,3.06,roads.y+.19*(grit.g-.49)+.42*(chip.a-.462));
        const auto track=min(roads.y,roads.z)+.113*(grit.r-.447)+.29*(chip.g-.476);
        const auto wheel=exp(-roadSquare((track-.924)*4.05))+.43*exp(-roadSquare((track-1.481)*6.24));
        const auto pebble=smoothstep(.516,.735,chip.a*.24+fines.g*.643+grit.b*.24);
        const auto tooth=clamp(.95+.533*(grit.g-.475)+.31*(fines.r-.45)+.63*(grit.r-.51)
                        +.15*(chip.r-.48)-.143*pebble-.148*wheel,.42,1.35);
        const auto granite=mix(float3(.372,.273,.196),float3(.677,.539,.405),.46*variation+.54*chip.r);
        const auto drive=granite*tooth;
        const auto paving=float3(.171,.166,.164)*(.54+.49*scatter+.32*grit.b-.14*wheel+.254*(fines.r-.446));
        const auto skin=mix(drive,paving,sweep*limit);
        const auto inside=(1.-smoothstep(128.,161.,abs(local.x)))*(1.-smoothstep(116.,146.,abs(p.z-3177.)));
        asphalt=mix(asphalt,skin,inside);
    }
    // Pale decomposed granite in the gravel forks at Ryan. Project the
    // compressed wheel paths from the actual lane, not parking polygon edges.
    const auto ryanBed=abs(p.x-1571.)<158.&&abs(p.z-3491.)<203.&&kind==4.;
    const auto ryanMask=select(.0,1.-smoothstep(158.,199.,abs(p.z-3491.)),ryanBed);
    if(ryanBed){
        const auto rim=1.-smoothstep(1.638,2.641,gap+.416*(grit.g-.46)+.639*(chip.b-.538));
        const auto tracks=roads.z+.185*(fines.r-.416)+.095*(grit.r-.479);
        const auto wheel=exp(-roadSquare((tracks-.892)*4.33))+.27*exp(-roadSquare((tracks-1.37)*5.43));
        const auto compaction=smoothstep(.386,.606,chip.r*.58+rock.g*.42)*.21+.088;
        const auto tooth=clamp(.954+.736*(grit.g-.49)+.417*(chip.a-.425)+.477*(fines.g-.491)-
                .088*sealing+1.66*(grit.r-.479)*smoothstep(.43,.69,grit.a)-compaction*wheel,.382,1.38);
        const auto warm=mix(float3(.41,.309,.218),float3(.561,.501,.443),.414+.433*variation);
        const auto pebble=saturate((grit.a-.443)*2.62+.31*(chip.b-.48));
        const auto flint=smoothstep(.507,.67,grit.g*.53+.47*grit.b-.28*(grit.r-.5));
        const auto dust=warm*tooth*(1.+(.21*pebble-.31*flint)*(1.-smoothstep(9.,48.,dist)));
        asphalt=mix(asphalt,dust,ryanMask*(.52+.48*rim));
    }
    const auto grade=mix(asphalt,tar,farRoad/max(.001,road));
    color=mix(color,grade,road);
    // The NPS centreline ends at the boundary. In the rear view,
    // continue Black Rock Canyon Rd over the aerial trace outside
    // the park. This is scenery only and does not extend navigation.
    if(p.x> -20034.&&p.x< -20018.&&p.z< -6671.9&&p.z> -6786.){
        const auto t=-6671.9-p.z;
        const auto eastward=3.19*(1.-roadSquare(1.-min(t/31.,1.)))-.68*smoothstep(48.,109.,t);
        const auto width=abs(p.x+20027.6-eastward)+.27*(grit.g-.49);
        const auto edge=1.-smoothstep(2.55,3.02,width);
        const auto dirt=mix(gravel,float3(.123,.114,.113),.943*edge);
        color=mix(color,dirt*(.64+.832*fines.g),smoothstep(.03,2.,t)*(1.-smoothstep(68.,113.,t))*(1.-smoothstep(3.1,4.37,width)));
    }
    if(shaded){
        const auto d=a.a*.125+.027*(grit.g-.48);
        const auto deck=1.-smoothstep(.73,.835,d);
        const auto edge=smoothstep(.66,.752,d);
        const auto run=p.xz-float2(33286.,29762.);
        const auto north=dot(run,float2(.48,.877));
        const auto south=select(dot(run,float2(.92,-.38)),dot(run,float2(.28,1.)),run.x<.72);
        const auto joint=abs(fract(select(south,north,p.z<29752.)*.635)-.5);
        const auto face=float3(.495,.447,.371)*(.694+.532*grit.g+.129*fines.r);
        const auto cement=face*(1.-edge*.078)*mix(.629,1.,smoothstep(.004,.018,joint));
        color=mix(color,cement,exists*deck*(1.-road));
    }
    if(walk){
        const auto deck=1.-smoothstep(.708,.832,a.a*.125+.045*(grit.g-.48));
        const auto edge=smoothstep(.6,.735,a.a*.125);
        const auto south=p.z>29678.&&p.x<33412.;
        const auto joint=abs(fract(select((p.x-p.z*.81)*.525,p.z*.604,south))-.5);
        const auto face=mix(float3(.207,.171,.142),float3(.388,.339,.281),smoothstep(29673.,29676.,p.z));
        const auto bill=face*(.568+.657*grit.g+.222*fines.r)*(1.-edge*.112)*mix(.638,1.,smoothstep(.004,.023,joint));
        color=mix(color,bill,exists*deck*(1.-road));
    }
    if(wayside){
        const auto seam=abs(fract((p.x+.127*p.z)/3.19)-.5);
        const auto lightPath=float3(.419,.318,.239)*(.666+.483*grit.g+.195*fines.r);
        color=mix(color,lightPath*mix(.763,1.,smoothstep(.002,.008,seam)),concrete*(1.-road));
    }
    // The pink granite bed shows through in the scramble and on the
    // exposed crown beneath Heart Rock. Its dark skin collects in low seams.
    if(p.x>14409.&&p.x<14635.&&p.z>2804.&&p.z<3055.){
        const auto foot=(p.xz-float2(14430.3,3037.1))/float2(11.,7.1);
        const auto table=(p.xz-float2(14623.18,2818.88))/float2(6.6,4.79);
        const auto bed=saturate(1.-smoothstep(.67,1.22,min(length(foot),length(table))+.381*(rock.r-.483)+.24*(fines.g-.41)));
        const auto under=(p.xz-float2(14431.2,3037.36))/float2(5.6,3.84);
        const auto recess=1.-smoothstep(.414,1.181,length(under));
        const auto joint=abs(sin(.611*(p.x-14432.)+1.418*p.z+.67*fines.r+3.94*rock.g));
        const auto seam=(1.-smoothstep(.014,.061+aa*.37,joint))*smoothstep(.382,.539,veins.g)*.421;
        const auto wear=smoothstep(.338,.673,rock.g+.39*(grit.g-.5)+.68*(veins.g-.5));
        const auto varnish=mix(float3(.69,.454,.331),float3(.284,.162,.098),wear);
        const auto base=varnish*(.72+.38*fines.g+.37*grit.r)*(1.-seam);
        color=mix(color,base,bed*.913)*(1.-.262*recess);
    }
    return float4(color,road);
}
