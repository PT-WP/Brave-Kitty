class_name PetPose
extends SkeletonModifier3D
## Procedural "crouch down and stroke the cat" pose for the pedestrian rigs
## (Quaternius characters have no such clip). Works in world space so it does
## not depend on the rig's bone axes: the hips drop, feet stay planted (two-bone
## IK), the spine leans forward and the right hand strokes along the cat's back.
## `influence` (from SkeletonModifier3D) fades the pose in and out.

## The pedestrian (its -Z is "forward").
var body: Node3D
## World point on the cat's back the hand strokes around.
var target := Vector3.ZERO
## Direction the stroke runs along (the cat's body axis), world space.
var stroke_axis := Vector3.FORWARD

## 0 = the cat stands, 1 = it lies curled up (bend down further).
var low := 0.0

const KNEE_H := 0.07  ## knee joint height when kneeling (m)
const HIPS_BACK := 0.05
const TOE_TILT := 1.1  ## kneeling foot: toes on the ground, heel up (rad)
const LOW_LEAN := 0.42  ## extra lean per joint to reach a cat lying on the ground
const LEAN := [0.3, 0.28]  ## forward lean of abdomen / chest (rad)
const STROKE_LEN := 0.13
const STROKE_SPEED := 3.6

var _b := {}
var _t := 0.0


func _bone(sk: Skeleton3D, n: String) -> int:
	if not _b.has(n):
		_b[n] = sk.find_bone(n)
	return _b[n]


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or body == null or influence <= 0.001:
		return
	_t += delta
	for n in ["Body", "Hips", "Abdomen", "Chest", "Neck", "Head", "UpperLeg.L", "LowerLeg.L", "Foot.L", "UpperLeg.R",
			"LowerLeg.R", "Foot.R", "UpperArm.R", "LowerArm.R", "Wrist.R", "Middle1.R", "Torso",
			"UpperArm.L", "LowerArm.L", "Wrist.L"]:
		if _bone(sk, n) < 0:
			return
	var X := sk.global_transform
	var fwd := -body.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var up := Vector3.UP
	var right := fwd.cross(up).normalized()

	# which way the rig's .R side points (so it works whatever the rig axes are)
	var rs := 1.0 if (_wpos(sk, X, _bone(sk, "UpperLeg.R")) - _wpos(sk, X, _bone(sk, "UpperLeg.L"))).dot(right) > 0.0 else -1.0
	var ground := body.global_position.y
	var feet := {}
	for s in ["L", "R"]:
		var fb := _bone(sk, "Foot." + s)
		feet[s] = {"pos": X * sk.get_bone_global_pose(fb).origin, "basis": sk.get_bone_global_pose(fb).basis}
	var thigh := _len(sk, X, _bone(sk, "UpperLeg.R"), _bone(sk, "LowerLeg.R"))
	var shin := _len(sk, X, _bone(sk, "LowerLeg.R"), _bone(sk, "Foot.R"))

	# 1. kneel: hips sink to about thigh length above the ground
	# ("Body" is the common parent of the spine and both legs in these rigs)
	var hb := _bone(sk, "Body")
	var hp := sk.get_bone_global_pose(hb)
	var sink := _wpos(sk, X, _bone(sk, "UpperLeg.R")).y - (ground + thigh + KNEE_H + 0.03)
	var hw := X * hp.origin - fwd * HIPS_BACK - up * sink
	sk.set_bone_global_pose(hb, Transform3D(hp.basis, X.affine_inverse() * hw))

	# 2a. right knee on the ground under the hip, shin lying flat behind it
	var ulr := _bone(sk, "UpperLeg.R")
	var llr := _bone(sk, "LowerLeg.R")
	var hip_r := _wpos(sk, X, ulr)
	var knee_r := Vector3(hip_r.x, ground + KNEE_H, hip_r.z) + fwd * 0.04
	_aim(sk, X, ulr, llr, knee_r - hip_r)
	var foot_r := knee_r - fwd * shin * 0.97
	foot_r.y = ground + 0.07
	_aim(sk, X, llr, -1, foot_r - _wpos(sk, X, llr))
	# feet are separate IK bones under Root in these rigs: place them explicitly
	var fbr := _bone(sk, "Foot.R")
	var inv := X.affine_inverse()
	var tip := Basis((X.basis.inverse() * right).normalized(), -TOE_TILT).orthonormalized()
	sk.set_bone_global_pose(fbr, Transform3D(tip * feet["R"].basis, inv * foot_r))

	# 2b. left foot planted forward, knee up
	var ull := _bone(sk, "UpperLeg.L")
	var lll := _bone(sk, "LowerLeg.L")
	var fbl := _bone(sk, "Foot.L")
	var hip_l := _wpos(sk, X, ull)
	var foot_l := Vector3(hip_l.x, feet["L"].pos.y, hip_l.z) + fwd * (thigh * 0.95) - right * rs * 0.06
	var knee_l := _ik(hip_l, foot_l, thigh, shin, fwd + up * 0.5 - right * rs * 0.2)
	_aim(sk, X, ull, lll, knee_l - hip_l)
	_aim(sk, X, lll, -1, foot_l - _wpos(sk, X, lll))
	sk.set_bone_global_pose(fbl, Transform3D(feet["L"].basis, inv * foot_l))

	# 3. lean forward
	var l0: float = LEAN[0] + LOW_LEAN * low
	var l1: float = l0 + LEAN[1] + LOW_LEAN * 0.6 * low
	_aim(sk, X, _bone(sk, "Abdomen"), _bone(sk, "Torso"), up.rotated(right, -l0))
	_aim(sk, X, _bone(sk, "Chest"), _bone(sk, "Neck"), up.rotated(right, -l1))
	_aim(sk, X, _bone(sk, "Neck"), _bone(sk, "Head"), up.rotated(right, -(l1 + 0.2 * (1.0 - low))))

	# 4. left hand rests on the left knee
	var ual := _bone(sk, "UpperArm.L")
	var lal := _bone(sk, "LowerArm.L")
	var rest := _wpos(sk, X, lll) + up * 0.08 + fwd * 0.03
	var shl := _wpos(sk, X, ual)
	var el := _ik(shl, rest, _len(sk, X, ual, lal), _len(sk, X, lal, _bone(sk, "Wrist.L")), -right * rs * 0.8 - fwd * 0.3 - up * 0.3)
	_aim(sk, X, ual, lal, el - shl)
	_aim(sk, X, lal, _bone(sk, "Wrist.L"), rest - _wpos(sk, X, lal))

	# 5. right hand strokes along the cat's back
	var ua := _bone(sk, "UpperArm.R")
	var la := _bone(sk, "LowerArm.R")
	var wr := _bone(sk, "Wrist.R")
	var axis := stroke_axis
	axis.y = 0
	axis = axis.normalized() if axis.length() > 0.01 else fwd
	var ph := sin(_t * STROKE_SPEED)
	var hand := target + axis * ph * STROKE_LEN + up * (0.02 + 0.03 * (1.0 - absf(ph)))
	var sh := _wpos(sk, X, ua)
	var ea := _len(sk, X, ua, la)
	var eb := _len(sk, X, la, wr)
	var elbow := _ik(sh, hand, ea, eb, -up * 0.6 + right * rs * 0.8 - fwd * 0.2)
	_aim(sk, X, ua, la, elbow - sh)
	_aim(sk, X, la, wr, hand - _wpos(sk, X, la))
	# flat hand, fingers pointing along the forearm but bent down onto the fur
	var fdir := (hand - _wpos(sk, X, la)).normalized()
	_aim(sk, X, wr, _bone(sk, "Middle1.R"), (fdir - up * 0.6).normalized())


