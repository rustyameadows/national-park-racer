"""Godot 4.5.1 Web shader adaptation. See drivers/gles3/shaders/scene.glsl.
The desktop combines sunlight with fill and bounce in linear light. The GL
path applies filmic tone mapping and sRGB to them independently, then adds
both in display space. Keep the sum linear until the fragment is finished.
The official export template embeds editable shader source strings. Replace
only GLSL text and pad the same span. No executable instructions change.
"""
def replace_region(template, start, stop, text):
    a, b = start.encode(), stop.encode()
    if template.count(a)!=1:raise ValueError('Unexpected Web template, check GLSL version: '+start)
    first=template.index(a)
    last=template.index(b,first+len(a))
    source=template[first:last].decode('ascii')
    if '\0' in source or len(source)>1500:raise ValueError('Unexpected shader boundary')
    result=text(source).encode('ascii')
    if len(result)>len(source):raise ValueError('Shader block overflows')
    return template[:first]+result.ljust(len(source))+template[last:]

def integrate(template):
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
