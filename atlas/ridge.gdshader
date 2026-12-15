shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// Two nested angular silhouettes. Their roots remain at the same sampled
// terrain triangle through all camera and weather changes.
uniform bool roam=false;
uniform float snow;
uniform float wet;
uniform float night;
uniform float haze_scale=1.;
uniform vec3 mist:source_color;
varying vec3 pigment;
varying vec3 branch;
void vertex(){
 // Keep distant cardboard crowns out of areas now reached from below.
 if(roam) VERTEX*=smoothstep(295.,461.,length(CAMERA_POSITION_WORLD.xz-MODEL_MATRIX[3].xz));
 vec3 east=normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z));
 float sun=dot(east,vec3(-.87,0.,.20));
 branch=vec3(VERTEX.xy,INSTANCE_CUSTOM.r);
 float side=VERTEX.x*sun;
 VERTEX.xz=east.xz*(VERTEX.x*(.77+.57*INSTANCE_CUSTOM.b)+.090*(INSTANCE_CUSTOM.r-.5)*VERTEX.y);
 vec3 pine=mix(vec3(.009,.034,.041),vec3(.094,.188,.068),INSTANCE_CUSTOM.r);
 float edge=clamp(.68*VERTEX.y+2.6*side,0.,1.);
 float light=INSTANCE_CUSTOM.g;
 pine=mix(pine,vec3(.65,.78,.96),.86*snow*smoothstep(-.14,1.13,VERTEX.y));
 pigment=pine*(.40+.99*edge)*(.37+.91*light)*(1.-.22*wet);
 pigment+=vec3(.13,.094,.023)*light*edge;
 pigment*=mix(vec3(1.),vec3(.081,.13,.40),night);
}
void fragment(){
 // Cut a stepped edge into the silhouette, fading the finest boughs once
 // only a few pixels tall so bends don't shimmer at racing speed.
 float detail=1.-smoothstep(.048,.118,fwidth(branch.y));
 float crown=fract(branch.y*6.78+branch.z+.49*branch.x);
 float width=abs(branch.x+.011*detail*sin(branch.y*44.+branch.z*6.28));
 float border=(.86+.42*(.5-crown)*detail)*.263*(1.015-branch.y);
 if(roam) {
   // Even against clear sky at the valley edge, break up the distant
   // silhouette with overlapping, uneven branch whorls.
   float t=branch.y+.035*sin(branch.y*37.+branch.z*7.);
   float fan=fract(t*8.31+branch.z+.77*branch.x);
   float b=.052*sin(293.*branch.y+12.*branch.z)+.05*cos(458.*branch.x+t*26.);
   border=min(border,(.675+.31*(.5-fan)+b)*.224*(1.03-t));
 }
 ALPHA=step(width,border);
 ALPHA_SCISSOR_THRESHOLD=.5;
 float h=1.-exp(-length(VERTEX)*.000184*haze_scale);
 vec3 needles=pigment*(1.+detail*(.41*(crown-.5)+.18*sin(74.*branch.x+branch.z*5.2)));
 ALBEDO=mix(needles,mist,h);
}
