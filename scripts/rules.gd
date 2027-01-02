class_name Rules
extends RefCounted
## Gameplay constants and shared enums.
## Distances and speeds are in map cells: multiply by CELL_SIZE for pixels.

enum Role { MOUSE, CAT }
enum Health { HEALTHY, INJURED, DYING, HOOKED, DEAD, ESCAPED }
## ACTION: busy with something (dropping a pallet, repairing, picking up ...);
## STUNNED: hit by a pallet or a wiggle; CARRIED: a mouse on the cat's shoulder.
enum Posture { STAND, CROUCH, VAULT, ACTION, STUNNED, CARRIED, HIDING }
enum Item { NONE, MEDKIT, TOOLBOX, MAP, TOY, BINOCULARS, FLASHLIGHT }
## How good an item is: the tables of item numbers below have an entry for each.
enum Quality { COMMON, UNCOMMON, RARE, EPIC }

# Map layout
const CELL_SIZE := 16
const MAP_WIDTH := 90
const MAP_HEIGHT := 90

# Characters
const PLAYER_RADIUS := 0.4
## Mice walk by default, run while Shift is held and crouch while Ctrl is held.
## Running is the reference speed; other speeds are ratios of it, taken from
## Dead by Daylight (survivors run 4.0 m/s, most killers 110% or 115% of that).
const MOUSE_RUN_SPEED := 10.0
const MOUSE_WALK_SPEED := 6.0
const MOUSE_CROUCH_SPEED := 3.5
## The cat always moves at the same speed: that of most of DBD's killers (4.6 m/s).
const CAT_SPEED := MOUSE_RUN_SPEED * 1.15

## How much faster the long jobs go in the tutorial (Tutorial), by what the character does.
const TUTORIAL_HURRY := {"repair": 6.0, "heal": 2.5, "open gate": 3.0, "search chest": 2.5, "wiggle": 2.5}
const GHOST_SPEED := 1.5 ## Times its speed, of a ghost (Cheats).

# Heights, in the same units as wall heights (1 low, 2 medium, 3 high).
# A character sees over walls lower than itself. A wall hides a character that is
# not taller than the wall, so a crouching mouse can hide behind a low wall.
const MOUSE_HEIGHT := 2
const MOUSE_CROUCH_HEIGHT := 1
const CAT_HEIGHT := 2
## A wall lower than the viewer still hides what is close behind it. The sight line
## over the top of the wall sinks the further it goes behind the wall; a character
## is hidden while less than HIDE_MARGIN of its height shows above that line. So a
## mouse as high as the wall (a crouching mouse at a low wall) is hidden pressed
## against it, unless the viewer also stands right at the wall. See hidden_zone().
const HIDE_MARGIN := 0.3
## Friction against walls: pushing into a wall slows the slide along it by this much
## of the push. Holding a direction parallel to the wall keeps full speed; holding a
## diagonal into it (keyboard: 45 degrees) slides at about (1 - x) * 71% of full speed.
const WALL_FRICTION := 0.3
## What sticks out this little (pixels) in a character's way - the edge of a pallet, a
## window sill, a corner - does not stop it: it goes round without slowing down.
const LEDGE := 7.0

