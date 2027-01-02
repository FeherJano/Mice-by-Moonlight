class_name RuleBook
extends BookWindow
## Everything that matters about the game, to read. Opened from the Tutorial page of the main
## menu. The keys in it are the player's own, the numbers those of Rules.


func _title() -> String:
	return "How to play"


func _pages() -> Dictionary:
	return chapters()


## title -> text, with every key and number in its place.
static func chapters() -> Dictionary:
	var numbers := {
		"vault_slow": _s(Rules.VAULT_TIME_SLOW), "vault_medium": _s(Rules.VAULT_TIME_MEDIUM), "vault_fast": _s(Rules.VAULT_TIME_FAST), "vault_cat": _s(Rules.VAULT_TIME_CAT),
		"run_up": ceili(Rules.VAULT_RUN_UP), "blocked": Rules.WINDOW_BLOCK_VAULTS, "block_time": _s(Rules.WINDOW_BLOCK_TIME),
		"faster": roundi((Rules.CAT_SPEED / Rules.MOUSE_RUN_SPEED - 1.0) * 100.0), "tracks": _s(Rules.SCRATCH_TIME), "crows": _s(Rules.CROW_IDLE_TIME),
		"mouse_sight": roundi(Rules.MOUSE_VIEW_RADIUS), "cat_sight": roundi(Rules.CAT_VIEW_DISTANCE), "cat_angle": roundi(Rules.CAT_VIEW_ANGLE),
		"stun": _s(Rules.PALLET_STUN_TIME), "break": _s(Rules.PALLET_BREAK_TIME), "locker": _s(Rules.LOCKER_ENTER_TIME),
		"repair": _s(Rules.GENERATOR_TIME), "generators": Rules.GENERATOR_COUNT, "two": String.num(Rules.REPAIR_TOGETHER[1] * 2.0), "needed": Rules.required_generators(4), "fail": roundi(Rules.SKILL_CHECK_FAIL_PENALTY * 100.0),
		"kick_loss": roundi(Rules.GENERATOR_KICK_LOSS * 100.0), "gate": _s(Rules.GATE_OPEN_TIME), "collapse": _s(Rules.COLLAPSE_TIME),
		"heal": _s(Rules.HEAL_TIME), "bleed": _s(Rules.DYING_TIME), "wiggle": _s(Rules.WIGGLE_TIME), "stage": _s(Rules.HOOK_STAGE_TIME),
		"tries": Rules.SELF_UNHOOK_TRIES, "chance": Rules.percent(Rules.SELF_UNHOOK_CHANCE), "cost": _s(Rules.SELF_UNHOOK_COST),
		"hit": _s(Rules.ATTACK_HIT_COOLDOWN), "miss": _s(Rules.ATTACK_MISS_COOLDOWN), "boost": _s(Rules.MOUSE_BOOST_TIME),
		"lust1": _s(Rules.BLOODLUST_TIMES[0]), "lust2": _s(Rules.BLOODLUST_TIMES[1]), "lust3": _s(Rules.BLOODLUST_TIMES[2]),
		"chest": _s(Rules.CHEST_TIME), "blind": _s(Rules.BLIND_TIME), "cap": roundi(Rules.SCORE_CAP),
		"time": MatchHUD.clock(Rules.INFECTION_TIME), "bonus1": roundi(Rules.infection_bonus(1)), "bonus2": roundi(Rules.infection_bonus(2)),
		"bonus3": roundi(Rules.infection_bonus(3)), "bonus6": roundi(Rules.infection_bonus(6)), "head_start": _s(Rules.INFECTION_HEAD_START),
		"squeak": _s(Rules.SQUEAK_EVERY), "turn": _s(Rules.TRANSFORM_TIME),
	}
	var pages := {}
	for title: String in TEXTS:
		pages[title] = TutorialPanel.with_keys((TEXTS[title] as String).format(numbers))
	for role: Rules.Role in Perks.LISTS:
		pages["Perks"] += "\n\n[b]Perks of the %s:[/b]" % ("mice" if role == Rules.Role.MOUSE else "cat")
		for perk: Perks.Perk in Perks.LISTS[role]:
			pages["Perks"] += "\n  - [b]%s[/b], %s: %s" % [Perks.title(perk), Perks.ABOUT[perk][1], Perks.text(perk)]
	return pages


## "1.4 seconds"
static func _s(seconds: float) -> String:
	return "%s seconds" % String.num(seconds, 2 if seconds < 1.0 else 1).trim_suffix(".0")


