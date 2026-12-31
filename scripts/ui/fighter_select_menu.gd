class_name FighterSelectMenu
extends Control
## Choosing a fight, one step at a time. The big figures left and right show the picks.
##
##   your fighter -> the opponent -> stage (and computer level) -> fight
##   arcade: only your fighter, the ladder decides the rest
##   Esc goes one step back

signal chosen(plan: FightPlan)
signal closed

const CARD := Vector2(236.0, 262.0)
const THUMB := Vector2(304.0, 172.0)
const STAGE_COLUMNS := 2
const DUMMY_GREY := 0.85
const HINT := "Left / Right: choose     Enter: select     Esc: back"

enum Step { YOURS, THEIRS, STAGE }

var backdrop: MenuBackdrop
var _roster: Array[FighterEntry] = []
var _stages: Array[StageData] = []
var _levels: Array[CpuDifficulty] = []
var _plan: FightPlan
var _step: Step = Step.YOURS
var _heading: Label
var _names: Array[Label] = []
var _moves: Array[Label] = []
var _cards: Array[Button] = []
var _thumbs: Array[Button] = []
var _card_row: HBoxContainer
var _stage_box: VBoxContainer
var _stage_grid: GridContainer
var _level: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = MenuBackdrop.new()
	backdrop.inset = 0.0
	add_child(backdrop)
	_heading = MenuKit.centred("", &"HeadingLabel")
	add_child(_heading)
	_heading.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_heading.offset_top = 34.0
	for side in 2:
		_add_side_text(side)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 150.0
	center.offset_bottom = -90.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	_card_row = HBoxContainer.new()
	_card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_row.add_theme_constant_override(&"separation", 30)
	column.add_child(_card_row)
	_stage_box = VBoxContainer.new()
	_stage_box.add_theme_constant_override(&"separation", 16)
	column.add_child(_stage_box)
	var hint := MenuKit.centred(HINT, &"HintLabel")
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -52.0
	hint.offset_bottom = -20.0


func setup(roster: Array[FighterEntry], stages: Array[StageData], levels: Array[CpuDifficulty]) -> void:
	_roster = roster
	_stages = stages
	_levels = levels
	for i in roster.size():
		_add_card(roster[i], i)
	_level = MenuKit.choice(_step_level, 520.0)
	_level.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stage_box.add_child(_level)
	_stage_grid = GridContainer.new()
	_stage_grid.columns = STAGE_COLUMNS
	_stage_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stage_grid.add_theme_constant_override(&"h_separation", 20)
	_stage_grid.add_theme_constant_override(&"v_separation", 20)
	_stage_box.add_child(_stage_grid)
	for i in stages.size():
		_add_thumb(stages[i], i)


func begin(plan: FightPlan) -> void:
	_plan = plan
	backdrop.show_figure(1, null)
	_go(Step.YOURS)


## One step back; past the first step the screen closes.
func go_back() -> void:
	if _step == Step.YOURS:
		closed.emit()
	else:
		_go((_step - 1) as Step)


func _go(step: Step) -> void:
	_step = step
	_card_row.visible = step != Step.STAGE
	_stage_box.visible = step == Step.STAGE
	var two := _plan.kind == FightPlan.Kind.TWO_PLAYERS
	match step:
		Step.YOURS:
			_heading.text = "PLAYER ONE" if two else "CHOOSE YOUR FIGHTER"
			_set_side(1, -1)
			_cards[_plan.player].grab_focus()
			_hover(_plan.player)
		Step.THEIRS:
			_heading.text = "PLAYER TWO" if two else ("CHOOSE THE DUMMY" if _plan.kind == FightPlan.Kind.PRACTICE else "CHOOSE YOUR OPPONENT")
			_set_side(0, _plan.player)
			_cards[_plan.opponent].grab_focus()
			_hover(_plan.opponent)
		Step.STAGE:
			_heading.text = "CHOOSE THE STAGE"
			_level.visible = _plan.has_computer()
			_show_level()
			_thumbs[_plan.stage].grab_focus()


