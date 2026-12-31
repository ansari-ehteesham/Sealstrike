class_name FighterPalette
extends Resource
## A colour variant of a fighter made without new art: the fighter's shader turns the hue of
## two colour ranges of the painting and can colour dark grey cloth.
## Example: Seiran's second copy turns the green sash crimson and the black robe wine red.

## Hue range (0..1 round the colour wheel) of the first recoloured part, and how far to turn it.
@export var cloth_hues: Vector2 = Vector2(0.58, 0.86)
@export_range(0.0, 1.0) var cloth_hue_shift: float = 0.0
@export_range(0.0, 3.0) var cloth_saturation: float = 1.0
## The same for the second part.
@export var scarf_hues: Vector2 = Vector2(0.08, 0.18)
@export_range(0.0, 1.0) var scarf_hue_shift: float = 0.0
@export_range(0.0, 3.0) var scarf_saturation: float = 1.0
## Colour for dark, colourless cloth; alpha = strength (0 = leave it as painted).
@export var shade_tint: Color = Color(1.0, 1.0, 1.0, 0.0)


func apply_to(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"cloth_hues", cloth_hues)
	material.set_shader_parameter(&"cloth_hue_shift", cloth_hue_shift)
	material.set_shader_parameter(&"cloth_saturation", cloth_saturation)
	material.set_shader_parameter(&"scarf_hues", scarf_hues)
	material.set_shader_parameter(&"scarf_hue_shift", scarf_hue_shift)
	material.set_shader_parameter(&"scarf_saturation", scarf_saturation)
	material.set_shader_parameter(&"shade_tint", shade_tint)
