"""Godot 4.5.1 Web shader adaptation. See drivers/gles3/shaders/scene.glsl.
The desktop combines sunlight with fill and bounce in linear light. The GL
path applies filmic tone mapping and sRGB to them independently, then adds
both in display space. Keep the sum linear until the fragment is finished.
The official export template embeds editable shader source strings. Replace
only GLSL text and pad the same span. No executable instructions change.
"""
# Godot submits each shadowed directional as a separate draw and adds their
# display-space values. The studio has two such lights. Accumulate them
# together before the display transform and discard the duplicate pass.
# Godot 4.5.1 stores the two shadowed directionals at the top of its
# eight-entry light buffer (7 and 6). They sample the same shadow atlas.
# This path only applies to the studio. Every outdoor scene uses four splits.
STUDIO_BEGIN = '''#if defined(LIGHT_USE_PSSM2) && !defined(USE_VERTEX_LIGHTING)
#ifndef BASE_PASS
discard;
#endif
for(uint jx=0u;jx<2u;jx++){
uint di=directional_shadow_index ^ jx;
#define directional_shadow_index di
#define PB_TWO_KEYS
#endif
'''
STUDIO_END = '''#ifdef PB_TWO_KEYS
}
#undef directional_shadow_index
#undef PB_TWO_KEYS
#endif
'''

# Sample the rear light from the fragment's view position. Reconstruct the
# same normal offset that the vertex shader applies to the first light.
# Four comparisons estimate occluder distance, then a spiral of samples
# widens the penumbra for objects raised above the studio floor.
STUDIO_LIGHT = '''#ifdef LIGHT_USE_PSSM2
#define PK(q) textureLod(directional_shadow_atlas,q,0.)
{
DirectionalShadowData s=directional_shadows[directional_shadow_index];
if(-vertex.z<s.shadow_split_offsets.y){
 bool k=-vertex.z<s.shadow_split_offsets.x;
 vec4 h=k?shadow_coord:shadow_coord2;
#ifdef PB_TWO_KEYS
 if(jx>0u){
  vec3 d=normal*(1.-max(0.,dot(s.direction,-normal)))*(k?s.shadow_normal_bias.x:s.shadow_normal_bias.y);
  h=(k?s.shadow_matrix1:s.shadow_matrix2)*vec4(vertex+d,1.);
 }
#endif
 vec3 p=h.xyz/h.w;
 mat4 t=transpose(k?s.shadow_matrix1:s.shadow_matrix2);
 float u=length(t[0].xyz),z=length(t[2].xyz),x=s.shadow_atlas_pixel_size;
 vec3 a=vec3(0.,0.,z),d=vec3(u*.065,0.,0.),q=p+a*.41;
 float c=PK(p),b=PK(q+d)+PK(q-d)+PK(q+d.yxz)+PK(q-d.yxz);
 if(c+b<4.999){
 float w=max(x*1.1,u*(.006+.113*max(1.-.25*(PK(p+.007*a)+PK(p+.2*a)+PK(p+.64*a)+PK(p+1.18*a)),.87*(1.-smoothstep(1.7,4.,b)))));
 float r=6.283*fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711,.00584))));
 vec2 l=vec2(cos(r),sin(r));
 for(int j=0;j<36;j++){
 vec2 v=l*w*sqrt((float(j)+.5)/36.);
 c+=PK(p+vec3(v,length(v)*z/u*.62));
 l=mat2(-.73737,.67549,-.67549,-.73737)*l;
 }
 directional_shadow=c/37.;
 }
}
}
#undef PK
#endif
'''


