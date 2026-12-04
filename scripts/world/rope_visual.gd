extends MeshInstance3D
## Stretches this cylinder between two nodes (wrecking-ball chain).
var a: Node3D
var b: Node3D
func _process(_d: float) -> void:
	if a == null or b == null:
		return
	var p0 := a.global_position
	var p1 := b.global_position
	var len := p0.distance_to(p1)
	if len < 0.01:
		return
	global_position = (p0 + p1) * 0.5
	var y := (p1 - p0) / len
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	global_basis = Basis(x, y * len, x.cross(y))
