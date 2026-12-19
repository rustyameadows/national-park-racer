extends RefCounted
## These two imported textures belong exclusively to the WebGL environment.
## They are mounted before the first legacy scene or its materials are built.
static var sunrise:Texture2D
static var cork:Texture2D

static func mount()->bool:
	sunrise=load("res://legacy/sunrise.ctex") as Texture2D
	cork=load("res://legacy/cork.ctex") as Texture2D
	return sunrise!=null and cork!=null
