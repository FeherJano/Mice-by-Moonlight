class_name DevSettings
extends RefCounted
## Dev test switches. Static, so they last through character switches (Q) and new
## maps (R) for the whole run of the program; the dev menu (DevPanel) and the
## keys change them. They only take effect in a dev test (Network.test_mode).

## Fog of war on (F).
static var fog := true
## The whole-map camera instead of the character's (Tab).
static var overview := false
## The character camera's zoom; 0 for the game's own (all one may see fits on the screen).
static var zoom := 0.0
## Game speed (Engine.time_scale).
static var time_scale := 1.0
## Every object highlight drawn as if seen, through the fog too.
static var reveal_objects := false
## The bots' paths and goals drawn on the map (AIOverlay).
static var show_ai := false
## Every collision shape drawn over the sprites (HitboxOverlay).
static var show_hitboxes := false
## Skill checks answer themselves (a random result, mostly good).
static var auto_skill_checks := false
## Mice can't be hit.
static var mice_invulnerable := false
## Items never run out.
static var endless_items := false
## The dev menu is open.
static var panel_open := false
## Where that menu (or the cheats', CheatPanel) is on the screen: clicks there are not attacks.
static var panel_rect := Rect2()


static func active() -> bool:
	return Network.test_mode


## True if the mouse pointer is over the dev or the cheat menu (so the click belongs to it).
static func pointer_on_panel(viewport: Viewport) -> bool:
	return panel_rect.has_point(viewport.get_mouse_position())