# Combat: the cat attacks with the attack button (left mouse button or Ctrl) toward
# where it looks. A click is a quick swipe: the cat goes on as it was going. Holding the
# button for LUNGE_AFTER starts a lunge: forward, faster, until the button is let go, at
# most for LUNGE_TIME. The first mouse in front of it within reach is hit. Touching a
# mouse does nothing. After an attack the cat is nearly stopped for a while
# (Dead by Daylight: cooldowns of 2.7 s after a hit, 1.5 s after a miss or an
# obstacle; it moves at 14.4% speed after a
# hit, 28.75% after a miss). Ours: the slowdown holds for the first
# COOLDOWN_HOLD of the cooldown, then the speed climbs back to full by its end.
const ATTACK_REACH := 1.0 ## Cells between the edges of the cat and the mouse.
const ATTACK_ARC := 50.0 ## Degrees, centred on where the cat looks.
## A cat that a person plays hits more easily: a longer and wider blow, and the mouse counts as
## larger than it is (it is enough to touch its rim). For a bot the mouse's middle must be within
## ATTACK_REACH and ATTACK_ARC.
const PLAYER_ATTACK_REACH := 1.2
const PLAYER_ATTACK_ARC := 60.0
const MOUSE_HIT_RADIUS := 0.6 ## Cells; only for blows, it still fits through where it did (PLAYER_RADIUS).
## The blow only lands after this wind-up: a mouse that sidesteps out of the narrow
## arc at the last moment dodges it.
const ATTACK_WINDUP := 0.12
const SWIPE_TIME := 0.2 ## How long a swipe takes (wind-up included).
const LUNGE_AFTER := 0.16 ## Seconds: a button held longer than this is no click.
const LUNGE_TIME := 0.35
const LUNGE_SPEED := 1.5 ## Times CAT_SPEED while lunging.
## A lunge held to its very end without a hit tires the cat: extra seconds of cooldown.
const FULL_LUNGE_FATIGUE := 0.3
## Speeds are DBD's at 2.5 cells a metre, so whatever decides how far a mouse gets ahead in
## a chase (these cooldowns, the boost, the stun, breaking a pallet, the cat's vault,
## bloodlust) lasts as long as in DBD: x 0.7 like the jobs, the mice lost a third of every lead.
const ATTACK_HIT_COOLDOWN := 2.7
const ATTACK_MISS_COOLDOWN := 1.5
## A lunge that runs into a wall or other obstacle ends there, like a miss.
const ATTACK_OBSTRUCTED_COOLDOWN := 1.5
const CAT_HIT_SLOWDOWN := 0.1 ## Speed multiplier right after a hit (90% slower).
const CAT_MISS_SLOWDOWN := 0.29 ## Speed multiplier right after a miss or an obstacle.
## Share of the cooldown the full slowdown lasts; the speed then climbs back.
const COOLDOWN_HOLD := 0.5
## A hit mouse gets a short burst of speed (DBD: x1.65 for 1.8 s).
const MOUSE_HIT_SPEED_BOOST := MOUSE_RUN_SPEED * 0.65
const MOUSE_BOOST_TIME := 1.8
## A dying mouse bleeds out after this much time on the ground in all (DBD: 240 s,
## cumulative: a mouse healed or unhooked and downed again goes on from where its
## timer stopped). It doesn't run while carried or hooked.
const DYING_TIME := 240.0 * 0.7
## A dying mouse crawls (DBD: 0.7 m/s = 17.5% of running), and faster after half
## its bleed-out time, up to 1.05 m/s (26.25%) at the end.
const CRAWL_SPEED := MOUSE_RUN_SPEED * 0.175
const CRAWL_SPEED_LATE := MOUSE_RUN_SPEED * 0.2625

# Vaulting (Space) through windows and low gaps, with Dead by Daylight's ratios.
# A mouse's vault is fast if it ran straight at the opening for at least
# VAULT_RUN_UP cells; medium whenever else the run key is held, from any angle and at
# any speed; slow only if it does not run. How fast it came is judged on its momentum:
# the velocity averaged over MOMENTUM_TIME seconds. Only a fast vault keeps the
# momentum; after the others the mouse starts from standstill.
const VAULT_REACH := 0.35 ## Cells between the character's edge and the opening.
const VAULT_BUFFER := 0.25 ## A Space press is remembered this long, in seconds.
const HIT_PASS_TIME := 0.7 ## Seconds a mouse that was just hit runs through other characters.
const MOMENTUM_TIME := 0.25
const VAULT_RUN_MOMENTUM := 0.7 ## Momentum needed to count as running, times MOUSE_RUN_SPEED.
const VAULT_FAST_ANGLE := 25.0 ## Degrees off the straight line through the opening.
## Straight run-up for a fast vault, in cells: about what it takes to get up to speed. (DBD's 2.5 m at
## 4 m/s would be 6.25: too far here, where every step aside to line up begins a new run-up.)
const VAULT_RUN_UP := 3.0
const VAULT_LATE := 0.25 ## Seconds after running into the opening in which Space still makes it a fast one.
const VAULT_MAX_ANGLE := 100.0 ## Beyond this the mouse runs away from the opening: no fast vault.
## A mouse's vault times are further apart than DBD's (x 0.7: 0.35, 0.63 and 1.05 s), so that one
## feels which it was: a fast one is a dash straight through, a
## medium one a reckless leap, a slow one a careful climb without a sound.
const VAULT_TIME_FAST := 0.25
const VAULT_TIME_MEDIUM := 0.55
const VAULT_TIME_SLOW := 1.4
const VAULT_TIME_CAT := 1.7