const TEXTS := {
	"The game": """One cat hunts, the others are mice.

[b]The mice[/b] want to get away: they repair generators until the exit gates have power, open a gate and run out.

[b]The cat[/b] wants to stop them: it hits a mouse twice, picks it up and hangs it on a hook. A mouse that is hooked for the third time is dead.

The cat is {faster}% faster than a running mouse. A mouse can't simply run away from it: it needs windows, pallets, corners and hiding places.

You need not learn the keys by heart. Next to everything you can use right now the game shows the key, and all of them can be looked up and changed under Settings, Controls.""",

	"Moving and hiding": """Mice walk with {move_up} {move_left} {move_down} {move_right}.

[b]Running[/b] (hold {run}) is fast, but leaves tracks that the cat sees for {tracks}.
[b]Walking[/b] leaves no tracks.
[b]Crouching[/b] (hold {crouch}) is slow, but you are hidden behind low things: rocks, hedges, low walls. The closer you press to them, the better.

You see everything around you up to {mouse_sight} cells away, but not through walls. High walls hide you standing, too, and a bush or a cloth hides whoever stands behind it. In a bush you are hard to see, but you see out only in scraps yourself. Thorny grey thickets let nobody in.

The [b]heartbeat[/b] and the red edges of the screen tell that the cat is near: the faster, the closer. The [b]red light[/b] on the ground shows where it looks.

Do not stand still too long: after {crows} without doing anything crows fly up over you, and everyone sees them.""",

	"Windows": """Press {vault} at a window or a low gap to climb through. How you come decides how fast it is. There are [b]three speeds[/b]:

[b]Slow[/b], {vault_slow}: you are not running. It makes no noise at all.

[b]Medium[/b], {vault_medium}: you are holding {run}, from any side and any distance. The cat hears it.

[b]Fast[/b], {vault_fast}: the one you want in a chase. All of these must be true:
  - you are running at full speed;
  - you have been running in a straight line for at least {run_up} steps;
  - you run straight at the window, not askew.
Press {vault} just before you reach it, or right as you run into it.
The cat hears this one, too, but you keep your speed afterwards.

If you climb through the same window {blocked} times in one chase, it is blocked for you for {block_time}.

The cat can climb through windows as well. It always takes {vault_cat}.""",

	"Pallets": """Press {vault} beside a standing pallet to pull it down behind you.

If the cat is in the gap at that moment, it is [b]stunned[/b] for {stun} and sees almost nothing for a while.

Mice climb over a fallen pallet the way they climb through a window, with the same three speeds. The cat can't: it has to go round, or break the pallet, which takes {break}. A broken pallet is gone for good.""",

	"Lockers": """Press {vault} at the doors of a locker to hide in it, and again to come out.

Slowly it takes {locker} and nobody hears it. Holding {run} you are in or out in a blink, but it is loud.

The cat can open lockers. If it finds you inside, it takes you straight onto its shoulder, without a hit. So do not hide in one that the cat saw you run to.""",

	"Generators and gates": """There are {generators} generators on the map. With four mice, {needed} of them have to run before the exit gates get power; with fewer mice, fewer.

Hold {interact} beside one to repair it. Alone it takes {repair}; two at one are {two} times as fast, not twice, because they get in each other's way.

Now and then a [b]skill check[/b] comes. If you fail, you lose {fail}% of the work and the noise shows the cat where you are. Which kind of skill check you get can be chosen in the settings.

A generator also feeds what hangs on it: lamps around it stop flickering, and in a warehouse the shut roller doors of its block roll up and stay open.
When enough generators run, hold {interact} at the switch beside a gate for {gate} until it opens, then run out.

From the first open gate on the [b]collapse[/b] begins: whoever is still on the map after {collapse} dies. Everyone hears the bell that begins it, and then a clock that ticks faster and faster.

[b]The hatch:[/b] if only one mouse is left, a hatch opens somewhere. {vault} beside it, and you are out. If the cat closes it, the gates get power and the collapse begins.""",

	"Injured, down, hooked": """A mouse can take one hit: it is [b]injured[/b], moans and leaves blood that everyone sees, but gets a burst of speed for {boost}. The second hit brings it [b]down[/b].

[b]Healing:[/b] hold {interact} beside an injured mouse or one on the ground. It takes {heal}. Whoever is healed is held still, but can break away at any time with {run}. What is healed already stays.

[b]On the ground[/b] you can only crawl, and after {bleed} in all you bleed out. Hold {interact} to [b]recover[/b]: it gets you nearly there, and a friend then needs only a moment. You can never get up by yourself.

[b]On the cat's shoulder[/b] press {move_left} and {move_right} by turns: you pull the cat off its way, and after {wiggle} you are free, and the cat is stunned as by a pallet.
A cat that is [b]stunned or blinded[/b] drops the mouse it carries, and one it is just picking up gets away as well: friends with a flashlight or at a pallet can save you.

[b]On the hook:[/b]
  - First hook: wait for your friends. You may try to get off by yourself (hold {interact}), {tries} times, but it works only {chance} times in a hundred, and every try costs {cost}.
  - Second hook, or after {stage} on the first: you have to hold on. Skill checks come at once, more and more often, and there is less and less to hit. A great one stops the clock for a moment and puts the next one off. Two failed ones in a row, or three in all, and you are dead. When the time runs out overtime begins: you live for as long as you hit them.
  - Third hook: you are dead. A mouse [b]screams[/b] when its second stage begins. The bars below the hook and on the mouse's card show how long the stage lasts, the red squares on the card how many hooks a mouse has behind it. A hook somebody died on breaks and is of no more use to the cat.

To [b]save[/b] a friend go to the hook and hold {interact}. You see the outlines of friends in trouble through walls.""",

	"Items": """There is an item in every chest. Hold {interact} for {chest} to open one. Press {interact} to take an item, {drop_item} to put it down, and hold {use_item} to use it. You can carry one at a time.

The colour tells the quality: brown, green, blue, and red, the best. The better it is, the longer it lasts or the more it does.

[b]Medkit:[/b] heal yourself, standing still.
[b]Toolbox:[/b] repair faster. Hold {use_item} while you repair.
[b]Map:[/b] shows generators, chests and exits far around, for a few seconds in all.
[b]Toy mouse:[/b] runs off the way you look and leaves tracks like yours, to lead the cat astray.
[b]Binoculars:[/b] while you hold {use_item} you see much farther, with the best ones three times as far, but only in a narrow strip toward the pointer. The farther the pointer is from you, the farther out you look; the wheel shows more of the strip at once. You can only walk meanwhile, but you can look up from a generator.
[b]Flashlight:[/b] keep the light on the bright spot on the cat's face, and it is blind for {blind}.

What is left in it stays: half a medkit that you put down is half a medkit for whoever takes it.""",

	"Perks": """In a [b]Match[/b] everyone brings along one ability, a [b]perk[/b]. You choose it in the lobby, under your look; you see those of the side you are on. There is one for every way to play. The others of your side see which one you have, the other side does not.

As a mouse you can also bring a common [b]item[/b]. Better ones are only found in the chests.

In the match the picture of your perk is at the bottom right. If it has to rest, the seconds are on it. The other modes have no perks.""",

	"Playing the cat": """You look with the mouse pointer, and see only what is in front of you: {cat_sight} cells far, {cat_angle} degrees wide.

[b]Swipe:[/b] click {attack}. [b]Lunge:[/b] hold it, for a leap that reaches farther. After a hit you are slow for {hit}, after a miss for {miss}.

[b]{vault}[/b] does everything else, with what you look at: pick up a mouse on the ground, hang it on a hook, break a pallet, kick a generator, search a locker, climb through a window, close the hatch.

[b]Finding them:[/b] tracks of running mice, blood of injured ones (they leave it walking and creeping, too, and far more when they are down), crows, and loud noises, which show you where they came from: medium and fast vaults, falling pallets, failed skill checks, rushing in or out of a locker. You also hear generators that are being repaired.

[b]Kicking a generator[/b] takes {kick_loss}% off at once, and it goes on losing until a mouse takes hold of it again.

[b]Bloodlust:[/b] if a chase lasts long, you get faster after {lust1}, {lust2} and {lust3}. A hit, a stun, a broken pallet or losing the mouse ends it.

A flashlight blinds you only if you look at it. Turn away.""",

	"The modes": """[b]Match:[/b] one cat against up to four mice, with everything that is written here.

[b]Chase:[/b] one cat, one mouse, a small map with nothing but walls, windows and pallets. It ends when the mouse goes down. The times are kept for as long as you play together.

[b]Infection Tag:[/b] one cat begins, and whoever it catches becomes a cat. It has a chapter of its own.

[b]Training[/b] is any of these against bots. How good they are and how they play can be set for each one.

[b]Sandbox[/b] in the lobby lifts the limits on how many cats and mice there may be, and with [b]Cheats[/b] you can see the whole map, fly through walls and more.""",

	"Infection Tag": """One cat begins, all others are mice. In the lobby the host can choose who it is, and anyone can ask for it; otherwise it is random. The mice have a head start of {head_start}.

There is nothing to repair and no way out. The cat hits, picks up and hooks as always, but [b]a mouse that is hooked turns into a cat[/b]. That takes {turn}, then it hunts the others, too. A mouse that bleeds out turns as well. Until it is on the hook, it can still be healed or wiggle free.

[b]The time[/b] starts at {time}. Every catch adds some, each less than the one before: {bonus1} seconds for the first, {bonus2} for the second, {bonus3} for the third, only {bonus6} for the sixth.

[b]The squeak:[/b] every {squeak} all mice give themselves away. The cats hear them and see the place where they were [b]at that moment[/b]. It does not follow them, so move on at once.

[b]Who wins:[/b] everyone who is still a mouse when the time is up. If all are caught, the last one caught wins.

[b]Points[/b] count for both sides: what you got as a mouse stays yours when you go on as a cat.""",

	"Points": """At the end of a match everyone gets points, up to {cap} in each of four fields.

[b]Mice:[/b]
  - Objectives: repairing, opening gates and chests.
  - Altruism: healing and saving others.
  - Boldness: being chased without being caught, stunning and blinding the cat.
  - Survival: getting out alive, wiggling free, getting off a hook alone.

[b]The cat:[/b]
  - Brutality: hits, broken pallets, kicked generators.
  - Hunter: chasing, and finding mice in lockers.
  - Sacrifice: hooks and kills.
  - Gatekeeper: generators that never got done.

In Infection Tag you also get points for every second you hold out, for every mouse you turn, and a large bonus if you are never caught.""",
}
