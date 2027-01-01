extends Node
## Access to the generated sprites (assets/sprites) and their anchor points.

const ArtMeta := preload("res://scripts/generated/art_meta.gd")

var _tex := {}


func meta(sprite_name: String) -> Dictionary:
	return ArtMeta.META[sprite_name]


func tex(sprite_name: String) -> Texture2D:
	if not _tex.has(sprite_name):
		_tex[sprite_name] = load("res://assets/sprites/%s.png" % sprite_name)
	return _tex[sprite_name]


func anchor(sprite_name: String) -> Vector2:
	var m := meta(sprite_name)
	return Vector2(m.get("ax", m.w / 2), m.get("ay", m.h / 2))


## Sprite whose anchor (feet / footprint centre) sits at the node origin.
func sprite(sprite_name: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex(sprite_name)
	s.centered = false
	s.offset = -anchor(sprite_name)
	return s


## Builds SpriteFrames from a sprite sheet.
## anims: {"walk_front": {"row": 0, "cols": [2, 3, 4, 5], "fps": 10, "loop": true}, ...}
func frames(sheet_name: String, anims: Dictionary) -> SpriteFrames:
	var m := meta(sheet_name)
	var fw: int = m.fw
	var fh: int = m.fh
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim_name in anims:
		var a: Dictionary = anims[anim_name]
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, a.get("fps", 8))
		sf.set_animation_loop(anim_name, a.get("loop", true))
		for c in a.cols:
			var at := AtlasTexture.new()
			at.atlas = tex(sheet_name)
			at.region = Rect2(c * fw, a.get("row", 0) * fh, fw, fh)
			sf.add_frame(anim_name, at)
	return sf


func animated(sheet_name: String, anims: Dictionary) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames(sheet_name, anims)
	s.centered = false
	s.offset = -anchor(sheet_name)
	return s


## Standard animation set of the cat/dog sheets (row 0 = front, row 1 = back).
func quadruped_anims() -> Dictionary:
	var d := {}
	for view in ["front", "back"]:
		var row := 0 if view == "front" else 1
		d["idle_" + view] = {"row": row, "cols": [0, 0, 0, 1], "fps": 2}
		d["walk_" + view] = {"row": row, "cols": [2, 3, 4, 5], "fps": 10}
		d["pounce_" + view] = {"row": row, "cols": [6], "fps": 1, "loop": false}
	return d