# Chases, loud noises and blocked windows, as in Dead by Daylight.
# A mouse is in a chase while the cat sees it, and CHASE_BUFFER seconds after.
# Fast and medium vaults are loud: the cat is shown where they happened.
# A mouse that vaults the same window WINDOW_BLOCK_VAULTS times in one chase gets
# that window blocked (for itself only) for WINDOW_BLOCK_TIME seconds; one more
# vault there in the WINDOW_REBLOCK_TIME seconds after it opens blocks it again.
const CHASE_BUFFER := 5.0
const LOUD_NOISE_TIME := 3.0
const WINDOW_BLOCK_VAULTS := 3
const WINDOW_BLOCK_TIME := 30.0
const WINDOW_REBLOCK_TIME := 30.0

# Pallets, generators, exit gates, hooks and healing, with Dead by Daylight's
# durations where it has a known value: the jobs scaled x 0.7, what belongs to a chase
# not (see ATTACK_HIT_COOLDOWN); the others are our own.
# Interaction keys: Space is a press (vault, drop a pallet, pick up, hook, break a
# pallet), E is held (repair, heal, unhook, open a gate).
const USE_HALF_ANGLE := 75.0 ## The cat uses what is at most this far (degrees) from where it looks.
const INTERACT_REACH := 0.8 ## Cells between a character's edge and an object it uses.
## Every pallet gap is this many cells long (MapGenerator.normalize_pallets()); a
## dropped pallet fills it from wall to wall.
const PALLET_LENGTH := 3
## A dropped pallet's width across the gap, in pixels (its sprite, its hitbox).
const PALLET_WIDTH := 20.0
## A cat this close to a dropping pallet's middle line (cells) is stunned.
const PALLET_STUN_REACH := 2.0
const PALLET_DROP_TIME := 0.3
const PALLET_STUN_TIME := 2.0 ## Also when a mouse wiggles free.
const PALLET_BREAK_TIME := 2.6
const GENERATOR_COUNT := 7
const GENERATOR_TIME := 90.0 * 0.7 ## One mouse alone.
## Several at one generator get in each other's way: how fast each of them is, by how many they
## are. Two are 1.5 times as fast as one, not twice (the perk Teamwork turns it round).
const REPAIR_TOGETHER: Array[float] = [1.0, 0.75, 0.65, 0.57]
## The cat kicks a generator that is begun but not done: it loses a share of the
## whole job at once, then regresses (this share a second; DBD: 5%, 0.28%) until a
## mouse touches it. One already regressing can't be kicked again.
const GENERATOR_KICK_TIME := 2.0 * 0.7
const GENERATOR_KICK_LOSS := 0.05
const GENERATOR_REGRESS := 0.003
const GATE_OPEN_TIME := 20.0 * 0.7
const ROLLER_TIME := 3.2 ## Seconds a powered roller door takes to go up,
const ROLLER_PASSABLE := 0.5 ## and how far up one can see and go through under it.
const GATE_WIDTH := 5
const COLLAPSE_TIME := 120.0 * 0.7 ## Endgame collapse, from the first gate opening.
const HEAL_TIME := 16.0 * 0.7
## A mouse being healed is held in place. One that runs breaks away, and nobody can hold it
## again until it has stopped running for this long (seconds).
const HEAL_BREAK_TIME := 0.8
## A mouse on the ground gathers strength itself (E held; DBD: 32 s for the whole bar), but only
## up to this share: somebody else has to do the rest.
const RECOVER_TIME := 32.0 * 0.7
const RECOVER_SHARE := 0.95
const UNHOOK_TIME := 1.0
# A mouse on its first hook stage may try to get off by itself (E held), as in Dead
# by Daylight: a small chance, a few tries a hook, each failure costs hook time.
const SELF_UNHOOK_TIME := 1.5 * 0.7
const SELF_UNHOOK_CHANCE := 0.04
const SELF_UNHOOK_TRIES := 3
const SELF_UNHOOK_COST := 20.0 * 0.7 ## Seconds off the hook stage.
const PICKUP_TIME := 1.5
const PICKUP_HELD := 0.3 ## Share of it after which a stunned or blinded cat drops the mouse back on its feet.
## Skill checks in the second hook stage. The first comes at once; then so many seconds lie
## between two of them at the start of the stage, at its end, and at last in overtime. They get
## more frequent fast at first, and hardly any more toward the end.
const HOOK_CHECK_FIRST := 0.5
const HOOK_CHECK_GAP := [6.0, 1.5, 0.8]
## What has to be hit shrinks after this share of the stage: to so much of it at the end of the
## stage, and at last in overtime.
const HOOK_CHECK_SHRINKS := 0.6
const HOOK_CHECK_ZONE := [0.5, 0.14]
## When the time of the second stage is over the mouse lives on for as long as it holds on. After
## so many seconds of this overtime it is as hard as it gets.
const HOOK_OVERTIME := 20.0
const HOOK_GREAT_FREEZE := 3.0 ## A great one stops the clock, and puts the next one off, this long.
const HOOK_FAILS := 3 ## So many failed ones on one hook kill,
const HOOK_FAILS_IN_ROW := 2 ## or so many one after the other.
const HOOK_DEATH_TIME := 2.4 ## How long a mouse takes to die on a hook; then the hook breaks.
const HOOK_TIME := 1.2
const CARRY_SPEED := 0.7 ## Cat speed multiplier while carrying a mouse (slower than a running mouse).
## A wiggling mouse pulls the cat that walks with it to a random side, again and again: this
## much of its speed is added that way, for so many seconds, with such pauses (from, to).
const WIGGLE_PULL := 0.4
const WIGGLE_PULL_TIME := [0.35, 0.6]
const WIGGLE_PULL_PAUSE := [0.2, 0.45]
const WIGGLE_TIME := 16.0 * 0.7 ## Wiggling (alternating A and D) this long frees a carried mouse.
const HOOK_STAGE_TIME := 60.0 * 0.7 ## Each of the two hook stages.
const HOOKS_TO_SACRIFICE := 3 ## The third hook kills at once.

