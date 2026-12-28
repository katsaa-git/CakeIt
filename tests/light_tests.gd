extends RefCounted
## The light: photo mode's first choice is the game's own light.

var runner: Object


func test_morning_is_the_usual_light() -> void:
	var usual := StudioLighting.new()
	usual._ready()
	var photo := StudioLighting.new()
	photo._ready()
	photo.set_light(PhotoMode.LIGHTS[1])
	runner.check(not photo.fill.light_color.is_equal_approx(usual.fill.light_color), "golden hour warms the front light")
	photo.set_light(PhotoMode.LIGHTS[0])
	runner.check(photo.sun.light_color.is_equal_approx(usual.sun.light_color), "same sun colour")
	runner.check(photo.fill.light_color.is_equal_approx(usual.fill.light_color), "same front light colour")
	runner.check(is_equal_approx(photo.sun.light_energy, usual.sun.light_energy), "same sun")
	runner.check(is_equal_approx(photo.fill.light_energy, usual.fill.light_energy), "same front light")
	runner.check(is_equal_approx(photo.environment.ambient_light_energy, usual.environment.ambient_light_energy), "same room light")
	runner.check(is_equal_approx(photo.probe.ambient_color_energy, usual.probe.ambient_color_energy), "same shade")
	usual.free()
	photo.free()
