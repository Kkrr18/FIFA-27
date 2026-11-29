class_name HumanoidMeshFactory
extends RefCounted
## Primitives for the placeholder character body.
##
## The stage-3 character is built from engine primitives on purpose: no binary
## asset, no licence question, no import step, and it works identically on
## desktop and mobile. The parts are hung on the same skeleton a rigged glTF
## character will use in stage 8, so replacing them means replacing meshes, not
## rewriting the character.
##
## Keep every mesh here low-poly: with 22 players on the pitch, every triangle
## and every draw call is multiplied by 22.

## Capsule along Y, `height` including both caps.
static func capsule(radius: float, height: float, segments := 10) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 4
	return mesh


static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func sphere(radius: float, segments := 10) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = 6
	return mesh


## Dome for hair, so it caps the skull instead of swallowing the face.
static func dome(radius: float, segments := 12) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius
	mesh.is_hemisphere = true
	mesh.radial_segments = segments
	mesh.rings = 4
	return mesh


static func material(color: Color, roughness := 0.7, metallic := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metallic
	return result
