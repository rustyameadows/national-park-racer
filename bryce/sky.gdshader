shader_type sky;
#include "res://lighting/dawn.gdshaderinc"

void sky(){
	COLOR=daybreak(EYEDIR,asin(clamp(EYEDIR.y,-1.,1.)));
}
