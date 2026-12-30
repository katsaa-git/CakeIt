class_name SignatureAct
extends MeasureStation
## One signature step of a recipe: what is done with one special ingredient
## once the batter is mixed. A recipe names them in `signature`, in order, so
## one act can serve many cakes (sift for chocolate and red velvet). A new one
## is a subclass and a name in KINDS.

const KINDS: Dictionary = {
	&"splash": "res://scripts/baking/splash_act.gd",
	&"sift": "res://scripts/baking/sift_act.gd",
	&"fold": "res://scripts/baking/fold_act.gd",
	&"drops": "res://scripts/baking/drops_act.gd",
	&"zest": "res://scripts/baking/zest_act.gd",
	&"berries": "res://scripts/baking/berry_act.gd",
	&"grate": "res://scripts/baking/carrot_act.gd",
	&"halve": "res://scripts/baking/halve_act.gd",
}

## Nothing after this needs the same ingredient, so it is crossed off.
var last_use: bool = true
## Where something is held over the batter, from the bowl's middle.
var spot := Vector2.ZERO
var tilt: float = 0.0
## How far the thing has come from its place into the hand, 0 to 1.
var up: float = 0.0

var _lid: Node3D
var _lid_rest: Transform3D


static func of_kind(kind: StringName) -> SignatureAct:
	return (load(KINDS[kind]) as GDScript).new() as SignatureAct


func finish(care: float) -> void:
	if last_use:
		super.finish(care)
	else:
		measured.emit(care)


func look_at_bowl(close: float = 7.0) -> void:
	stage.look(Vector3(0.0, 0.85, 0.0), 0.72, close)


## The batter's level, in this act's space.
func level() -> float:
	return counter.bowl.level()


## Where the mouse is over the batter.
func hand(reach: float = 0.78) -> Vector2:
	var at: Vector3 = on_level(level())
	return Vector2(at.x, at.z).limit_length(counter.bowl.wide() * reach)


# --- A jar or bottle in the hand -----------------------------------------------------------

## Uncorks the ingredient and brings it over the bowl.
func pick_up() -> void:
	_lid = item.node.get_node_or_null("Stopper") as Node3D
	var wait: float = 0.0
	if _lid != null:
		_lid_rest = _lid.transform
		_lid.reparent(counter.top)
		wait = 0.14
		stage.play(&"tok", -8.0, 1.5)
		var off: Tween = _lid.create_tween()
		off.tween_property(_lid, "position", _lid.position + Vector3(0.05, 0.3, 0.1), 0.14).set_ease(Tween.EASE_OUT)
		off.tween_property(_lid, "position", item.place + Vector3(0.1, 0.02, 0.05), 0.28).set_ease(Tween.EASE_IN)
	var tween: Tween = create_tween()
	tween.tween_interval(wait)
	tween.tween_property(self, "up", 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Its mouth stays `high` over the batter at `spot`, however it is tipped.
func carry(delta: float, high: float, most: float = -2.0) -> void:
	spot = spot.lerp(hand(), 1.0 - exp(-12.0 * delta))
	var mouth: Vector3 = (item.node.get_node("Mouth") as Node3D).position
	var turn: float = lerpf(-0.25, most, tilt) * up
	var lip: Vector2 = Vector2(mouth.x, mouth.y).rotated(turn)
	var held := Vector3(spot.x - lip.x, level() + high - lip.y, spot.y)
	item.node.position = item.place.lerp(held, up) + Vector3(0.0, 0.55 * sin(up * PI), 0.0)
	item.node.rotation = Vector3(0.0, item.turn * (1.0 - up), turn)


func mouth_at() -> Vector3:
	return (item.node.get_node("Mouth") as Node3D).global_position


## Back to its place, its stopper on again.
func put_down() -> void:
	counter.put_back(item, 0.5)
	if _lid != null:
		var lid: Node3D = _lid
		var node: Node3D = item.node
		var rest: Transform3D = _lid_rest
		var tween: Tween = lid.create_tween()
		tween.tween_interval(0.52)
		tween.tween_callback(func() -> void: lid.reparent(node))
		tween.tween_property(lid, "position", rest.origin + Vector3(0.0, 0.25, 0.0), 0.16)
		tween.tween_property(lid, "position", rest.origin, 0.1).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void:
			lid.transform = rest
			stage.play(&"tok", -13.0, 1.2))
