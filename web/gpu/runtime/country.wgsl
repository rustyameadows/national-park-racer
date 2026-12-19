// Each ring carries the class of the projected ESA/NHD texel. Use slope and
// exposure to separate granite faces from vegetation, preserving map scale.
@fragment fn country(i:Out)->@location(0) vec4f{
 let p=(i.world+u.art.xyz)/u.weather.w;
 if(u.art.w>.5){
  let core=(i.world.xz/u.weather.w+vec2f(1056.,320.))/vec2f(1344.,1216.);
  if(all(core>=vec2f(0.))&&all(core<=vec2f(1.))){discard;}
 }
 let local=(p.xz-u.trail.xy)/u.trail.z;
 if(all(local>=vec2f(0.))&&all(local<=vec2f(1.))){discard;}
 let v=safeUnit(u.eye.xyz-i.world);
 let normal=normalize(i.n);
 let dist=length(u.eye.xyz-i.world);
 let close=1.-smoothstep(33.,248.,dist);
 let desert=u.site.x==0.;let coast=u.site.x==1.;
 let m=textureSample(mineral,repeatSampler,p.xz*.0037);
 let veins=triplanar(mineral,p*vec3f(.038,.017,.038)+.079*m.g,normal);
 let rock=triplanar(mineral,p*vec3f(.158,.095,.158)+.029*veins.r,normal);
 let fines=textureSample(mineral,repeatSampler,p.xz*.519);
 let grit=textureSample(mineral,repeatSampler,p.xz*2.017);
 let variation=sat(.54+1.32*(m.g-.5)+.84*(veins.r-.448)+.43*(rock.g-.49));
 let shelf=smoothstep(.43,.92,normal.y+.36*(veins.g-.49)+.103*(rock.g-.5));
 let forest=smoothstep(.19,.81,i.ink.r+.482*(veins.g-.5)+.26*(rock.g-.451));
 let meadow=smoothstep(.11,.81,i.ink.g+.21*(veins.r-.51));
 let riparian=.56*forest+.44*meadow;
 let earth=mix(vec3f(.146,.092,.047),vec3f(.45,.243,.106),variation);
 let low=mix(vec3f(.143,.145,.092),vec3f(.36,.372,.097),variation);
 let duff=mix(vec3f(.052,.053,.017),vec3f(.147,.201,.061),variation);
 var flora=mix(mix(earth,low,meadow),duff,forest);
 let granite=mix(vec3f(.119,.105,.112),vec3f(.671,.551,.416),variation);
 let line=triplanar(mineral,p*vec3f(.195,.026,.195),normal);
 var exposed=granite*(.48+line.g);
 if(desert){
  let sand=mix(vec3f(.343,.172,.087),vec3f(.733,.469,.287),variation);
  flora=mix(sand,vec3f(.228,.221,.071),.444*riparian+.196*i.uv.y);
  exposed=mix(vec3f(.347,.231,.17),vec3f(.83,.579,.386),variation);
 }else if(coast){
  flora=mix(flora,mix(vec3f(.037,.056,.029),vec3f(.102,.162,.077),variation),.772*forest);
  exposed*=vec3f(.54,.62,.636);
 }else{
  let golden=mix(vec3f(.285,.145,.063),vec3f(.552,.336,.169),variation);
  flora=mix(flora,golden,.417*meadow);
  exposed*=vec3f(.957,1.013,1.14);
 }
 let rockField=mix(.13,.68,smoothstep(.38,.86,i.uv.x))*select(1.,.11,desert);
 var color=mix(exposed,flora,shelf*(1.-rockField));
 color*=max(.284,1.+1.07*(rock.g-.49)+1.07*(fines.r-.5)+.413*(grit.a-.435));
 // RG is centreline distance in eighths of a metre and road material.
 // B is the near-water collision mask. A is the nearest trail distance.
 let uv=(p.xz-u.region.xy)/512.+.50048828125;
 let d=max(abs(uv.x-.5),abs(uv.y-.5));
 let a=textureSampleLevel(fieldWay,linearSampler,uv,0.)*255.;
 let exists=(1.-smoothstep(.365,.48,d));
 let width=select(select(2.35,2.85,a.g>4.49),3.64,a.g>5.49);
 let gap=abs(a.r-128.)/12.;
 let aa=max(.019,.65*fwidth(gap));

 let margin=1.-smoothstep(.054-aa,.064+aa,abs(gap-3.26));
 let path=exists*(1.-smoothstep(.63,.97,a.a*.125+.237*(grit.g-.5)));
 let road=exists*smoothstep(3.72,4.,a.g)*(1.-smoothstep(width-.071-aa,width+.138+aa,gap+(grit.r-.47)*.13));
 let stripe=(1.-smoothstep(.046-aa,.058+aa,abs(gap-.142)))*min(1.,.074/aa);
 let gravel=mix(vec3f(.184,.114,.069),vec3f(.542,.347,.195),.52*variation+.48*grit.g);
 let paved=a.g>4.49;
 var asphalt=select(gravel,vec3f(.084,.079,.083),paved);
 asphalt*=max(.51,.578+.339*veins.g+.365*fines.g+.247*grit.a+.113*(grit.r-.51));
 let age=sat(.487+.61*(grit.r-.51)+.44*fines.g);
 if(a.g>5.49){
  asphalt=mix(asphalt,vec3f(.76,.449,.052),stripe*age);
  asphalt=mix(asphalt,vec3f(.757,.743,.663),margin*age);
 }
 color=mix(color,gravel*(.626+.74*fines.r),path);
 color=mix(color,asphalt,road);
 let icy=max(u.weather.y,i.ink.a*smoothstep(.35,.81,normal.y+.23*(veins.r-.5)));
 let high=smoothstep(u.rock.w,u.rock.w+343.,p.y+127.*(veins.r-.44))*shelf;
 let snow=max(icy,select(high,.0,desert));
 color=mix(color,vec3f(.813,.877,.942)*(.826+.33*fines.g),snow*(1.-.674*road));
 let wet=u.weather.x;
 color*=1.-.263*wet;
 let camUV=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let prints=textureSampleLevel(wheelPrint,linearSampler,camUV,0.).rgb*(1.-smoothstep(.389,.495,max(abs(camUV.x-.5),abs(camUV.y-.5))));
 color*=1.-.265*prints.r-.21*prints.b+.083*prints.g;
 let bump=relief(p,normal,.079*rock.g+.019*fines.r+.002*grit.g,.37);
 let chisel=inclined(bump,1.38*mineralSlope(p*.158,normal)+1.12*mineralSlope(p*.474,normal));
 let n=normalize(mix(chisel,normal,.832*road));
 let sun=seeSun(i.world,normal);
 var light:Light;
 light.bounce=mix(vec3f(.071,.099,.037),vec3f(.168,.096,.047),select(.35,1.,desert));
 light.sky=1.-.415*forest;light.ao=.88+.12*variation;light.direct=sun;
 var l=irradiance(i.world,n,color,sun,light,mix(.937,.45,forest*(1.-close)));
 let angle=pow(1.-sat(dot(v,n)),3.);
 l+=wet*(.06+.217*angle)*vec3f(.34,.512,.523)*(.42+road*.46);
 l+=spec(normal,v,u.sun.xyz,.421-wet*.213,vec3f(.03))*sun*wet*.788;
 let water=smoothstep(.26,.714,i.ink.b)*(1.-road);
 if(water>.015){l=mix(l,waterways(p,normal,v,i.ink.b,sun,light.sky,false),water);}
 l*=wheelShadows(i.world).x;
 let air=horizonColor(-v);
 let base=haze(i.world,l);
 let far=mix(nightFall(i.world,l)*vec3f(.91,.93,1.),air,1.-exp(-max(0.,dist-112.)*select(.000122,.000384,coast)));
 return vec4f(mix(base,far,smoothstep(134.,2362.,dist)*(1.-.9*max(wet,u.weather.y))),1.);
}