func _pick(index: int) -> void:
	if _step == Step.YOURS:
		_plan.player = index
		if _plan.kind == FightPlan.Kind.ARCADE:
			chosen.emit(_plan)
		else:
			_go(Step.THEIRS)
	elif _step == Step.THEIRS:
		_plan.opponent = index
		_go(Step.STAGE)


func _pick_stage(index: int) -> void:
	_plan.stage = index
	chosen.emit(_plan)


func _hover(index: int) -> void:
	if _plan != null and _step != Step.STAGE:
		_set_side(0 if _step == Step.YOURS else 1, index)


## Shows this fighter on that side; -1 = nobody yet.
func _set_side(side: int, index: int) -> void:
	_names[side].visible = index >= 0
	_moves[side].visible = index >= 0
	if index < 0:
		backdrop.show_figure(side, null)
		return
	var entry := _roster[index]
	var second := side == 1 and index == _plan.player and _plan.kind != FightPlan.Kind.PRACTICE
	backdrop.show_figure(side, entry, entry.alt_palette if second else null,
			DUMMY_GREY if side == 1 and _plan.kind == FightPlan.Kind.PRACTICE else 0.0)
	_names[side].text = entry.display_name.to_upper()
	_names[side].add_theme_color_override(&"font_color", entry.accent)
	_moves[side].text = entry.move_summary()


func _step_level(step: int) -> void:
	_plan.level = posmod(_plan.level + step, _levels.size())
	_show_level()


func _show_level() -> void:
	_level.text = "Computer   <  %s  >" % _levels[_plan.level].display_name


func _add_side_text(side: int) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if side == 0 else Control.PRESET_BOTTOM_RIGHT)
	box.offset_left = 60.0 if side == 0 else -620.0
	box.offset_right = 620.0 if side == 0 else -60.0
	box.offset_top = -330.0
	box.offset_bottom = -70.0
	box.alignment = BoxContainer.ALIGNMENT_END
	var align := HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	var name_label := MenuKit.label("", &"HeadingLabel")
	name_label.horizontal_alignment = align
	box.add_child(name_label)
	_names.append(name_label)
	var moves := MenuKit.label("", &"HintLabel")
	moves.horizontal_alignment = align
	box.add_child(moves)
	_moves.append(moves)


func _add_card(entry: FighterEntry, index: int) -> void:
	var card := MenuKit.button("", CARD.x)
	card.custom_minimum_size = CARD
	card.theme_type_variation = &"CardButton"
	card.pressed.connect(_pick.bind(index))
	card.focus_entered.connect(_hover.bind(index))
	_card_row.add_child(card)
	var face := FaceFrame.new()
	face.position = Vector2(12, 12)
	face.size = Vector2(CARD.x - 24.0, CARD.x - 36.0)
	card.add_child(face)
	face.show_fighter(entry, null, false)
	var name_label := MenuKit.centred(entry.display_name)
	name_label.position = Vector2(0, CARD.y - 48.0)
	name_label.size = Vector2(CARD.x, 40.0)
	card.add_child(name_label)
	_cards.append(card)


func _add_thumb(data: StageData, index: int) -> void:
	var thumb := MenuKit.button("", THUMB.x)
	thumb.custom_minimum_size = THUMB
	thumb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	thumb.theme_type_variation = &"CardButton"
	thumb.pressed.connect(_pick_stage.bind(index))
	_stage_grid.add_child(thumb)
	var picture := TextureRect.new()
	picture.texture = data.background
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2(8, 8)
	picture.size = THUMB - Vector2(16, 16)
	picture.clip_contents = true
	thumb.add_child(picture)
	var name_label := MenuKit.centred(data.display_name)
	name_label.position = Vector2(0, THUMB.y - 48.0)
	name_label.size = Vector2(THUMB.x, 40.0)
	name_label.add_theme_font_size_override(&"font_size", 22)
	thumb.add_child(name_label)
	_thumbs.append(thumb)
