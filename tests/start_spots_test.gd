extends SceneTree
## Where a match begins (StartSpots): no mouse in the cat's terror radius on the maps in
## play, those who begin together see each other, and four together are rare.
## Run: godot --headless --path . --script tests/start_spots_test.gd

const DRAWS := 40 ## A map.

var _failed := 0


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var sizes := {} # the largest group -> how often
	for pair: Array in [[0, 1], [1, 1], [2, 1], [3, 1], [-1, 4], [-1, 5], [-21, 1], [-25, 1], [-30, 1], [-31, 1], [-32, 1], [-33, 1], [-34, 1]]:
		var grid := MapGenerator.generate(pair[1], 0, pair[0])
		var least := INF
		var spread := 0.0
		var sound := true
		for draw in DRAWS:
			var spots := StartSpots.pick(grid, 1, 4, rng)
			var at := 0
			for group: int in spots["groups"]:
				var members: Array = spots["mice"].slice(at, at + group)
				at += group
				for a: Vector2i in members:
					sound = sound and MapGenerator._is_open_area(grid, a)
					least = minf(least, StartSpots._distance(a, spots["cats"][0]))
					for b: Vector2i in members:
						spread = maxf(spread, Vector2(a).distance_to(b))
						sound = sound and (a == b or StartSpots._in_sight(grid, a, b))
			sound = sound and at == 4 and spots["mice"].size() == 4 and spots["cats"].size() == 1
			var largest: int = spots["groups"].max()
			sizes[largest] = sizes.get(largest, 0) + 1
		var name := "%s, seed %d" % [MapGenerator.layout_name, pair[1]]
		_check("%s: the nearest mouse %.0f cells from the cat" % [name, least], least > Rules.TERROR_RADIUS)
		_check("%s: open places, groups in sight, %.1f cells wide at most" % [name, spread], sound and spread <= StartSpots.SEEN)
	var all := DRAWS * 4
	_check("the largest group: %s of %d" % [sizes, all], sizes.get(2, 0) > all / 5 and sizes.get(3, 0) > 0
		and sizes.get(1, 0) > 0 and sizes.get(4, 0) < all / 10)
	var small := MapGenerator.generate(1, 0, MapLayouts.TEST)
	var spots := StartSpots.pick(small, 1, 4, rng)
	_check("the small Test map: as far as it goes (%.0f cells)" % spots["radius"], spots["mice"].size() == 4 and spots["radius"] > 20.0)
	_check("cats only", StartSpots.pick(small, 3, 0, rng)["cats"].size() == 3)
	_check("mice only", StartSpots.pick(small, 0, 5, rng)["mice"].size() == 5)
	print("start_spots_test: %d checks failed" % _failed)
	quit(1 if _failed else 0)


func _check(what: String, ok: bool) -> void:
	_failed += 0 if ok else 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
