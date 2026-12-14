shader_type spatial;
render_mode unshaded, cull_disabled,depth_draw_always;
uniform sampler2D depth:hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D panorama:hint_screen_texture,filter_linear,repeat_disable;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform float coast;
uniform float clock;
uniform float wet;
uniform float night;
varying vec3 world;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 float z=textureLod(depth,SCREEN_UV,0.).r;
 vec4 pt=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
 float delta=max(0.,VERTEX.z-pt.z/pt.w);
 vec2 q=world.xz;
 float wave=texture(grain,q*vec2(.009,.026)+vec2(.013*clock,0.)).r;
 float rip=texture(grain,q*vec2(.014,.17)+.014*wave+vec2(0.,clock*.061)).r;
 float swell=sin(q.y*1.3+wave*8.-clock*1.6);
 float sun=dot(normalize(world.xz-CAMERA_POSITION_WORLD.xz),vec2(-.96,.23));
 float fresnel=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),4.);
 vec3 light=mix(vec3(1.),vec3(.14,.194,.351),night)*(1.-wet*.31);
 vec3 body=mix(vec3(.022,.27,.24),vec3(.025,.13,.27),coast);
 vec3 color=mix(body,vec3(.098,.34,.61),fresnel*.73)*(.87+.40*wave+.16*swell);
 // Ripples perturb the reflected view more than the underlying color.
 vec3 normal_w=normalize(vec3(.019*(wave-.5),1.,.031*(rip-.5)+.0026*swell));
 vec3 sky=reflect(normalize(world-CAMERA_POSITION_WORLD),normal_w);
 vec2 coord=sky.xz*(.072/(sky.y+.17))+.006*vec2(wave,rip);
 float cloud=smoothstep(.49,.68,texture(grain,coord).r);
 color+=vec3(.25,.27,.29)*cloud*(.36+.58*wave)*(1.-.36*wet);
 // Start at the far shore, then project back using opaque depth.
 // This reuses the actual silhouettes and cloud colors from this frame.
 // Fallback to the ambient lake color at the edges and behind near objects.
 vec3 ray=mat3(VIEW_MATRIX)*sky;
 float travel=14000.;
 vec2 uv=vec2(.5);
 float visible=smoothstep(.13,.56,-ray.z);
 for(int i=0;i<4;i++){
    vec4 proj=PROJECTION_MATRIX*vec4(VERTEX+ray*travel,1.);
    uv=proj.xy/max(.01,proj.w)*.5+.5;
    float raw=textureLod(depth,uv,0.).r;
    vec4 hit=INV_PROJECTION_MATRIX*vec4(uv*2.-1.,raw,1.);
    float step_m=(hit.z/max(.00001,hit.w)-VERTEX.z)/min(-.06,ray.z);
    visible*=smoothstep(.04,.32,step_m);
    travel=clamp(step_m,.1,14000.);
 }
 vec2 edge=min(uv,1.-uv);
 visible*=smoothstep(.003,.074,min(edge.x,edge.y));
 vec3 reflected=textureLod(panorama,uv,0.).rgb*vec3(.76,.92,.98);
 color=mix(color*light,reflected,visible*(.18+.64*fresnel)*(1.-.35*coast));
 float sparkle=smoothstep(.688,.85,rip+.095*swell);
 color+=vec3(1.3,1.29,1.13)*light*sparkle*(.18+1.12*smoothstep(.87,.975,sun));
 float surf=1.-smoothstep(.15,.72+2.45*coast,delta);
 color=mix(color,vec3(.5,.96,1.)*light,surf*(.17+.71*coast*smoothstep(.25,.61,wave+.21*swell)));
 color=mix(color,vec3(.86,.99,1.)*light,(1.-smoothstep(.014,.32,delta))*.82);
 color=mix(color,vec3(.38,.61,.89)*light,smoothstep(550.,9500.,length(VERTEX)));
 ALBEDO=color;
 ALPHA=1.;
}
