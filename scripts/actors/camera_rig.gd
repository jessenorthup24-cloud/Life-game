class_name CameraRig
extends Node3D
## Third-person camera: lagged follow, spring-arm collision, over-the-shoulder
## aim, recoil that climbs and settles, and trauma-based shake.

var target: Node3D
var yaw := 0.0
var pitch := -0.2
var aim_blend := 0.0
var zoom := 1.0
var crouch_blend := 0.0
var trauma := 0.0
var recoil_pitch := 0.0
var recoil_yaw := 0.0
var _recoil_vel := Vector2.ZERO

var arm: SpringArm3D
var cam: Camera3D
var _noise := FastNoiseLite.new()
var _t := 0.0
var _pivot := Vector3.ZERO
const BASE_FOV := 68.0

func _ready() -> void:
	top_level = true
	arm = SpringArm3D.new()
	arm.collision_mask = 1
	arm.margin = 0.15
	var sph := SphereShape3D.new()
	sph.radius = 0.18
	arm.shape = sph
	add_child(arm)
	cam = Camera3D.new()
	cam.fov = BASE_FOV
	cam.near = 0.05
	cam.far = 600.0
	arm.add_child(cam)
	cam.current = true
	_noise.frequency = 3.0
	if target:
		_pivot = target.global_position

func add_trauma(a: float) -> void:
	trauma = clampf(trauma + a, 0.0, 1.0)

## Gun kick: pitch climbs, yaw jitters; most of it springs back.
func kick(up_deg: float, side_deg: float) -> void:
	_recoil_vel += Vector2(deg_to_rad(up_deg) * 18.0, deg_to_rad(side_deg) * 18.0)

func forward() -> Vector3:
	return -cam.global_transform.basis.z

func _process(delta: float) -> void:
	if target == null:
		return
	_t += delta
	if _t <= delta * 1.5:
		_pivot = target.global_position + Vector3(0, 1.55, 0)
	var look := GameInput.look * 0.0035 * GameInput.look_sensitivity * lerpf(1.0, 0.55, aim_blend) / zoom
	GameInput.look = Vector2.ZERO
	yaw -= look.x
	pitch = clampf(pitch - look.y, deg_to_rad(-75), deg_to_rad(65))
	# recoil spring
	recoil_pitch += _recoil_vel.x * delta
	recoil_yaw += _recoil_vel.y * delta
	_recoil_vel = _recoil_vel.lerp(Vector2.ZERO, 1.0 - exp(-delta * 22.0))
	var settle := 1.0 - exp(-delta * 6.0)
	# 25% of the climb stays (you have to pull down), the rest settles
	pitch += recoil_pitch * settle * 0.25
	yaw += recoil_yaw * settle * 0.25
	recoil_pitch -= recoil_pitch * settle
	recoil_yaw -= recoil_yaw * settle
	pitch = clampf(pitch, deg_to_rad(-75), deg_to_rad(65))
	# lagged follow: a little behind horizontally, softer vertically (weight)
	var head := target.global_position + Vector3(0, lerpf(1.55, 1.05, crouch_blend), 0)
	_pivot.x = lerpf(_pivot.x, head.x, 1.0 - exp(-delta * 14.0))
	_pivot.z = lerpf(_pivot.z, head.z, 1.0 - exp(-delta * 14.0))
	_pivot.y = lerpf(_pivot.y, head.y, 1.0 - exp(-delta * 9.0))
	global_position = _pivot
	trauma = maxf(trauma - delta * 1.6, 0.0)
	var sh := trauma * trauma
	var shake := Vector3(_noise.get_noise_2d(_t * 60.0, 0.0), _noise.get_noise_2d(0.0, _t * 60.0),
		_noise.get_noise_2d(_t * 60.0, 50.0)) * sh
	rotation = Vector3(pitch + recoil_pitch + shake.x * 0.08, yaw + recoil_yaw + shake.y * 0.08, shake.z * 0.06)
	arm.spring_length = lerpf(3.3, 1.35, aim_blend)
	arm.position = Vector3(lerpf(0.35, 0.55, aim_blend), lerpf(0.05, 0.12, aim_blend), 0)
	cam.fov = lerpf(cam.fov, BASE_FOV / lerpf(1.0, zoom, aim_blend), 1.0 - exp(-delta * 12.0))
