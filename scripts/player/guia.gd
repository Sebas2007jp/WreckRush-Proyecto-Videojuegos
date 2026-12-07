class_name Guia
extends Node
## Señalización de objetivos: te dice QUÉ toca hacer y A DÓNDE ir.
## Muestra un cartel de objetivo (con distancia), una flecha alrededor del
## jugador, una baliza de luz en el destino y el indicador del dash.

const DISTANCIA_FLECHA := 8.5
const DISTANCIA_OCULTAR := 14.0
const INTERVALO := 0.25

var jugador: Player
var ciudad: CityWorld

var _destino: Dictionary = {}
var _tiempo: float = 0.0
var _flecha: Node3D
var _capa: CanvasLayer
var _cartel: PanelContainer
var _cartel_icono: TextureRect
var _cartel_texto: Label
var _dash_caja: Control
var _dash_icono: TextureRect
var _dash_barra: ProgressBar


## Decide el objetivo actual. Función pura: solo mira el contexto que recibe.
## ctx: distrito, meta (Array del plan), zona_trabajo, coloso_zona, abiertas {zona: bool},
## puede_pagar_zona {zona: bool}, alcanza_mejora, rotos, umbral, puede_retar.
## Devuelve {accion, lugar, zona, texto}.
static func decidir(ctx: Dictionary) -> Dictionary:
	var req := _requerimiento(ctx)
	var distrito: String = ctx["distrito"]
	var lugar: String = req["lugar"]
	if lugar == distrito:
		return req
	if distrito == "plaza":
		var zona: String = req["zona"] if req["accion"] == "desbloquear" else lugar
		return {"accion": "portal", "lugar": "plaza", "zona": zona,
			"texto": "ENTRA AL PORTAL DE LA %s · %s" % [_nombre_isla(zona), req["texto"]]}
	var texto := "VUELVE A LA PLAZA POR EL PORTAL NARANJA"
	if lugar != "plaza":
		texto += " Y VE A LA %s" % _nombre_isla(lugar)
	return {"accion": "retorno", "lugar": distrito, "zona": "plaza", "texto": texto}


static func _nombre_isla(zona: String) -> String:
	var z: Dictionary = GameConfig.ZONAS[zona]
	return "ISLA %d (%s)" % [int(z["isla"]), z["nombre"]]


static func _romper(zona: String, texto: String) -> Dictionary:
	return {"accion": "romper", "lugar": zona, "zona": zona, "texto": texto}


static func _desbloquear(ctx: Dictionary, zona: String) -> Dictionary:
	if ctx["puede_pagar_zona"].get(zona, false):
		return {"accion": "desbloquear", "lugar": "plaza", "zona": zona,
			"texto": "DESBLOQUEA LA %s PISANDO SU PORTAL" % _nombre_isla(zona)}
	return _romper(ctx["zona_trabajo"], "ROMPE OBJETOS PARA JUNTAR CHATARRA Y COMPRAR LA %s" % _nombre_isla(zona))


static func _requerimiento(ctx: Dictionary) -> Dictionary:
	var meta: Array = ctx["meta"]
	if meta.is_empty():
		return {"accion": "maestria", "lugar": ctx["coloso_zona"], "zona": ctx["coloso_zona"],
			"texto": "¡LISTO! REPITE AL COLOSO PARA GANAR ESTRELLAS DE MAESTRÍA"}
	match meta[0]:
		"zona":
			return _desbloquear(ctx, String(meta[1]))
		"coloso":
			var z: String = ctx["coloso_zona"]
			if not ctx["abiertas"].get(z, false):
				return _desbloquear(ctx, z)
			if int(ctx["rotos"]) < int(ctx["umbral"]):
				return _romper(z, "ROMPE OBJETOS PARA DESPERTAR AL COLOSO (%d/%d)" % [int(ctx["rotos"]), int(ctx["umbral"])])
			if not ctx["puede_retar"]:
				if ctx["alcanza_mejora"]:
					return _mejoras()
				return _romper(z, "ROMPE OBJETOS Y MEJORA EL DAÑO ANTES DE RETAR AL COLOSO")
			return {"accion": "coloso", "lugar": z, "zona": z, "texto": "VE CON EL COLOSO Y PRESIONA E EN SU CONSOLA"}
	if ctx["alcanza_mejora"]:
		return _mejoras()
	return _romper(ctx["zona_trabajo"], "ROMPE OBJETOS PARA JUNTAR CHATARRA")