# Perks (Perks): what each one's number means is said in Perks.ABOUT. Kept small: a perk is to
# suit a way of playing, not to decide the match.
const PERK_SELF_CARE := 0.5 ## Times the speed of healing another.
const PERK_TEAMWORK := 0.05 ## How much faster each repairs for every other mouse at the generator.
const PERK_SPRINT_SPEED := 1.5 ## Times MOUSE_RUN_SPEED (DBD: Sprint Burst, tier III).
const PERK_SPRINT_TIME := 3.0
const PERK_SPRINT_REST := 40.0 ## Seconds without running until it is ready again.
const PERK_KINDRED_RANGE := 40.0 ## Cells from the hook in which the cat shows (DBD: 16 m).
const PERK_CLAWS := 0.85 ## Times the cooldown after an attack.
const PERK_PAWS_LOSS := 0.12 ## In the place of GENERATOR_KICK_LOSS.
const PERK_PAWS_REGRESS := 2.0 ## Times GENERATOR_REGRESS.
const PERK_BULLDOZER := 0.75 ## Times PALLET_BREAK_TIME and VAULT_TIME_CAT.
const PERK_INSIDIOUS_AFTER := 2.0 ## Seconds the cat has to stand still (DBD: Insidious, tier III).

# Skill checks (minigames) while repairing, healing and struggling on the hook.
const SKILL_CHECK_MIN_GAP := 4.0
const SKILL_CHECK_MAX_GAP := 12.0
const SKILL_CHECK_ANSWER_TIME := 4.0 ## No answer in this many seconds counts as a fail.
const SKILL_CHECK_GREAT_BONUS := 0.01 ## Of the whole job, as in DBD.
const SKILL_CHECK_FAIL_PENALTY := 0.10 ## Of the whole job, as in DBD.

