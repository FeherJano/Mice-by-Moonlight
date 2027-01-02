class_name BotTuning
extends RefCounted
## Numbers of the bots that nobody can know beforehand, found by letting them play against each
## other: `python tools/tune_bots.py` tries other values, keeps what wins and writes them here.
## For a run with others: `-- --tune=lunge_margin:0.5,sneak_after:1`.

static var _numbers := {
	# Cat.
	"lunge_margin": 0.4, # cells it stays below the farthest lunge that could hit
	"cut_late": 0.5, # seconds a mouse may be ahead at the place where it tries to meet it
	"blind_time": 1.2, # seconds it runs looking away at most
	"cat_turn_back": 0.1, # what a trick is worth before it knows better (TrickBook), in seconds
	"cat_cut_back": 0.2,
	"cat_hide_stain": 0.1,
	"cat_false_stain": 0.1,
	"cat_wait": 0.2,
	"cat_fake_pallet": 0.3,
	"cat_round_pallet": 0.15,
	# Mouse.
	"sneak_after": 0.8, # seconds out of the cat's sight until it may walk
	"dodge_range": 4.5, # cells from a lunging cat within which it steps aside
	"weak_loop": 2.0, # seconds farther it runs at most for a good place to run round
	"vault_detour": 2.0, # cells it goes out of its way for a fast vault
	"lead_away": 0.8, # seconds of lead it gives up not to lead the cat to the others
	"mouse_run": 0.0, # what a way to shake the cat off is worth beforehand
	"mouse_walk": 0.25,
	"mouse_locker": 0.1,
	"mouse_fake_drop": 0.15, # what it is worth to only pretend to drop a pallet
	"help": 1.0, # times how much it wants to help a teammate in trouble
}
static var _read := false


static func number(name: String) -> float:
	if not _read:
		_read = true
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--tune="):
				for pair in arg.trim_prefix("--tune=").split(",", false):
					_numbers[pair.get_slice(":", 0)] = pair.get_slice(":", 1).to_float()
	return _numbers[name]