static func _mejoras() -> Dictionary:
	return {"accion": "mejoras", "lugar": "plaza", "zona": "plaza",
		"texto": "COMPRA UNA MEJORA EN LA ESTACIÓN DE MEJORAS (O PRESIONA U)"}


static func icono_de(accion: String) -> String:
	match accion:
		"coloso", "pelea", "maestria":
			return "coloso"
		"mejoras":
			return "martillo"
		"portal", "desbloquear", "retorno":
			return "portal"
	return "chatarra"


func _ready() -> void:
	_flecha = Node3D.new()
	var prisma := Formas.malla(_flecha, "prism", Vector3(4.4, 4.0, 0.2), Vector3.ZERO, Formas.material(GameColors.CIAN, 0.4, 0.0, 2.6), false)
	prisma.rotation.x = -PI * 0.5
	_flecha.visible = false
	add_child(_flecha)
	_construir_interfaz()


func _construir_interfaz() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 2
	add_child(_capa)
	_cartel = PanelContainer.new()
	_cartel.position = Vector2(16, 214)
	_cartel.custom_minimum_size = Vector2(250, 0)
	_cartel.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.1, 0.16, 0.2, 0.85), GameColors.CIAN, 10, 2, 6))
	_cartel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	_cartel_icono = Iconos.rect("objetivo", 32)
	fila.add_child(_cartel_icono)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cartel_texto = UIKit.etiqueta("", 13, GameColors.BLANCO)
	_cartel_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cartel_texto.custom_minimum_size = Vector2(190, 0)
	col.add_child(_cartel_texto)
	fila.add_child(col)
	_cartel.add_child(fila)
	_capa.add_child(_cartel)
	_dash_caja = Control.new()
	_dash_caja.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dash_caja.anchor_left = 0.5
	_dash_caja.anchor_right = 0.5
	_dash_caja.offset_left = 92
	_dash_caja.offset_right = 156
	_dash_caja.offset_top = -86
	_dash_caja.offset_bottom = -16
	_dash_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := Panel.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.add_theme_stylebox_override("panel", UIKit.estilo(Color("#2B2F36"), GameColors.CIAN.darkened(0.3), 12, 3, 0))
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash_caja.add_child(fondo)
	_dash_icono = Iconos.rect("dash", 44)
	_dash_icono.position = Vector2(10, 4)
	_dash_caja.add_child(_dash_icono)
	_dash_barra = UIKit.barra(GameColors.CIAN, Vector2(0, 8))
	_dash_barra.position = Vector2(8, 52)
	_dash_barra.size = Vector2(48, 8)
	_dash_barra.max_value = 1.0
	_dash_caja.add_child(_dash_barra)
	var tecla := UIKit.etiqueta("MAYÚS", 10, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_CENTER)
	tecla.position = Vector2(0, 38)
	tecla.size = Vector2(64, 14)
	tecla.add_theme_constant_override("outline_size", 2)
	_dash_caja.add_child(tecla)
	_capa.add_child(_dash_caja)


func contexto() -> Dictionary:
	var meta := GameState.meta_pendiente()
	var distrito := AmbienceController.distrito_en(jugador.global_position)
	var coloso_zona := String(GameConfig.ORDEN_ZONAS[0])
	var rotos := 0
	var umbral := 0
	if not meta.is_empty() and meta[0] == "coloso":
		var datos: Dictionary = GameConfig.COLOSOS[int(meta[1]) - 1]
		coloso_zona = datos["zona"]
		rotos = GameState.rotos_en(coloso_zona)
		umbral = int(datos["giro_cabeza"])
	elif meta.is_empty():
		coloso_zona = String(GameConfig.ORDEN_ZONAS[GameConfig.ORDEN_ZONAS.size() - 1])
	var abiertas := {}
	var pagar := {}
	var zona_trabajo := String(GameConfig.ORDEN_ZONAS[0])
	for id in GameConfig.ORDEN_ZONAS:
		abiertas[id] = GameState.zona_abierta(id)
		pagar[id] = GameState.scrap >= int(GameConfig.ZONAS[id]["costo"])
		if abiertas[id]:
			zona_trabajo = id
	if distrito != "plaza" and abiertas.get(distrito, false):
		zona_trabajo = distrito
	var tipo_mejora := "damage"
	if not meta.is_empty() and meta[0] == "attack_speed":
		tipo_mejora = "attack_speed"
	return {
		"distrito": distrito, "meta": meta, "zona_trabajo": zona_trabajo, "coloso_zona": coloso_zona,
		"abiertas": abiertas, "puede_pagar_zona": pagar,
		"alcanza_mejora": GameState.scrap >= GameState.precio_mejora(tipo_mejora),
		"rotos": rotos, "umbral": umbral, "puede_retar": GameState.puede_retar_coloso(),
	}


