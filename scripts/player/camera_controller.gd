class_name CameraController
extends Node3D

const DESFASE := Vector3(0, 8, 12)
const K := 5.0
const DURACION_VIBRACION := 0.15
const SENSIBILIDAD := 0.005
const ALTURA_MIRADA := 3.0
const ADELANTO := 0.25
const ADELANTO_MAXIMO := 6.0
const SUAVIZADO_ADELANTO := 1.5
const GIRO_AUTOMATICO := 0.4

var objetivo: Node3D
var yaw: float = 0.0
var inclinacion: float = 0.0
var camara: Camera3D

var _vibracion: float = 0.0
var _adelanto := Vector3.ZERO
var _tiempo_vibracion: float = 0.0


func _ready() -> void:
	camara = Camera3D.new()
	camara.fov = 70.0
	camara.near = 0.2
	camara.far = 6000.0
	camara.current = true
	add_child(camara)
	Fx.sacudida_camara.connect(vibrar)


func vibrar(intensidad: float) -> void:
	if not GameState.ajustes.get("camera_shake", true):
		return
	_vibracion = maxf(_vibracion, intensidad)
	_tiempo_vibracion = DURACION_VIBRACION


func desfase_actual() -> Vector3:
	var inclinado := Basis(Vector3.RIGHT, inclinacion) * DESFASE
	return Basis(Vector3.UP, yaw) * inclinado


func posicion_meta() -> Vector3:
	return objetivo.global_position + desfase_actual() + _adelanto


func actualizar(dt: float) -> void:
	if objetivo == null:
		return
	_seguir_camino(dt)
	global_position = Curvas.acercar(global_position, posicion_meta(), K, dt)
	look_at(objetivo.global_position + Vector3(0, ALTURA_MIRADA, 0) + _adelanto * 0.4, Vector3.UP)
	if _tiempo_vibracion > 0.0:
		_tiempo_vibracion -= dt
		var fuerza := _vibracion * clampf(_tiempo_vibracion / DURACION_VIBRACION, 0.0, 1.0)
		camara.h_offset = randf_range(-1.0, 1.0) * fuerza * 0.2
		camara.v_offset = randf_range(-1.0, 1.0) * fuerza * 0.2
	else:
		_vibracion = 0.0
		camara.h_offset = 0.0
		camara.v_offset = 0.0


## La cámara se adelanta hacia donde caminas y, al moverte de lado,
## gira suavemente para acompañar la ruta (si el ajuste está activo).
func _seguir_camino(dt: float) -> void:
	var meta := Vector3.ZERO
	if GameState.ajustes.get("camera_follow", true) and objetivo is CharacterBody3D:
		var vel: Vector3 = objetivo.velocity
		vel.y = 0.0
		meta = (vel * ADELANTO).limit_length(ADELANTO_MAXIMO)
		var local := Basis(Vector3.UP, yaw).inverse() * vel
		var lateral := local.x / maxf(vel.length(), 0.001)
		if vel.length() > 3.0 and absf(lateral) > 0.5 and not Input.is_action_pressed("camera_orbit") and not GameState.hay_panel_abierto():
			yaw -= lateral * GIRO_AUTOMATICO * dt
	_adelanto = Curvas.acercar(_adelanto, meta, SUAVIZADO_ADELANTO, dt)


func saltar_a(posicion: Vector3) -> void:
	_adelanto = Vector3.ZERO
	if objetivo != null:
		global_position = posicion + desfase_actual()


func _process(delta: float) -> void:
	actualizar(delta)


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion and Input.is_action_pressed("camera_orbit"):
		yaw -= evento.relative.x * SENSIBILIDAD
		inclinacion = clampf(inclinacion - evento.relative.y * SENSIBILIDAD, -0.6, 0.35)
