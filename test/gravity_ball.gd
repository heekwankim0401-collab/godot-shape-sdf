# The gravity example from the README, run by the tests: pulls this body towards the
# closest surface of `planet`, whatever its supported shapes are.
extends RigidBody3D

@export var planet: CollisionObject3D  # any body or area with supported shapes
@export var strength := 9.8

func _ready() -> void:
	gravity_scale = 0.0  # don't add the project's default gravity

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var hit := ShapeSDF3D.query_object(planet, state.transform.origin)
	if hit.is_empty():
		return
	var normal: Vector3 = hit["normal"]
	state.apply_central_force(-normal * strength * mass)