func _wpos(sk: Skeleton3D, X: Transform3D, b: int) -> Vector3:
	return X * sk.get_bone_global_pose(b).origin


func _len(sk: Skeleton3D, X: Transform3D, a: int, b: int) -> float:
	return _wpos(sk, X, a).distance_to(_wpos(sk, X, b))


## Two-bone IK: joint position for a chain root -> target with lengths a, b.
func _ik(root: Vector3, tgt: Vector3, a: float, b: float, pole: Vector3) -> Vector3:
	var to := tgt - root
	var d := clampf(to.length(), 0.01, a + b - 0.001)
	var dir := to.normalized()
	var ca := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var p := (pole - dir * pole.dot(dir))
	p = p.normalized() if p.length() > 0.001 else Vector3.UP
	return root + dir * ca * a + p * sqrt(1.0 - ca * ca) * a


## Rotates bone b (in place) so that the direction to its child c (or, with
## c = -1, the bone's own Y axis) points along world direction `want`.
func _aim(sk: Skeleton3D, X: Transform3D, b: int, c: int, want: Vector3) -> void:
	if want.length() < 0.0001:
		return
	var inv := X.basis.inverse()
	var g := sk.get_bone_global_pose(b)
	var cur := g.basis.y.normalized() if c < 0 else (sk.get_bone_global_pose(c).origin - g.origin).normalized()
	var tgt := (inv * want).normalized()
	if cur.dot(tgt) > 0.9999:
		return
	var q := Quaternion(cur, tgt)
	sk.set_bone_global_pose(b, Transform3D(Basis(q) * g.basis, g.origin))
