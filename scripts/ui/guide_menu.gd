class_name GuideMenu
extends Control
## How to play: the keys, the hand seals and what each fighter does with them.

signal back_pressed

const MOVES := [["Move", "A  D", "← →", "Stick"], ["Dash", "A A / D D", "tap twice", "tap twice"], ["Jump", "W or Space", "↑", "A"],
	["Crouch", "S", "↓", "Stick down"], ["Punch, again to follow up", "J", "Num 1  or  ,", "X"], ["Kick", "K", "Num 2  or  .", "B"],
	["Block", "hold back", "hold back", "hold back"], ["Seal art 1", "U", "Num 4  or  [", "RB"], ["Seal art 2", "I", "Num 5  or  ]", "LB"],
	["Seal art 3", "O", "Num 6  or  '", "RT"], ["Ultimate", "L", "Num 3  or  /", "Y"]]
const HEADS := ["", "Player one", "Player two", "Gamepad"]
const SEAL_KEYS := ["U", "I", "O", "L"]
const TIP := "Fill the Spirit bar by hitting, blocking and staying in the fight. Seal arts spend part of it; the ultimate spends all of it.\n" \
		+ "A bolt can be blocked or jumped. Step off the glowing mark on the floor. A gust blows bolts away."

var _back: Button


func setup(roster: Array[FighterEntry], seals: Array[String]) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := MenuBackdrop.new()
	add_child(backdrop)
	var page := MenuKit.page("Page")
	add_child(page)
	var column := MenuKit.column(page)
	column.add_child(MenuKit.label("HOW TO PLAY", &"HeadingLabel"))
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 70)
	column.add_child(halves)
	var keys := GridContainer.new()
	keys.columns = 4
	keys.add_theme_constant_override(&"h_separation", 26)
	keys.add_theme_constant_override(&"v_separation", 8)
	halves.add_child(keys)
	for head: String in HEADS:
		keys.add_child(MenuKit.label(head, &"SelectedRowLabel"))
	for row: Array in MOVES:
		for i in 4:
			var cell := MenuKit.label(row[i], &"" if i == 0 else &"HintLabel")
			cell.add_theme_font_size_override(&"font_size", 23)
			keys.add_child(cell)
	var arts := GridContainer.new()
	arts.columns = 2 + roster.size()
	arts.add_theme_constant_override(&"h_separation", 30)
	arts.add_theme_constant_override(&"v_separation", 14)
	halves.add_child(arts)
	arts.add_child(MenuKit.label("Seal", &"SelectedRowLabel"))
	arts.add_child(MenuKit.label("Key", &"SelectedRowLabel"))
	for entry in roster:
		var who := MenuKit.label(entry.display_name)
		who.add_theme_color_override(&"font_color", entry.accent)
		arts.add_child(who)
	for slot in 4:
		arts.add_child(SealGlyph.make(seals[slot], Vector2(84, 98)))
		arts.add_child(MenuKit.label(SEAL_KEYS[slot]))
		for entry in roster:
			var move := MenuKit.label(entry.move_name(slot))
			move.add_theme_font_size_override(&"font_size", 24)
			arts.add_child(move)
	column.add_child(MenuKit.spacer(8.0))
	column.add_child(MenuKit.label(TIP, &"HintLabel"))
	column.add_child(MenuKit.filler())
	_back = MenuKit.button("Back", 300.0)
	_back.pressed.connect(back_pressed.emit)
	column.add_child(_back)


func focus_first() -> void:
	_back.grab_focus()
