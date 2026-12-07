class_name Iconos
extends RefCounted
## Carga los iconos PNG de assets/iconos. Si Godot aún no los importó
## (primer arranque), los lee directo del archivo para que nunca falten.

const CARPETA := "res://assets/iconos/"

static var _cache: Dictionary = {}


static func textura(nombre: String) -> Texture2D:
	if _cache.has(nombre):
		return _cache[nombre]
	var ruta := "%s%s.png" % [CARPETA, nombre]
	var tex: Texture2D = null
	if ResourceLoader.exists(ruta):
		tex = load(ruta) as Texture2D
	if tex == null:
		var imagen := Image.load_from_file(ProjectSettings.globalize_path(ruta))
		if imagen != null and not imagen.is_empty():
			tex = ImageTexture.create_from_image(imagen)
	_cache[nombre] = tex
	return tex


static func rect(nombre: String, lado: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = textura(nombre)
	r.custom_minimum_size = Vector2(lado, lado)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