## Nobody moves for this long (seconds) at the start of a match.
const START_COUNTDOWN := 3.0
## In a chase the cat waits this much longer than the mouse.
const CHASE_HEAD_START := 3.0

## Infection Tag (Infection): the time there is at first, what a catch adds to it (the first
## the most, every other only so much of the one before), how long the mice have before the
## cat starts, how often they squeak, and how long a caught one hangs before it turns, and turns.
const INFECTION_TIME := 180.0
const INFECTION_BONUS := 60.0
const INFECTION_BONUS_SHARE := 0.75
const INFECTION_HEAD_START := 10.0
const SQUEAK_EVERY := 25.0
const SQUEAK_SHOW_TIME := 4.0
const TRANSFORM_AFTER := 0.9
const TRANSFORM_TIME := 3.0


## What the `nth` catch (1, 2 ...) adds to the time: 60, 45, 34, 25, 19, 14 s and so on.
static func infection_bonus(nth: int) -> float:
	return INFECTION_BONUS * pow(INFECTION_BONUS_SHARE, nth - 1)


## The red light on the ground in front of the cat (RedStain): cells and degrees.
const RED_STAIN_LENGTH := 9.0
const RED_STAIN_ANGLE := 60.0

# Terror radius and scratch marks. Within the cat's terror radius a mouse feels
# its heartbeat (red pulsing screen edges), stronger and faster the closer the cat
# is; walls don't stop it. The cat runs from its edge to the mouse in a good 7 s. A running mouse
# leaves scratch marks only the cat sees.
const TERROR_RADIUS := 32.0 * 2.5 ## DBD's usual 32 m, at 2.5 cells per metre.
const HEARTBEAT_SLOW := 0.9 ## Beats per second at the edge of the terror radius.
const HEARTBEAT_FAST := 2.3 ## Beats per second right next to the cat.
const SCRATCH_TIME := 7.0 ## Seconds a scratch mark takes to fade.
const SCRATCH_INTERVAL := 0.15 ## Seconds between marks while running.
## Scratch marks are scattered, so a trail does not tell at once which way a mouse
## turned: within this many cells around its path (behind it to a little ahead) ...
const SCRATCH_SPREAD := 1.6
## ... and this share of them stray further, in any direction it could have gone
## (open ground in a straight line from the mouse), up to SCRATCH_STRAY_REACH cells.
const SCRATCH_STRAY_CHANCE := 0.3
const SCRATCH_STRAY_REACH := 3.2
const SCRATCH_SPEED := 0.8 ## Running means at least this share of MOUSE_RUN_SPEED.

