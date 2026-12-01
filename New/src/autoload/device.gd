extends Node
## Screen shape in design units (640 tall, wider phones are wider): the parts hidden by notches,
## camera islands, rounded corners and the home bar (the safe area), and the room taken by the ad
## banner. In landscape the notch is on the left or the right.

signal changed

## Test override: hidden margins (left, top, right, bottom) in design units. x < 0 = use the phone.
var debug_insets := Vector4(-1, -1, -1, -1)
## Height of the ad banner at the bottom of the screen, in design units (0 when none).
var banner_height := 0.0:
	set(value):
		if not is_equal_approx(value, banner_height):
			banner_height = value
			changed.emit()


## The design: 640 tall and at least this wide. The project's "keep_height" stretch widens it on screens wider than
## 3:2 (every phone), and on narrower ones (tablets) keeps it at 960 x 640 between two black bands.
const DESIGN := Vector2i(960, 640)
## The narrowest screen the game fills (a 4:3 tablet: 853 wide); a narrower one keeps bands above and below.
const NARROWEST := 4.0 / 3.0


func _ready() -> void:
	_fit()
	get_tree().root.size_changed.connect(_fit)
	get_tree().root.size_changed.connect(changed.emit)


## What a screen of `px` pixels shows of the game, in design units: 640 tall, as wide as the screen's shape, a 4:3
## tablet's 853 at least. The rule of the real window (_fit(), with the project's stretch) and of the tests' pictures.
func design_on(px: Vector2) -> Vector2:
	return Vector2(maxf(DESIGN.y * px.x / px.y, DESIGN.y * NARROWEST), DESIGN.y)


## On a screen narrower than the design the game fills it too: the design is made as wide as the screen's shape (640
## tall still), as tests/capture.gd draws every tablet picture. Without this an iPad showed a black band above the
## game (and one below, under the banner): seen in the iPad Simulator, 2026-12-01.
func _fit() -> void:
	var root := get_tree().root
	var px := Vector2(root.size)
	if px.x <= 0 or px.y <= 0:
		return
	# (rounded down: a design a hair wider than the screen's shape would leave a band one pixel high)
	var wide := mini(floori(design_on(px).x), DESIGN.x)
	if root.content_scale_size != Vector2i(wide, DESIGN.y):
		root.content_scale_size = Vector2i(wide, DESIGN.y)


## Margins (left, top, right, bottom) that interface elements should stay inside of.
func insets() -> Vector4:
	if debug_insets.x >= 0:
		return debug_insets
	if not Config.is_mobile:
		return Vector4.ZERO
	var window := Vector2(DisplayServer.window_get_size())
	if window.x <= 0 or window.y <= 0:
		return Vector4.ZERO
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var k := get_tree().root.get_visible_rect().size / window
	return Vector4(
		maxf(safe.position.x, 0) * k.x,
		maxf(safe.position.y, 0) * k.y,
		maxf(window.x - safe.end.x, 0) * k.x,
		maxf(window.y - safe.end.y, 0) * k.y)


## Bottom margin including the ad banner (the banner is shown above the home bar).
func bottom_with_banner() -> float:
	return insets().w + banner_height


## Extra room between buttons and the ad banner when one is shown (AdMob: no button so close to an ad
## that a tap meant for it lands on the ad).
func ad_gap() -> float:
	return 40.0 if banner_height > 0.0 else 0.0
