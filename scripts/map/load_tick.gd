class_name LoadTick
extends RefCounted
## A sign of life from what takes long while loading. The loading screen, if it is up, draws
## itself again then (LoadingScreen); without one nothing happens. (On its own, so that the
## map can be built without the rest of the game.)

static var listener := Callable()


static func tick() -> void:
	if listener.is_valid():
		listener.call()
