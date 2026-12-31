class_name FighterEntry
extends Resource
## One fighter on the select screen. Adding a fighter means adding one of these files and
## listing it in the fight screen's roster, not changing scripts.

@export var display_name: String = ""
## One short line under the name on the select screen.
@export_multiline var tagline: String = ""
## The fighter itself (it also brings its own moves, stats and pictures).
@export var scene: PackedScene
## The pictures shown on the select card (its idle animation plays there).
@export var card_frames: SpriteFrames
## The big painted figure for the title, select, VS and result screens, facing right.
@export var portrait: Texture2D
## The same figure in its winning pose, for the results screen. Empty = the portrait.
@export var victory: Texture2D
## A dramatic close-up of the face, looking right, for the ultimate's cut-in. Empty = the portrait.
@export var closeup: Texture2D
## The part of the portrait that shows the face (for the small picture by the health bar).
@export var face: Rect2 = Rect2(0, 0, 270, 270)
## This fighter's own colour in the menus.
@export var accent: Color = Color(1.0, 0.8, 0.25)
## Said on the results screen after a win.
@export var win_line: String = ""
## Colours for the second copy when both sides pick this fighter.
@export var alt_palette: FighterPalette
@export_group("Voice")
## The name of the ultimate, spoken, and how long the words last without the echo.
@export var voice_name: AudioStream
@export var voice_name_seconds: float = 1.0
## Spoken after the name; one per use, taking turns. The texts are the subtitles.
@export var voice_lines: Array[AudioStream] = []
@export var voice_texts: Array[String] = []
@export_group("")
## Names of the three seal arts and the ultimate, in slot order (shown in the menus; the moves
## themselves live in the fighter's scene).
@export var move_names: Array[String] = []


func move_name(slot: int) -> String:
	return move_names[slot] if slot < move_names.size() else ""


func move_summary() -> String:
	return "%s\n%s\nUltimate: %s" % [tagline, "  ·  ".join(move_names.slice(0, 3)), move_name(3)]
