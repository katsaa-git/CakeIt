extends "res://scripts/baking/fold_act.gd"
## Blueberries: tumble them in and fold. A few folds keep them whole; whoever
## goes on folding bursts them into purple ribbons. Both are good, so the
## player says when it is enough, simply by letting go.

const FEW: int = 3
const MANY: int = 10
const REST: float = 1.3

## How far they have burst, 0 to 1.
var burst: float = 0.0

var _resting: float = 0.0
var _pops: int = 0


func hint() -> String:
	return "Hold to tumble the blueberries in"


func build() -> void:
	count = 38
	_rods = MultiMeshInstance3D.new()
	_rods.multimesh = MarketThings.berry_field(count)
	_rods.multimesh.visible_instance_count = 0
	_rods.material_override = MarketThings.berry_material()
	_rods.custom_aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, 4.0, 4.0))
	add_child(_rods)


func begin() -> void:
	super.begin()
	stage.notes["burst"] = 0.0


func _scatter(delta: float) -> void:
	super._scatter(delta)
	var inside := item.node.get_node("Berries") as MultiMeshInstance3D
	# (The last ones in the punnet's mesh lie on top.)
	inside.multimesh.visible_instance_count = 75 - int(_out * 40.0)


func _sound_of_falling() -> void:
	stage.audio.play_limited(&"pat", 0.05, -17.0, 1.7)


func _fold_hint() -> String:
	return "Hold and fold them in gently, right across the bowl"


func _mixed(folded: float) -> void:
	burst = clampf((folded - float(FEW)) / float(MANY - FEW), 0.0, 1.0)
	stage.notes["burst"] = snappedf(burst, 0.001)
	counter.bowl.show_berries(smoothstep(0.0, float(FEW), folded) * 0.8, burst)
	counter.bowl.flavour(burst)
	if int(burst * 12.0) > _pops:
		_pops = int(burst * 12.0)
		stage.play(&"plop", -15.0, 1.5)


func _on_fold() -> void:
	if folds == FEW:
		stage.hint_changed.emit("Let go to keep them whole, or fold on for purple ribbons")
	elif folds == FEW + 3:
		stage.begun()


func _is_enough(delta: float) -> bool:
	_resting = _resting + delta if folds >= FEW and not stage.pressed else 0.0
	return folds >= MANY or _resting > REST


func _settle_bits() -> void:
	counter.bowl.show_berries(1.0, burst)


## Whole ones sink in halfway and stay; burst ones melt away.
func _draw_rods(delta: float) -> void:
	var many: MultiMesh = _rods.multimesh
	many.visible_instance_count = _at.size()
	var wide: float = counter.bowl.wide()
	for i in range(_at.size()):
		_fall[i] = minf(_fall[i] + delta * 2.8, 1.0)
		var r: float = _at[i].length() / wide
		var gone: float = clampf(burst * 1.7 - fmod(float(i) * 0.618, 1.0) * 0.7, 0.0, 1.0)
		var hop: float = 0.12 * sin(clampf((_fall[i] - 0.7) / 0.3, 0.0, 1.0) * PI)
		var fallen: float = minf(_fall[i] / 0.7, 1.0)
		var under: float = (1.0 - _on_top[i]) * (0.06 + 0.07 * fmod(float(i) * 0.37, 1.0))
		var y: float = level() + 0.046 * r * r + 0.055 + 0.9 * (1.0 - fallen * fallen) + hop - under
		var lie := Basis(Vector3.UP, _turn[i]) * Basis(Vector3.RIGHT, 0.9 * sin(_turn[i] * 2.0 + float(i)))
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.0 + 0.4 * gone, maxf(1.0 - 1.1 * gone, 0.02), 1.0 + 0.4 * gone) * maxf(1.0 - gone * gone, 0.001)) * lie, Vector3(_at[i].x, y - 0.05 * gone, _at[i].y)))
