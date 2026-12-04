class_name GameInput
## One place the player reads input from. Keyboard/mouse and the touch HUD
## both write into these values.

static var move := Vector2.ZERO          # x right, y forward, length 0..1
static var look := Vector2.ZERO          # accumulated pixels this frame
static var fire := false
static var aim := false                  # held (mouse) or toggled (touch)
static var sprint := false
static var crouch := false
static var jump_pressed := false
static var reload_pressed := false
static var heavy_pressed := false
static var weapon_step := 0              # +1 / -1 to cycle weapons
static var weapon_select := ""           # direct select by id
static var touch_active := false

static var look_sensitivity := 1.0

## Called once per physics tick after the player and weapons have read input.
## (look is consumed by the camera every rendered frame instead.)
static func consume_frame() -> void:
	jump_pressed = false
	reload_pressed = false
	heavy_pressed = false
	weapon_step = 0
	weapon_select = ""