func _coloso_de(zona: String) -> Coloso:
	for c in ciudad.colosos:
		if c.datos.get("zona", "") == zona:
			return c
	return null


func _coloso_en_pelea() -> Coloso:
	for c in ciudad.colosos:
		if c.en_pelea():
			return c
	return null


func _destruible_cercano(zona: String) -> Variant:
	var mejor: Variant = null
	var mejor_d := INF
	for o in ciudad.destructibles:
		if not is_instance_valid(o) or not o.activo or o.zona != zona:
			continue
		var d := o.global_position.distance_squared_to(jugador.global_position)
		if d < mejor_d:
			mejor_d = d
			mejor = o.global_position
	return mejor


func _calcular_destino() -> Dictionary:
	var pelea := _coloso_en_pelea()
	if pelea != null:
		return {"accion": "pelea", "posicion": pelea.global_position,
			"texto": "DERROTA AL COLOSO: ROMPE SUS PLACAS Y ESQUIVA CON DASH (BLOQ MAYÚS)"}
	var d := decidir(contexto())
	var posicion: Variant = null
	match d["accion"]:
		"romper":
			posicion = _destruible_cercano(d["zona"])
			if posicion == null:
				var c: Vector2 = GameConfig.ZONAS[d["zona"]]["centro"]
				posicion = Vector3(c.x, 0, c.y)
		"coloso", "maestria":
			var col := _coloso_de(d["zona"])
			if col != null:
				posicion = col.to_global(Vector3(0, 0, 44))
		"mejoras":
			posicion = ciudad.estaciones.get("upgrades")
		"portal", "desbloquear":
			posicion = ciudad.posicion_portal(d["zona"], jugador.global_position)
		"retorno":
			posicion = ciudad.posicion_portal("plaza", jugador.global_position)
	d["posicion"] = posicion
	return d


func _process(delta: float) -> void:
	if jugador == null or ciudad == null or not is_instance_valid(jugador):
		return
	_dash_barra.value = jugador.dash_carga()
	var listo := jugador.dash_carga() >= 1.0
	_dash_icono.modulate = Color.WHITE if listo else Color(0.45, 0.5, 0.55, 0.9)
	var mostrar := GameState.tutorial_completo and not jugador.muerto
	_cartel.visible = mostrar and _destino.has("texto")
	if not mostrar:
		_flecha.visible = false
		return
	_tiempo -= delta
	if _tiempo <= 0.0:
		_tiempo = INTERVALO
		_destino = _calcular_destino()
		var tex := Iconos.textura(icono_de(_destino["accion"]))
		_cartel_icono.texture = tex
		_cartel_texto.text = _destino["texto"]
	var pos: Variant = _destino.get("posicion")
	if pos == null:
		_flecha.visible = false
		return
	var hacia: Vector3 = pos - jugador.global_position
	hacia.y = 0.0
	var distancia := hacia.length()
	var lejos := distancia > DISTANCIA_OCULTAR
	_flecha.visible = lejos
	if lejos:
		var dir := hacia.normalized()
		_flecha.global_position = jugador.global_position + dir * DISTANCIA_FLECHA + Vector3(0, 0.5, 0)
		_flecha.rotation.y = atan2(-dir.x, -dir.z)
		_flecha.scale = Vector3.ONE * (0.9 + 0.2 * Curvas.pulso(Time.get_ticks_msec() / 1000.0, 1.6))