# Bloodlust: the longer a chase, the faster the cat (Dead by Daylight: after 15, 25
# and 35 s, +0.2, +0.4 and +0.6 m/s; speeds at 2.5 cells per metre).
# A hit, a stun, breaking a pallet or losing the chase resets it.
const BLOODLUST_TIMES := [15.0, 25.0, 35.0]
const BLOODLUST_BONUS := [0.2 * 2.5, 0.4 * 2.5, 0.6 * 2.5]
# Blood: injured, dying or carried mice drip blood, which everyone sees. Seconds between two drops:
# on the move (however slowly; much rarer than scratch marks), standing still, and down.
const BLOOD_INTERVAL := 0.42
const BLOOD_INTERVAL_STILL := 0.8
const BLOOD_INTERVAL_DOWN := 0.3
const BLOOD_TIME := 7.0
# Crows: a mouse standing still too long (not working on anything) startles crows,
# which everyone sees. Our own values.
const CROW_IDLE_TIME := 120.0
const CROW_REPEAT := 4.0
const CROW_SHOW_TIME := 3.0
const CROW_MOVE := 1.0 ## Moving less than this many cells counts as standing still.
# Hatch: opens when only one mouse is left in play (and the match had more mice, or
# a generator is done). That mouse escapes by jumping in; the cat can close it,
# which powers the exit gates and starts the endgame collapse.
const HATCH_JUMP_TIME := 0.5
const HATCH_CLOSE_TIME := 1.0

# Scores, on the lines of Dead by Daylight's bloodpoints: the deeds, the category
# each counts in and its points (a whole job, one time, or a second of a chase).
# "generator left": for the cat, each one the mice still needed at the end.
const SCORE_CAP := 8000.0 ## A category, a match.
const SCORE_CATEGORIES := {
	Role.MOUSE: ["Objectives", "Altruism", "Boldness", "Survival"],
	Role.CAT: ["Brutality", "Hunter", "Sacrifice", "Gatekeeper"],
}
const SCORES := {
	"repair": ["Objectives", 1250.0], "open gate": ["Objectives", 1250.0], "chest": ["Objectives", 500.0],
	"heal": ["Altruism", 500.0], "unhook": ["Altruism", 1500.0],
	"evade": ["Boldness", 40.0 / 0.7], "stun": ["Boldness", 1000.0], "blind": ["Boldness", 250.0],
	"escape": ["Survival", 5000.0], "wiggle free": ["Survival", 1000.0], "free itself": ["Survival", 1500.0], "self heal": ["Survival", 250.0],
	"hold out": ["Survival", 15.0], "last mouse": ["Survival", 3000.0], "infect": ["Sacrifice", 1500.0], # (Infection Tag; the first is a second of it)
	"hit": ["Brutality", 500.0], "down": ["Brutality", 500.0], "break pallet": ["Brutality", 250.0], "kick": ["Brutality", 250.0],
	"chase": ["Hunter", 40.0 / 0.7], "locker grab": ["Hunter", 1500.0],
	"hook": ["Sacrifice", 500.0], "kill": ["Sacrifice", 1000.0],
	"generator left": ["Gatekeeper", 1500.0],
}

# Lockers: a mouse hides in one (Space in, Space out); with the run key held it rushes
# in or out: a single leap, gone in a blink, but loud. Slowly it is careful and silent. The cat
# opens a locker with Space and carries off a mouse it finds inside.
# Our own durations.
const LOCKER_ENTER_TIME := 1.2
const LOCKER_EXIT_TIME := 1.5 ## (with a look round the door first)
const LOCKER_RUSH_TIME := 0.2
const LOCKER_SEARCH_TIME := 1.2 ## The cat looks into an empty one.
const LOCKER_GRAB_TIME := 1.4 ## Pulling a mouse out of it onto the shoulder, once its doors are open.

