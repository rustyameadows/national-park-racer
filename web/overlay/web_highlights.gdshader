shader_type canvas_item;
render_mode unshaded;
vec3 bright(vec3 c){
 float energy=dot(c,vec3(.299,.587,.114));
 float hot=max(max(c.r,c.g),c.b);
 float glow=smoothstep(.68,.96,.5*(hot+energy));
 return c*glow*glow;
}
void fragment(){
 vec2 px=TEXTURE_PIXEL_SIZE;
 vec3 c=bright(texture(TEXTURE,UV+px).rgb);
 c+=bright(texture(TEXTURE,UV-px).rgb);
 c+=bright(texture(TEXTURE,UV+vec2(px.x,-px.y)).rgb);
 c+=bright(texture(TEXTURE,UV+vec2(-px.x,px.y)).rgb);
 COLOR=vec4(c*.25,1.);
}