# Keep the four cascade comparisons and split interpolation. The daylight
# forest environments also set fog_sun_scatter to their desktop fog density.
# Integrate 12 stratified samples up to 94 m along the actual camera ray.
# The offset in each light matrix is the camera's shadow coordinate.
# Interpolating from it to the receiver samples real canopy occlusion.
# Use the desktop anisotropy (g=.54) and an exponential transmittance.
# The first four metres are kept clear. Terrain with custom distance fog
# still participates in the same scattering as the trees around it.
FOREST_LIGHT = '''#ifdef LIGHT_USE_PSSM4
{
 float depth_z=-vertex.z;
 DirectionalShadowData s=directional_shadows[directional_shadow_index];
 vec4 b=s.shadow_split_offsets;
#define PB(a) sample_shadow(directional_shadow_atlas,s.shadow_atlas_pixel_size,a)
 vec4 v=vec4(PB(shadow_coord),PB(shadow_coord2),PB(shadow_coord3),PB(shadow_coord4));
#undef PB
 vec4 lo=vec4(0.,b.xyz);
 int n=depth_z<b.x?0:depth_z<b.y?1:depth_z<b.z?2:3;
 if(depth_z<b.w){
  directional_shadow=v[n];
#ifdef LIGHT_USE_PSSM_BLEND
  if(n<3)directional_shadow=mix(v[n],v[min(n+1,3)],smoothstep(lo[n],b[n],depth_z));
#endif
 }
#ifdef BASE_PASS
if(scene_data.fog_sun_scatter>.002 && dot(vertex,vertex)>16.){
 float h=length(vertex),l=min(h,94.);
 float r=fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))));
 float a=1.-exp(-max(0.,l-4.)*scene_data.fog_sun_scatter),u=0.;
 for(int j=0;j<12;j++){
  float f=(float(j)+r)*l/(12.*max(h,.001)),q=f*depth_z;
  vec4 v=q<b.x?mix(s.shadow_matrix1[3],shadow_coord,f):
         q<b.y?mix(s.shadow_matrix2[3],shadow_coord2,f):
         q<b.z?mix(s.shadow_matrix3[3],shadow_coord3,f):
               mix(s.shadow_matrix4[3],shadow_coord4,f);
  u+=textureProjLod(directional_shadow_atlas,v,0.);
 }
 DirectionalLightData e=directional_lights[directional_shadow_index];
 float g=.7084/pow(1.2916-1.08*dot(normalize(vertex),e.direction),1.5);
 frag_color.rgb=mix(frag_color.rgb,vec3(.016,.019,.022)+e.color*(e.energy*.00265*u*min(3.6,g)),a);
 directional_shadow*=1.-a;
}
#endif

}
'''


def replace_region(template, start, stop, text, limit=1500):
    a, b = start.encode(), stop.encode()
    if template.count(a)!=1:raise ValueError('Unexpected Web template, check GLSL version: '+start)
    first=template.index(a)
    last=template.index(b,first+len(a))
    source=template[first:last].decode('ascii')
    if '\0' in source or len(source)>limit:raise ValueError('Unexpected shader boundary')
    result=text(source).encode('ascii')
    if len(result)>len(source):raise ValueError('Shader block overflows')
    return template[:first]+result.ljust(len(source))+template[last:]

def shadow_lighting(source):
    # Only reflow this GLSL fragment, preserving preprocessor lines and
    # the offsets of all other strings in the Web template.
    start=source.index('// PSSM2 shadows')
    stop=source.index('\n#endif //LIGHT_USE_PSSM4', start)
    code=STUDIO_BEGIN+source[:start]+STUDIO_LIGHT+FOREST_LIGHT+source[stop:]+STUDIO_END
    return ''.join(line+'\n' for line in
                   (row.split('//')[0].strip() for row in code.splitlines()) if line)


def integrate(template):
    template=replace_region(template, '#ifndef SHADOWS_DISABLED\n// Baked shadowmasks',
                            '#endif // !defined(ADDITIVE_OMNI) && !defined(ADDITIVE_SPOT)',
                            shadow_lighting,6100)
    template=replace_region(template, 'frag_color.rgb *= exposure;\n#ifdef APPLY_TONEMAPPING','\n#else // !BASE_PASS',lambda s:'')
    # Include the luminance multiplier once, after conversion as in Godot.
    return replace_region(template,'additive_light_color *= exposure;', 'frag_color.rgb *= scene_data.luminance_multiplier;',lambda s:'''frag_color.rgb+=additive_light_color;
#endif
 frag_color.rgb*=exposure;
#ifdef APPLY_TONEMAPPING
 frag_color.rgb=apply_tonemapping(frag_color.rgb,white);
#endif
 frag_color.rgb=linear_to_srgb(frag_color.rgb);
 ''')
