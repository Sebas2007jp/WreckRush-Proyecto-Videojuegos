class_name BossSpikes
extends Node3D
## Púas que salen del suelo en la zona de un ataque del coloso.
## Se levantan (subida), se quedan (permanencia) y se retraen (bajada).
## Mientras están arriba hieren al jugador, salvo que esté en dash (invulnerable).

var radio: float = 14.0
var radio_interior: float = 0.0

var _activo: Callable
var _puas: Array[Dictionary] = []
var _tiempo: float = 0.0
var _duracion_total: float = 0.0
var _enfriamiento_dano: float = 0.0
var _jugador: Player


## Crea las púas centradas en `centro`. `activo` es una función que dice si la pelea sigue.
static func emerger(padre: Node, centro: Vector3, radio_: float, radio_interior_: float, activo: Callable) -> BossSpikes:
	var puas := BossSpikes.new()
	puas.radio = radio_
	puas.radio_interior = radio_interior_
	puas._activo = activo
	padre.add_child(puas)
	puas.global_position = Vector3(centro.x, 0.0, centro.z)
	return puas


static func cantidad_para(radio_: float, radio_interior_: float) -> int:
	var area := PI * (radio_ * radio_ - radio_interior_ * radio_interior_)
	return clampi(roundi(area * float(GameConfig.PUAS["densidad"])), 1, int(GameConfig.PUAS["maximo"]))


## Reparte puntos de forma pareja (espiral de Vogel) dentro de un disco o de un anillo.
static func posiciones(radio_: float, radio_interior_: float, cantidad: int) -> Array[Vector2]:
	var lista: Array[Vector2] = []
	var angulo_dorado := PI * (3.0 - sqrt(5.0))
	for i in cantidad:
		var f := (float(i) + 0.5) / float(cantidad)
		var r := sqrt(radio_interior_ * radio_interior_ + (radio_ * radio_ - radio_interior_ * radio_interior_) * f)
		var a := float(i) * angulo_dorado
		lista.append(Vector2(cos(a), sin(a)) * r)
	return lista


## 0 = escondida, 1 = totalmente arriba. `local` es el tiempo desde que le toca salir.
static func factor_altura(local: float) -> float:
	var subida := float(GameConfig.PUAS["subida"])
	var permanencia := float(GameConfig.PUAS["permanencia"])
	var bajada := float(GameConfig.PUAS["bajada"])
	if local <= 0.0:
		return 0.0
	if local < subida:
		return local / subida
	if local < subida + permanencia:
		return 1.0
	if local < subida + permanencia + bajada:
		return 1.0 - (local - subida - permanencia) / bajada
	return 0.0


func _ready() -> void:
	var altura := float(GameConfig.PUAS["altura"])
	var ancho := float(GameConfig.PUAS["radio"]) * 2.0
	var material := Formas.material(GameColors.ROJO, 0.45, 0.3, 0.9)
	var onda := float(GameConfig.PUAS["onda"])
	for p in posiciones(radio, radio_interior, cantidad_para(radio, radio_interior)):
		var nodo := Formas.malla(self, "cone", Vector3(ancho, altura, ancho), Vector3(p.x, 0.0, p.y), material)
		nodo.scale = Vector3(1.0, 0.01, 1.0)
		# La onda sale del centro hacia afuera.
		var retraso := clampf(p.length() / radio, 0.0, 1.0) * onda
		_puas.append({"nodo": nodo, "retraso": retraso, "punta": 0.0})
	_duracion_total = onda + float(GameConfig.PUAS["subida"]) + float(GameConfig.PUAS["permanencia"]) + float(GameConfig.PUAS["bajada"])
	Sfx.reproducir("romper", -8.0, 1.5)


func _physics_process(delta: float) -> void:
	_tiempo += delta
	_enfriamiento_dano = maxf(_enfriamiento_dano - delta, 0.0)
	var altura := float(GameConfig.PUAS["altura"])
	for p in _puas:
		var f := factor_altura(_tiempo - float(p["retraso"]))
		var nodo: MeshInstance3D = p["nodo"]
		nodo.scale.y = maxf(f, 0.01)
		nodo.position.y = altura * f * 0.5
		p["punta"] = altura * f
	if _tiempo >= _duracion_total:
		queue_free()
		return
	_herir_jugador()


func _herir_jugador() -> void:
	if _enfriamiento_dano > 0.0:
		return
	if _activo.is_valid() and not bool(_activo.call()):
		return
	if _jugador == null:
		_jugador = get_tree().get_first_node_in_group("player") as Player
	if _jugador == null or _jugador.muerto or _jugador.esta_invulnerable():
		return
	var pos := _jugador.global_position
	var alcance := float(GameConfig.PUAS["radio"]) + Player.RADIO_CAPSULA
	var minimo := float(GameConfig.PUAS["altura"]) * 0.5
	for p in _puas:
		var punta: float = p["punta"]
		if punta < minimo:
			continue
		var c: Vector3 = (p["nodo"] as Node3D).global_position
		if Vector2(pos.x - c.x, pos.z - c.z).length() <= alcance and pos.y < punta - 0.3:
			_jugador.tomar_dano(float(GameConfig.PUAS["dano"]))
			_enfriamiento_dano = float(GameConfig.PUAS["enfriamiento_dano"])
			return