# Chests and items. A mouse opens a chest by holding E (DBD: 10 s, x 0.7); a random item
# then lies on it. A mouse takes an item with E and puts it down with G, for anyone, with
# the charge it has left (GroundItems); an empty one stays an empty one. It is used by holding
# the right mouse button: a medkit heals the mouse itself standing still, a toolbox speeds
# up repairing, a map shows generators, gates, chests and an open hatch far around: above
# the fog on the screen, with arrows at its edge beyond. A toy mouse runs off (ToyMice),
# binoculars let a mouse see much farther, but only in a narrow strip, a flashlight blinds the cat (Flashlights).
# The numbers are our own; the tables go by Quality.
const CHEST_COUNT := 3
const CHEST_TIME := 10.0 * 0.7
const QUALITY_NAMES: Array[String] = ["common", "uncommon", "rare", "epic"]
const QUALITY_COLORS: Array[Color] = [Color(0.72, 0.53, 0.35), Color(0.38, 0.82, 0.35), Color(0.35, 0.62, 1.0), Color(0.93, 0.2, 0.2)]
const QUALITY_CHANCES: Array[float] = [45.0, 30.0, 18.0, 7.0] ## Of what is in a chest.
const MEDKIT_SPEED: Array[float] = [1.1, 1.25, 1.4, 1.6]
const MEDKIT_HEALS: Array[float] = [1.0, 1.5, 2.0, 3.0] ## Whole self heals in a full one, exactly (MatchRules._heal_self()).
const TOOLBOX_BONUS: Array[float] = [0.4, 0.5, 0.6, 0.75] ## Extra share of repair speed.
const TOOLBOX_TIME: Array[float] = [16.0, 18.0, 21.0, 24.0] ## Seconds of use.
const MAP_TIME: Array[float] = [3.5, 4.5, 5.5, 7.0] ## Seconds: a few good looks at it.
const MAP_RADIUS: Array[float] = [100.0, 125.0, 160.0, INF] ## Cells (100: half a large map).
const TOY_CELLS: Array[float] = [32.0, 40.0, 48.0, 60.0] ## How far it runs.
const BINOCULARS_SIGHT: Array[float] = [1.8, 2.2, 2.6, 3.0] ## Times MOUSE_VIEW_RADIUS.
const BINOCULARS_ANGLE := 40.0 ## Degrees one sees through them.
const BINOCULARS_NEAR := 3.0 ## Cells one still sees all around meanwhile.
const BINOCULARS_TIME: Array[float] = [12.0, 15.0, 18.0, 22.0] ## Seconds of looking.
const BINOCULARS_RAISE := 0.35 ## Seconds until one sees all that far, and back.
const LIGHT_TIME: Array[float] = [10.0, 11.5, 13.0, 15.0]
const LIGHT_RANGE: Array[float] = [11.0, 12.0, 13.0, 14.0] ## Cells: as far as the beam is drawn it dazzles, too.
const LIGHT_BUILDUP: Array[float] = [1.7, 1.5, 1.35, 1.2] ## Seconds on the point until the cat is blind.
const DAZZLE_FADE := 0.35 ## Of it lost in a second out of the light.
const BLIND_TIME := 1.6

# Network: positions are sent to a peer only for characters its own character sees
# (and for this long after it lost sight, against flicker). A client hides a
# character it has not heard about for NET_STALE_TIME. A client predicts its own
# movement and is corrected by the server; errors above NET_SNAP cells snap.
const NET_SIGHT_GRACE := 0.25
const NET_STALE_TIME := 0.35
const NET_SNAP := 3.0

# What mice know about the map: like auras in Dead by Daylight, mice see the
# generators for a few seconds when the match starts, and the exit gates for a few
# seconds when they get powered; otherwise only what their character sees.
const GATE_REVEAL_TIME := 5.0

