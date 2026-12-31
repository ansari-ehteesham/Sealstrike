class_name ArtSlots
extends Control
## The four special moves of a human player at the bottom of the screen: the hand seal, the
## key and the Spirit cost. Lit = enough Spirit for it.

const SLOT := Vector2(92.0, 92.0)
const GAP := 12.0
const COUNT := 4
const BACK := Color(0.03, 0.04, 0.08, 0.72)
const DIM := Color(0.5, 0.52, 0.6, 0.55)
const LIT := Color(1.0, 0.95, 0.85)
const READY_EDGE := Color(1.0, 0.82, 0.25)
const DIM_EDGE := Color(0.6, 0.6, 0.7, 0.35)
const REFUSED_EDGE := Color(1.0, 0.25, 0.2)
const FLASH_TIME := 0.45
const ULTIMATE := 3

var _arts: SealArts
var _fighter: Fighter
var _keys: Array[String] = []
var _glyphs: Array[SealGlyph] = []
var _flash: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _used: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _time: float = 0.0
var _lit: Array[bool] = [false, false, false, false]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(COUNT * SLOT.x + (COUNT - 1) * GAP, SLOT.y)
	size = custom_minimum_size
	for i in COUNT:
		var glyph := SealGlyph.make("", Vector2(56, 62))
		glyph.position = Vector2(i * (SLOT.x + GAP) + 18.0, 4.0)
		glyph.size = glyph.custom_minimum_size
		add_child(glyph)
		_glyphs.append(glyph)


## keys: what to print per slot. seals: the hand seal per slot.
func show_for(fighter: Fighter, arts: SealArts, keys: Array[String], seals: Array[String]) -> void:
	_fighter = fighter
	_arts = arts
	_keys = keys
	for i in COUNT:
		_glyphs[i].seal = seals[i]
	queue_redraw()


func refuse(slot: int) -> void:
	_flash[slot] = FLASH_TIME


func used(slot: int) -> void:
	_used[slot] = FLASH_TIME


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_fighter) or _arts == null:
		return
	_time += delta
	var changed := false
	for i in COUNT:
		changed = changed or _flash[i] > 0.0 or _used[i] > 0.0
		_flash[i] = maxf(_flash[i] - delta, 0.0)
		_used[i] = maxf(_used[i] - delta, 0.0)
		var lit := _arts.can_afford(_fighter, i)
		changed = changed or lit != _lit[i]
		_lit[i] = lit
		_glyphs[i].color = LIT if lit else DIM
	# The ultimate's frame pulses while it is ready; otherwise nothing moves here.
	if changed or _lit[ULTIMATE]:
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_fighter) or _arts == null:
		return
	var font := get_theme_font(&"font", &"Label")
	for i in COUNT:
		var box := Rect2(Vector2(i * (SLOT.x + GAP), 0.0), SLOT)
		var lit := _lit[i]
		var color := _color(i)
		draw_rect(box, BACK)
		draw_rect(Rect2(box.position, Vector2(box.size.x, 4.0)), color if lit else DIM_EDGE)
		if lit:
			draw_rect(box, Color(color, 0.14))
		if _used[i] > 0.0:
			draw_rect(box, Color(color, 0.7 * _used[i] / FLASH_TIME))
		var edge := (READY_EDGE if lit else DIM_EDGE)
		if i == ULTIMATE and lit:
			edge = edge.lerp(Color.WHITE, 0.5 + 0.5 * sin(_time * 11.0))
		if _flash[i] > 0.0:
			edge = REFUSED_EDGE
		draw_rect(box, edge, false, 4.0 if _flash[i] > 0.0 or (i == ULTIMATE and lit) else 2.0)
		draw_string(font, box.position + Vector2(0, SLOT.y - 8.0), _keys[i], HORIZONTAL_ALIGNMENT_CENTER, SLOT.x, 20,
				LIT if lit else DIM)


func _color(slot: int) -> Color:
	return Color(0.95, 0.3, 0.2) if slot == ULTIMATE else _fighter.arts[slot].middle
