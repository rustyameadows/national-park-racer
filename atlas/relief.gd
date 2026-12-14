extends RefCounted
## Neutral RGB data baked by geography/tour/relief.py and facets.py.
## The regional relief maps end with packed MultiMesh crown transforms.
static func read_map(path:String, tail:StreamPeerBuffer=null)->ImageTexture:
	var packed:=FileAccess.get_file_as_bytes(path)
	var buffer:=tail if tail!=null else StreamPeerBuffer.new()
	buffer.data_array=packed.slice(4).decompress(packed.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
	var width:=buffer.get_32()
	var height:=buffer.get_32()
	var pixels:PackedByteArray=buffer.get_data(width*height*3)[1]
	var img:=Image.create_from_data(width,height,false,Image.FORMAT_RGB8,pixels)
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
