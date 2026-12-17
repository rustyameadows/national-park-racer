"""Keep the desktop shaders in linear light in Godot 4.5 WebGL 2.

Godot Compatibility expects display-encoded ALBEDO and EMISSION whereas
Forward+ consumes linear values. Convert only at the shader boundaries. Leave
canvas art, built-in materials, control masks, normals and data maps alone.
"""
from pathlib import Path
import re
def adapt(shader):
    sky='shader_type sky;' in shader
    start=re.search(r'void\s+'+ ('sky' if sky else 'fragment')+r'\s*\(\s*\)\s*\{',shader)
    if not start or 'pb_display(' in shader:return shader
    end=start.end()
    depth=1
    for match in re.finditer(r'//[^\n]*|/\*[\s\S]*?\*/|[{}]',shader[start.end():]):
        if match[0]=='{':depth+=1
        if match[0]=='}':depth-=1
        if depth==0:
            end+=match.start()
            break
    assert depth==0,shader[:200]
    prefix=shader[:start.start()]
    body=shader[start.start():end].replace('OUTPUT_IS_SRGB','false')
    src=re.findall(r'uniform\s+vec3\s+(\w+)\s*:\s*source_color',prefix)
    for color in src:
        body=re.sub(r'\b'+color+r'\b',f'pb_linear({color})',body)
    for pattern in ('texture(cork,xy).rgb','textureLod(panorama,uv,0.).rgb'):
        body=body.replace(pattern,'pb_linear('+pattern+')')
    if 'pb_linear(' in body:
        prefix+='\nvec3 pb_linear(vec3 x){return x*(x*(x*.305306011+.682171111)+.012522878);}\n'
    lines=[]
    for key in (['COLOR'] if sky else ['ALBEDO','EMISSION']):
        if not re.search(r'\b'+key+r'\b\s*[+*\-/]?=',body):continue
        lines.append(key+'=pb_display('+key+');')
    if lines:
        prefix+='\nvec3 pb_display(vec3 c){return max(1.055*pow(max(c,vec3(0.)),vec3(.416666667))-.055,vec3(0.));}\n'
    return prefix+body+'\n'+'\n'.join(lines)+'\n'+shader[end:]
def convert(path):
    for f in path.rglob('*'):
        if f.suffix not in ('.gd','.gdshader','.gdshaderinc'):continue
        text=f.read_text()
        if f.name=='dawn.gdshaderinc':
            text=re.sub(r'(textureLod\(sunrise,.*?\)\.rgb)',r'pow(\1,vec3(2.2))',text)
        if f.suffix=='.gd':
            fields=text.split('"""')
            for i in range(1,len(fields),2):
                if 'shader_type spatial;' in fields[i]:fields[i]=adapt(fields[i])
            text='"""'.join(fields)
        elif text.strip().startswith(('shader_type spatial;','shader_type sky;')):
            text=adapt(text)
        if text!=f.read_text():f.write_text(text)
if __name__=='__main__':convert(Path('dev'))
