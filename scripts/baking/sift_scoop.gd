class_name SiftScoop
extends ScoopStation
## The copper cup again, but what it brings up goes into the sieve.

signal tipping
signal emptied


func build() -> void:
	# (The flour's cup stays where it lies; this is its smaller sister.)
	var other: Node3D = counter.cup
	super.build()
	counter.cup = other


func _come_up() -> void:
	phase = Phase.GONE
	_load = 1.0
	_kept.fill(1.0)
	_draw_heap(-1.0)
	stage.play(&"pat", -11.0, 1.2)
	tipping.emit()
	var from: Vector3 = _mouth + Vector3(0.05, 0.6, 0.2)
	var over := Vector3(-0.12, counter.bowl.level() + 2.0, -0.12)
	var tween: Tween = create_tween()
	tween.tween_property(cup, "position", from, 0.22).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(cup, "rotation", Vector3(0.0, PI, 0.0), 0.22)
	tween.tween_method(func(t: float) -> void: cup.position = from.lerp(over, t) + Vector3(0.0, sin(t * PI) * 0.3, 0.0), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE)
	tween.tween_property(cup, "rotation:x", 1.6, 0.16).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		_heap.visible = false
		_bed.visible = false
		stage.play(&"pat", -10.0, 0.85)
		stage.juice.puff(counter.top.to_global(over + Vector3(0.1, -0.55, 0.3)), item.ingredient.color, 10, 0.1))
	tween.tween_interval(0.12)
	tween.tween_callback(func() -> void:
		var lid := item.node.get_node_or_null("Stopper") as Node3D
		if lid != null:
			lid.create_tween().tween_property(lid, "position", Vector3(0.0, 0.94, 0.0), 0.3).set_trans(Tween.TRANS_SINE)
		item.taken = false
		emptied.emit())
	tween.tween_property(cup, "position", over + Vector3(-4.5, 1.2, 0.5), 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(cup.queue_free)