# Vision: walls block the line of sight (see fog_of_war.gd).
# Mice see all around them, the cat only in front of it.
const MOUSE_VIEW_RADIUS := 17.0
const MOUSE_VIEW_ANGLE := 360.0
const CAT_VIEW_DISTANCE := 21.0
const CAT_VIEW_ANGLE := 150.0
## Stagger after a fall (seconds), by how high it was (in wall heights, about 1.25 m
## each). Half of DBD's for a mouse (there 0.5 s from 1.25 m, more the higher it was,
## up to 2 s from 5 m). (There the killer has none; here the cat has a very short one.)
const FALL_STAGGER := {Role.MOUSE: 0.25, Role.CAT: 0.05} ## Per height.
const FALL_STAGGER_MOST := {Role.MOUSE: 1.0, Role.CAT: 0.2}
const HILL_DROP := 2 ## Off a hill (MapHill), and out of an upper floor.
const FLOOR_DROP := 4
const FALL_TIME := 0.6 ## Seconds from the edge of an upper floor to the ground; the stagger comes after it.
## Besides its cone, the cat sees this close all around it.
const CAT_NEAR_SIGHT := 3.0
## A pallet on its head leaves the cat with no more than that near sight. After DAZE_HOLD
## seconds the rest comes back in beats over DAZE_RECOVERY seconds: each one jumps up to a
## peak and sinks back to a low (shares of the whole view distance).
const DAZE_HOLD := 1.0
const DAZE_RECOVERY := 2.4
const DAZE_PEAKS: Array[float] = [0.3, 0.55, 0.8, 1.0]
const DAZE_LOWS: Array[float] = [0.0, 0.1, 0.3, 0.55, 1.0]

# Spawning
const MIN_SPAWN_DISTANCE := 8.0


## How far behind a wall a character of `target_height` stays hidden from a viewer
## `to_wall` away from it (same unit as `to_wall`). Only for walls lower than the
## viewer; higher walls hide everything behind them.
static func hidden_zone(viewer_height: int, wall_height: int, target_height: int, to_wall: float) -> float:
	return maxf((HIDE_MARGIN + wall_height - target_height) * to_wall / (viewer_height - wall_height), 0.0)


## How long a character staggers after falling from `height`.
static func fall_time(role: Role, height: int) -> float:
	return minf(FALL_STAGGER[role] * height, FALL_STAGGER_MOST[role])


## View distance in cells.
static func view_range(role: Role) -> float:
	return CAT_VIEW_DISTANCE if role == Role.CAT else MOUSE_VIEW_RADIUS


## The share of its view distance a cat has `time` seconds after a pallet hit it.
static func dazed_sight(time: float) -> float:
	var beat := (time - DAZE_HOLD) / DAZE_RECOVERY * DAZE_PEAKS.size()
	if beat <= 0.0:
		return 0.0
	var k := int(beat)
	if k >= DAZE_PEAKS.size():
		return 1.0
	var part := beat - k
	return lerpf(DAZE_LOWS[k], DAZE_PEAKS[k], smoothstep(0.0, 0.3, part)) if part < 0.3 \
		else lerpf(DAZE_PEAKS[k], DAZE_LOWS[k + 1], smoothstep(0.3, 1.0, part))


## Generators the mice must finish to power the exit gates (DBD: 5 of 7 with four
## mice); fewer with fewer mice.
static func required_generators(mice: int) -> int:
	return clampi(mice + 1, 2, 5)


## Full field of view in degrees, centred on the character's facing.
static func view_angle(role: Role) -> float:
	return CAT_VIEW_ANGLE if role == Role.CAT else MOUSE_VIEW_ANGLE


static func item_name(item: Item) -> String:
	return ["no item", "medkit", "toolbox", "map", "toy mouse", "binoculars", "flashlight"][item]


## With how good it is: "rare medkit".
static func item_label(item: Item, quality: int) -> String:
	return item_name(item) if item == Item.NONE else "%s %s" % [QUALITY_NAMES[quality], item_name(item)]


## A charge as written: only an empty one is 0%.
static func percent(charge: float) -> int:
	return ceili(charge * 100.0 - 0.001)


static func random_quality() -> Quality:
	var roll := randf() * 100.0
	for quality: int in QUALITY_CHANCES.size():
		roll -= QUALITY_CHANCES[quality]
		if roll < 0.0:
			return quality as Quality
	return Quality.COMMON


static func role_name(role: Role) -> String:
	return "Cat" if role == Role.CAT else "Mouse"


static func health_name(health: Health) -> String:
	return ["Healthy", "Injured", "Dying", "Hooked", "Dead", "Escaped"][health]
