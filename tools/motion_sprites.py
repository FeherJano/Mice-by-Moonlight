"""The sprites of things and characters in motion: a locker's doors swinging, a chest's
lid, a falling pallet, the gate's lever, the hatch's lid, and the poses that go with them.

    python tools/motion_sprites.py                    just these
    python tools/make_sprites.py                      everything, these too
    python tools/motion_sprites.py --preview FOLDER   and contact sheets to look at

- motion/<name>.png: 4 columns (facing south, west, north, east), a row per stage.
- characters/<role>_<pose>.png: 8 rows (directions), a column per frame (any number).
Which stage and frame is shown when is in the game: scripts/player/action_motion.gd and
scripts/game/object_motion.gd.
"""
import math
import os
import sys

from PIL import Image

import make_sprites as kit


# --- Parts of things (drawn facing south, like in make_sprites.py) ----------------------

DOOR_ANGLES = (0, 14, 38, 64, 90, 112)      # degrees a door has swung, a stage each


def _locker_half(single):
    return 6 if single else 15


def locker_inside(single):
    """The locker without its doors: dark inside, the frame at the sides."""
    def draw(c, _stage):
        half = _locker_half(single)
        c.box(-half, -9, half, 9, "void", 1.0)
        c.box(-half, 3, -half + 1, 9, "locker_door", 10.0)
        c.box(half - 1, 3, half, 9, "locker_door", 10.0)
        c.box(-half + 2, 7.6, half - 2, 9, "metal_dark", 1.6)     # the sill
        locker_top(single)(c, 0)
    return draw


def locker_top(single):
    """Only the top, drawn over who stands inside."""
    def draw(c, _stage):
        half = _locker_half(single)
        c.box(-half, -9, half, 3, "locker", 15.0)
        if single:
            return
        c.box(-half, -9, half, -8, "locker_door", 15.3)
        for x in (-9.0, -3.0, 3.0, 9.0):
            c.box(x - 0.5, -6.5, x + 0.5, 1.5, "locker_door", 15.2)
    return draw


def locker_door(single, side):
    """One of two doors (side -1 or 1), hinged at the locker's corner, seen from above as
    it swings out."""
    def draw(c, stage):
        half = _locker_half(single)
        angle = math.radians(DOOR_ANGLES[stage])
        wide = half - 0.5
        slant = 3.2 * math.cos(angle)                     # (how much of its face still shows)
        hinge = (side * (half - 0.5), 6.4)
        for k in range(3 if slant > 1.0 else 1):          # the face, down to its foot
            drop = slant * k / 2.0
            tip = (hinge[0] - side * wide * math.cos(angle), hinge[1] + wide * math.sin(angle) + drop)
            c.capsule([(hinge[0], hinge[1] + drop), tip], 1.3, "locker_door", 13.4 - k * 0.3)
        tip = (hinge[0] - side * wide * math.cos(angle), hinge[1] + wide * math.sin(angle))
        for t in ((0.3, 0.5) if single else (0.22, 0.4, 0.58)):         # its vents
            c.ellipse(hinge[0] + (tip[0] - hinge[0]) * t, hinge[1] + (tip[1] - hinge[1]) * t, 0.8, 0.8, "black", 14.0)
        c.ellipse(hinge[0] + (tip[0] - hinge[0]) * 0.86, hinge[1] + (tip[1] - hinge[1]) * 0.86, 1.3, 1.3, "hazard", 14.4)
    return draw


def chest_lid(c, stage):
    """The chest with its lid from just lifted to flipped all the way back."""
    if stage >= 4:
        return kit.chest_open(c)
    edge = (4.8, 1.6, -2.0, -4.0)[stage]                  # how far the lid still reaches
    lift = (8.0, 9.5, 10.0, 8.0)[stage]
    back = (-8.0, -8.8, -9.8, -10.2)[stage]
    c.box(-11, -2, 11, 6, "wood", 6.0, dome=True)
    c.box(-9, -1.5, 9, 4.6, "black", 6.5)
    c.box(-11, back, 11, edge, "wood", lift, dome=True)
    for x in (-7, 7):
        c.box(x - 1.2, back, x + 1.2, edge, "metal_dark", lift + 0.3, dome=True)
    c.box(-11, edge - 0.9, 11, edge, "wood_dark", lift + 0.2)
    c.box(-2.4, 4.4, 2.4, 8, "hazard", 7.0)


def pallet_fall(c, stage):
    """Tipping from its end of the gap (west) until it lies across it."""
    angle = math.radians((24, 42, 58, 73, 85)[stage])
    reach = -23 + 46 * math.sin(angle)
    high = 15.0 * math.cos(angle)
    for x in range(-23, int(reach) + 1):
        t = (x + 23) / max(reach + 23, 1.0)
        for y in range(-9, 10, 4):                        # the boards, rising toward the far end
            c.box(x, y, x + 1, y + 2, "wood", 2.6 + high * t)
        c.box(x, -9, x + 1, 9, "wood_dark", 2.0 + high * t)
    for t in (0.04, 0.5, 0.94):
        x = -23 + (reach + 23) * t
        c.box(x - 1, -9, x + 1, 9, "wood_dark", 3.0 + high * t)


def pallet_cracked(c, stage):
    """Lying, after the cat's first and second blow."""
    kit.pallet_down(c)
    breaks = [[(-6, -8), (-3, -4), (-7, 0), (-4, 5)], [(8, 8), (5, 4), (9, -1), (6, -8)], [(-4, 5), (-8, 8)]]
    for line in breaks[:1 + stage * 2]:
        c.capsule(line, 0.9, "black", 3.4)
    if stage:
        c.box(-3, -5, 4, -3, "void", 3.5)                 # a board gone
        c.box(1, 3, 7, 5, "void", 3.5)


def gate_lever(c, stage):
    """Stage = lamps lit (0 to 3) + 4 with the lever pulled down."""
    lamps, pulled = stage % 4, stage >= 4
    c.box(-5, -4, 5, 4, "metal", 7.0)
    c.box(-4, -3, 4, 0, "metal_dark", 7.4)
    for k in range(3):
        c.ellipse(-3 + k * 3, -2, 1.2, 1.2, "exit" if k < lamps else "red", 8.6, dome=False)
    c.box(-1.4, 0.6, 1.4, 2.4, "metal_dark", 7.8)
    if pulled:
        c.box(-1, 1, 1, 7.4, "hazard", 9.0)
        c.ellipse(0, 7, 1.8, 1.4, "red", 9.4)
    else:
        c.box(-1, 1, 1, 4, "hazard", 9.0)
        c.ellipse(0, 4, 1.8, 1.4, "red", 9.4)


def hatch_lid(c, stage):
    """The lid from flipped back (0) to almost shut (4)."""
    kit.hatch_frame(c)
    kit.hatch_shaft(c)
    angle = math.radians((25, 60, 95, 130, 158)[stage])   # 0 = flipped back, 180 = shut
    edge = -15.5 - 31 * math.cos(angle)
    if edge < -15.5:
        kit.hatch_door(c, min(edge, -18.0), -15.5, 8.0 + 8 * math.sin(angle), True)
    else:
        kit.hatch_door(c, -15.5, max(edge, -12.0), 8.0 + 8 * math.sin(angle))


PARTS = {  # name: (drawing(canvas, stage), stages, side of the square frames)
    "locker_inside": (locker_inside(False), 1, 56),
    "locker_top": (locker_top(False), 1, 56),
    "locker_door_a": (locker_door(False, -1), 6, 56),
    "locker_door_b": (locker_door(False, 1), 6, 56),
    "locker_single_inside": (locker_inside(True), 1, 40),
    "locker_single_top": (locker_top(True), 1, 40),
    "locker_single_door_a": (locker_door(True, -1), 6, 40),
    "locker_single_door_b": (locker_door(True, 1), 6, 40),
    "chest_lid": (chest_lid, 5, 30),
    "pallet_fall": (pallet_fall, 5, 48),
    "pallet_cracked": (pallet_cracked, 2, 48),
    "gate_lever": (gate_lever, 8, 20),
    "hatch_lid": (hatch_lid, 5, 88),
}


def part_sheet(draw, stages, side):
    sheet = Image.new("RGBA", (side * 4, side * stages))
    for stage in range(stages):
        for k in range(4):
            c = kit.Canvas((side, side), angle=k * math.pi / 2.0)
            c._local = kit._object_local(c, k)
            draw(c, stage)
            sheet.paste(Image.fromarray(c.render()), (k * side, stage * side))
    return sheet


# --- Poses -----------------------------------------------------------------------------

def _mix(frame, values):
    return values[frame]


def mouse_inside(c, frame):
    """The same from inside a locker, where there is no room for its tail behind it."""
    mouse_door(c, frame, [(-5.6, 4.4), (-1.5, 6.4), (2.0, 6.6)])


def mouse_peek(c, frame):
    """Its head round a locker's door that is ajar, the body still inside: 0 the nose
    first, 1 looking to one side, 2 to the other, 3 straight ahead."""
    reach = _mix(frame, [5.6, 8.6, 8.8, 7.6])
    turn = _mix(frame, [0.0, 1.05, -1.05, 0.0])
    side = 5.2
    c.ellipse(-1.5, 1.5, 5.6, 5.0, "fur", 4.4)
    c.capsule([(-1.0, 2.0), (reach - 1.5, side)], 2.6, "fur", 4.4)
    if frame != 2:                                                # a paw on the shut door's edge
        c.ellipse(7.8, -0.6, 1.2, 1.1, "pink", 6.2)

    mouse_head(c, reach, side, turn, 4.9)


def mouse_head(c, hx, hy, turn, high):
    """A mouse's head at (hx, hy), turned by `turn` (radians) to one side."""
    def at(x, y):
        return (hx + x * math.cos(turn) - y * math.sin(turn), hy + x * math.sin(turn) + y * math.cos(turn))
    c.ellipse(*at(0.0, 0.0), 3.5, 3.5, "fur", high)
    for snout in (1.6, 3.0):
        c.ellipse(*at(snout, 0.0), 3.6 - snout * 0.5, 3.6 - snout * 0.5, "fur", high)
    for ear in (-1, 1):
        c.ellipse(*at(-1.8, ear * 3.4), 2.1, 2.1, "fur", high + 0.4)
        c.ellipse(*at(-1.6, ear * 3.6), 1.3, 1.3, "pink", high + 0.7)
        c.ellipse(*at(2.0, ear * 1.7), 1.0, 1.0, "eye", high + 1.1)
    c.ellipse(*at(5.2, 0.0), 1.2, 1.2, "pink", high + 0.5)


def mouse_over(c, frame):
    """A careful climb over a ledge: 0 up on it with its fore paws, 1 a look to one side,
    2 to the other, 3 a hind leg pulled up, 4 flat across on its belly, 5 let down on the
    far side, 6 crouching there."""
    x, long, wide, high = [(0.0, 5.6, 5.2, 4.8), (0.6, 5.8, 5.1, 5.0), (0.6, 5.8, 5.1, 5.0), (1.0, 7.0, 4.8, 5.8),
                           (0.6, 8.4, 4.3, 6.4), (0.4, 7.2, 4.6, 5.0), (0.0, 6.0, 5.6, 3.4)][frame]
    head, head_high, turn = [(6.4, 5.4, 0.0), (10.0, 5.8, 0.85), (10.0, 5.8, -0.85), (8.4, 6.0, 0.0),
                             (9.8, 5.4, 0.0), (8.8, 3.8, 0.0), (5.8, 3.4, 0.0)][frame]
    paws = [[(8.6, -4.4, 5.4), (8.6, 4.4, 5.4), (-4.6, -4.8, 1.2), (-4.6, 4.8, 1.2)],
            [(5.4, -6.6, 5.4), (5.4, 6.6, 5.4), (-4.4, -4.8, 1.2), (-4.4, 4.8, 1.2)],
            [(5.4, -6.6, 5.4), (5.4, 6.6, 5.4), (-4.4, -4.8, 1.2), (-4.4, 4.8, 1.2)],
            [(10.4, -4.4, 5.2), (7.6, 5.0, 5.2), (0.4, 6.2, 5.0), (-7.0, -3.6, 1.4)],
            [(12.6, -3.6, 3.0), (11.4, 4.0, 3.4), (-4.0, 5.6, 5.0), (-5.4, -5.2, 4.6)],
            [(10.4, -4.4, 1.2), (9.4, 4.6, 1.2), (-6.6, 4.0, 4.6), (-6.6, -4.0, 4.6)],
            [(5.0, -5.6, 1.2), (5.0, 5.6, 1.2), (-4.4, -5.6, 1.2), (-4.4, 5.6, 1.2)]][frame]
    curl = _mix(frame, [2.0, 3.0, -3.0, -1.6, 0.6, 1.6, 3.4])
    c.capsule([(x - long + 0.5, 0.0), (x - long - 3.6, curl * 0.5), (x - long - 6.8, curl)], 0.9, "pink", 1.3 if frame < 3 else 3.0)
    for px, py, lift in paws:
        c.capsule([(px * 0.5, py * 0.7), (px - 0.6 if px > 0 else px + 0.6, py)], 1.3, "fur", max(lift - 0.4, 1.2))
        c.ellipse(px, py, 1.5, 1.2, "pink", lift + 0.3)
    c.ellipse(x, 0.0, long, wide, "fur", high)
    mouse_head(c, head, 0.0, turn, head_high)


def mouse_dive(c, frame):
    """Shot through an opening: 0 one long stretch from paws to tail, 1 its fore paws
    coming down to run on."""
    long, high, fore, down = [(9.4, 6.6, 15.0, 5.8), (8.8, 5.6, 13.0, 2.6)][frame]
    c.capsule([(-long + 0.5, 0.0), (-long - 9.0, 0.0)], 0.9, "pink", 4.6)
    for side in (-1, 1):
        c.capsule([(6.0, side * 3.0), (fore - 1.0, side * (2.4 + frame))], 1.1, "fur", down)
        c.ellipse(fore, side * (2.4 + frame), 1.6, 1.1, "pink", down + 0.4)
        c.capsule([(-5.0, side * 2.4), (-long - 2.6, side * 2.6)], 1.2, "fur", 4.0)
        c.ellipse(-long - 3.4, side * 2.6, 1.6, 1.1, "pink", 4.4)
    c.ellipse(0.0, 0.0, long, 3.9, "fur", high)
    mouse_head(c, long - 0.6, 0.0, 0.0, high - 0.6)


def mouse_fall(c, frame):
    """Falling, belly down: all four limbs flung out and paddling, its tail whipping."""
    kick = [0.0, 1.0, 0.0, -1.0][frame]
    for side in (-1, 1):
        fore, hind = (8.6 + side * kick * 1.8, side * (9.0 - abs(kick))), (-8.8 + side * kick * 2.0, side * (8.4 + abs(kick) * 0.8))
        c.capsule([(4.0, side * 3.4), (fore[0] - 0.8, fore[1] - side)], 1.2, "fur", 5.0)
        c.ellipse(fore[0], fore[1], 1.7, 1.4, "pink", 5.6)
        c.capsule([(-4.0, side * 3.4), (hind[0] + 0.8, hind[1] - side)], 1.4, "fur", 5.0)
        c.ellipse(hind[0], hind[1], 1.8, 1.4, "pink", 5.6)
    kit.mouse_figure(c, (7.0, 4.6), (7.4, kick * 0.8), 5.6, [], [(-11.0, 3.0 * kick + 1.0), (-14.0, -3.4 * kick), (-16.5, -1.0 - 2.0 * kick)])


def mouse_door(c, frame, tail=((-9.0, 2.0), (-12.0, 0.8))):
    """At a pair of doors: 0 paws out, 1 on the handles, 2 to 5 pulling them apart until
    the arms are wide. Backward it pushes them shut."""
    out = _mix(frame, [8.4, 11.0, 10.4, 9.0, 7.4, 6.0])
    apart = _mix(frame, [1.6, 1.8, 3.6, 5.8, 7.6, 8.8])
    lean = _mix(frame, [0.0, 1.2, 0.4, -0.6, -1.0, -0.6])
    for side in (-1, 1):
        c.capsule([(2.6 + lean, side * 3.4), (out - 1.0, side * apart)], 1.2, "fur", 5.6)
        c.ellipse(out, side * apart, 1.5, 1.3, "pink", 6.4)
    kit.mouse_figure(c, (6.0, 4.8), (6.4 + lean, 0.0), 5.0, [(-3.8, -4.4, 1.2), (-3.8, 4.4, 1.2)],
                     list(tail), lean * 0.5)


def mouse_lever(c, frame):
    """Hanging on the gate's lever, pulling it down with its whole weight."""
    strain = _mix(frame, [0.0, 0.8, 1.4, 0.7])
    for side in (-1, 1):
        c.capsule([(3.0 - strain, side * 3.2), (9.6, side * 1.2)], 1.2, "fur", 5.8)
        c.ellipse(10.4, side * 1.3, 1.5, 1.3, "pink", 6.6)
    kit.mouse_figure(c, (6.2, 4.6), (6.2 - strain, 0.0), 4.8, [(-5.2 - strain, -5.0, 1.2), (-2.6, 5.0, 1.2)],
                     [(-9.6, -strain * 1.6), (-13.0, strain * 1.6)], -strain * 0.8)


def mouse_pulled(c, frame):
    """Dragged by the scruff: limbs trailing and kicking, frame 0 cowering."""
    if frame == 0:
        return kit.mouse_figure(c, (5.6, 5.6), (3.8, 0.0), 3.4, [(5.6, -2.4, 3.8), (5.6, 2.4, 3.8)], [(-6.0, 4.0), (-2.0, 7.0)])
    kick = [0.0, 1.0, -1.0, 0.6][frame]
    kit.mouse_figure(c, (7.8, 4.2), (7.4, kick * 0.8), 5.2, [(3.2, -5.6 - kick, 2.4), (3.2, 5.6 - kick, 2.4),
                     (-6.4 - kick * 1.6, -4.8, 1.8), (-6.4 + kick * 1.6, 4.8, 1.8)], [(-11.0, kick * 2.0), (-14.5, -kick * 1.6)])


# On the hook, seen from above: ahead (x) is the post. The mouse hangs upright with its back to
# it, so on top are the shoulders with the hook between them and the head, sunk forward (away
# from the post). The rest is below: smaller, darker, and mostly hidden until it swings out.
HOOK_AT = (4.6, 0.0)


def hung(c, hips, head, paws, blood, kick=0.0, tail=0.0, feet=0.0, grip=False):
    """`hips`: how far (x, y) the lower body has swung out from under the shoulders. `head`:
    (how far it is turned to a side, radians, and how much it is lifted, 0 to 1). `paws`: the
    fore paws, [(x, y)] left and right. `blood`: 0 to 3. `kick`: one hind leg ahead, the other
    back. `tail`: how far its end swings. `feet`: how far the hind legs are spread. `grip`: the
    fore paws are up, over the shoulders."""
    hx, hy = hips
    # Lowest first: the tail, the hind legs, the hips.
    c.capsule([(3.4 + hx, 2.0 + hy), (4.4 + hx * 1.3, 6.6 + hy * 1.4), (1.6 + hx * 1.5, 9.8 + hy * 1.5 + tail * 0.5), (-1.8 + hx * 1.6 + tail, 11.0 + hy * 1.6)], 0.9, "pink", 1.2)
    for side in (-1, 1):
        foot = (3.4 + hx * 1.5 + side * kick, side * (5.6 + feet) + hy * 1.5)
        c.capsule([(2.0 + hx, side * 2.6 + hy), foot], 1.4, "fur_dark", 1.8)
        c.ellipse(foot[0] - 0.8, foot[1] + side * 0.4, 1.4, 1.2, "pink", 2.0)
    c.ellipse(2.0 + hx, hy, 4.9, 5.0, "fur_dark", 3.2)
    c.ellipse(1.8 + hx * 0.55, hy * 0.55, 4.6, 4.8, "fur_dark", 4.2)
    # The fore legs, hanging from the shoulders. (A dark rim tells what is above from what is below.)
    for side, paw in zip((-1, 1), paws):
        c.capsule([(1.4, side * 3.4), paw], 1.2, "fur" if grip else "fur_dark", 11.4 if grip else 4.8)
        c.ellipse(*paw, 1.5, 1.3, "pink", 13.0 if grip else 5.0)
    c.ellipse(1.8, 0.0, 4.4, 4.7, "fur", 6.4)
    # The head: the nape and the ears, and the face only as far as it is lifted.
    turn, lift = head
    neck = (-2.6, 0.0)

    def at(ahead, aside):
        way = math.pi + turn
        return (neck[0] + ahead * math.cos(way) - aside * math.sin(way), neck[1] + ahead * math.sin(way) + aside * math.cos(way))
    body = c.height > 0.0
    c.ellipse(*at(2.2, 0.0), 4.4, 4.3, "void", 6.9, False)
    for side in (-1, 1):
        c.ellipse(*at(1.2, side * 4.2), 3.3, 3.1, "void", 7.0, False)
    c.height[~body] = 0.0  # (the rim only where the head is over the body)
    c.ellipse(*at(2.6, 0.0), 3.7, 3.5, "fur", 8.6)
    c.ellipse(*at(4.6 + lift * 1.6, 0.0), 2.2, 2.2, "fur", 8.0)
    c.ellipse(*at(6.4 + lift * 2.0, 0.0), 1.2, 1.1, "pink", 6.8)
    for side in (-1, 1):
        c.ellipse(*at(1.2, side * 4.2), 2.6, 2.5, "fur", 9.0)
        c.ellipse(*at(1.4, side * 4.3), 1.7, 1.7, "pink", 9.4, False)
        if lift > 0.3:
            c.ellipse(*at(4.6, side * 1.7), 1.0, 1.0, "eye", 9.6)
    if blood:
        c.ellipse(3.4, 0.0, 1.6 + blood * 0.3, 1.8 + blood * 0.35, "blood", 7.0)
        c.capsule([(3.4, 1.0), (1.6, 3.0), (0.4, 4.6)], 0.5 + blood * 0.2, "blood", 6.9)
    if blood > 1:
        c.capsule([(3.0, -1.2), (0.6, -2.4), (-0.6, -4.0)], 0.9, "blood", 6.9)
        c.ellipse(4.6 + hx, -3.0 + hy, 1.7, 1.5, "blood", 4.6)
        c.ellipse(*paws[1], 1.2, 1.1, "blood", 5.4)
    if blood > 2:
        c.ellipse(*at(2.4, 1.2), 1.4, 1.2, "blood", 9.8)
        c.ellipse(4.0 + hx, 3.6 + hy, 1.7, 1.4, "blood", 4.6)
    # The hook: over from the post, into the back, and its tip out again.
    c.capsule([(11.0, 0.0), (7.6, 0.0), HOOK_AT], 1.5, "hook_steel", 12.0)
    c.capsule([HOOK_AT, (2.6, -1.4), (0.6, -0.4), (1.4, 2.0)], 1.2, "hook_blood", 11.0)


def mouse_hang(c, frame):
    """The first hook: still, it only breathes."""
    breath = math.sin(frame / 8.0 * math.tau)
    hung(c, (0.0, breath * 0.25), (0.12, 0.0), [(1.0, -6.6), (1.0, 6.6)], 1, 0.0, breath * 0.4)


def mouse_struggle(c, frame):
    """It holds on to the hook over its shoulders with both paws, pulls itself up (0 to 3),
    trembles there and sinks back, its hind legs kicking for a hold."""
    up = [0.0, 0.8, 1.6, 2.0, 1.8, 2.0, 1.2, 0.5][frame]
    shake = [0.0, 0.3, 0.0, 0.5, -0.5, 0.5, -0.3, 0.0][frame]
    paws = [(7.4 + up * 0.5, -1.5), (6.4 + up * 0.7, 1.6)]
    hung(c, (up * 0.5, shake), (shake * 0.3, 0.4 + up * 0.25), paws, 3, 1.5 * math.cos(frame / 8.0 * math.tau * 2.0), shake * 1.6, up * 0.5, True)


def mouse_hang_bad(c, frame):
    """The second hook, bloody: tired, breathing hard; now and then a leg kicks and a paw comes
    up for the hook, and sinks again."""
    heave = math.sin(frame / 6.0 * math.tau)
    kick = [0.0, 0.0, 0.0, 1.0, -0.6, 0.0, 0.0, 0.0, -1.0, 0.8, 0.0, 0.0][frame]
    reach = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.6, 1.4, 1.8, 1.2, 0.5, 0.0][frame]
    hung(c, (0.0, heave * 0.4), (0.2 - reach * 0.12, reach * 0.2), [(0.8, -6.6), (0.8 + reach * 1.8, 6.6 - reach * 0.4)], 3, kick, heave * 0.6, abs(kick) * 0.4)


def mouse_impaled(c, frame):
    """Hung up: 0 heaved over the hook, 1 it goes in, 2 every limb flies out, 3 to 5 the body
    drops below the shoulders and comes to rest."""
    hips, head, paws, blood, kick, tail, feet = [
        ((3.6, 0.0), (0.0, 0.9), [(-1.0, -6.4), (-1.0, 6.4)], 2, 0.0, 0.0, 0.0),
        ((3.0, 0.8), (0.3, 1.0), [(0.0, -7.4), (0.0, 7.4)], 2, 1.4, -1.0, 1.0),
        ((1.6, 0.0), (-0.2, 1.0), [(0.4, -9.0), (0.4, 9.0)], 2, 0.0, 1.0, 3.2),
        ((0.6, 2.0), (0.35, 0.6), [(-0.6, -7.6), (0.2, 7.2)], 2, 1.4, 2.0, 1.4),
        ((0.2, -1.4), (-0.2, 0.3), [(-1.0, -6.4), (-1.0, 6.6)], 2, -0.8, -1.0, 0.4),
        ((0.0, 0.5), (0.15, 0.0), [(1.0, -6.6), (1.0, 6.6)], 2, 0.0, 0.4, 0.0)][frame]
    hung(c, hips, head, paws, blood, kick, tail, feet)


def mouse_hook_death(c, frame):
    """The third hook: 0 to 4 spasms, 5 to 7 one paw reaches out for somebody, 8 to 11 it
    falls and the head sinks for good."""
    if frame < 5:
        way = 1 if frame % 2 else -1
        wide = 1.0 - frame * 0.14
        hung(c, (0.6 * wide, way * 1.7 * wide), (way * 0.35, 1.0 - frame * 0.08), [(0.2, -6.0 - 2.8 * wide), (0.2, 6.0 + 2.8 * wide)],
             3, way * 1.6 * wide, way * -1.6, 2.4 * wide)
        return
    reach = [0.5, 1.0, 1.1, 0.7, 0.3, 0.0, 0.0][frame - 5]
    sink = [0.0, 0.0, 0.2, 0.5, 0.9, 1.0, 1.0][frame - 5]
    hung(c, (0.0, [0.5, 0.3, 0.3, 0.1, -0.3, -0.1, 0.0][frame - 5]), (-0.2 + sink * 0.75, 0.8 - sink * 0.8),
         [(0.6, -6.6), (0.6 - reach * 6.0, 6.6 + reach * 4.0)], 3, 0.0, 0.0, 0.0)


def mouse_hook_dead(c, frame):
    """What is left there: nothing holds it any more. The head hangs right down to one side, the
    fore legs dangle past it, the hind ones apart; soaked in its blood. It turns ever so little."""
    turn = [0.0, 0.2, 0.0, -0.2][frame]
    c.ellipse(-0.4, 0.4, 4.0, 3.2, "blood", 6.8)
    c.capsule([(3.0, -2.0), (0.4, -4.2), (-2.6, -5.4)], 1.0, "blood", 6.9)
    c.capsule([(3.2, 1.4), (4.6, 4.2)], 1.1, "blood", 6.9)
    hung(c, (0.8, -1.3 + turn), (0.8 + turn * 0.2, 0.0), [(-3.4, -6.2), (-5.8 + turn, -2.6)], 3, 1.8, -1.6, 1.6)


def _cat_arms(c, points, high):
    for side in (-1, 1):
        x, y = points[side]
        c.capsule([(5.4, side * 3.6), (x - 1.2, y)], 1.7, "cat", high)
        c.ellipse(x, y, 2.1, 1.9, "cat", high + 0.8)
        for toe in (-0.9, 0.9):
            c.ellipse(x + 1.4, y + toe, 0.8, 0.7, "pink", high + 1.0)


HIND = [(-6.0, -6.4, 1.6), (-6.0, 6.4, 1.6)]


def cat_door(c, frame):
    """At a locker: 0 paws out, 1 on the handles, 2 to 5 tearing the doors apart, 6 its
    head inside looking left, 7 right."""
    if frame >= 6:
        side = -1 if frame == 6 else 1
        _cat_arms(c, {-1: (10.0, -8.6), 1: (10.0, 8.6)}, 6.4)
        return kit.cat_figure(c, (10.4, 5.6), (12.0, side * 2.6), 6.4, HIND, frame * 0.5, 0.8)
    out = _mix(frame, [11.0, 15.0, 14.4, 12.8, 11.0, 9.6])
    apart = _mix(frame, [2.6, 2.4, 4.6, 7.2, 9.4, 10.6])
    lean = _mix(frame, [0.0, 1.4, 0.4, -0.8, -1.4, -0.8])
    _cat_arms(c, {-1: (out, -apart), 1: (out, apart)}, 6.6)
    kit.cat_figure(c, (10.0, 5.8), (9.2 + lean, 0.0), 7.0, HIND, frame * 0.4, lean * 0.6)


def cat_grab(c, frame):
    """0 reaching out, 1 its paws close on the mouse, 2 and 3 hauling back, 4 heaving it
    up, 5 and 6 swinging it over the shoulder (its right), 7 patting it there."""
    paws = [{-1: (15.0, -4.6), 1: (15.0, 4.6)}, {-1: (16.6, -2.0), 1: (16.6, 2.0)},
            {-1: (14.6, -2.0), 1: (14.6, 2.0)}, {-1: (12.6, -2.2), 1: (12.6, 2.2)},
            {-1: (11.0, -1.0), 1: (11.0, 3.6)}, {-1: (8.6, 2.6), 1: (7.0, 7.0)},
            {-1: (6.6, 4.4), 1: (3.0, 8.0)}, {-1: (7.6, -6.2), 1: (1.4, 7.4)}][frame]
    head = [(10.2, 0.0), (11.0, 0.0), (8.6, 0.0), (7.6, 0.0), (7.6, -0.8), (8.0, -2.0), (8.8, -2.4), (9.6, -1.6)][frame]
    back = [0.6, 1.4, -0.8, -1.6, -1.2, -0.6, 0.0, 0.0][frame]
    body = [(10.4, 5.6), (10.8, 5.4), (9.4, 6.0), (8.8, 6.4), (9.0, 6.2), (9.6, 6.0), (10.0, 5.8), (10.0, 5.8)][frame]
    high = [4.4, 4.4, 5.6, 6.4, 8.4, 9.0, 9.0, 7.6][frame]
    _cat_arms(c, paws, high)
    kit.cat_figure(c, body, head, [5.2, 5.0, 6.4, 7.0, 7.6, 7.4, 7.0, 7.0][frame], HIND, frame * 0.5, back)


def _claws(c, x, y, high, toward=1.0):
    for toe in (-1.4, 0.0, 1.4):
        c.capsule([(x + 1.6, y + toe), (x + 3.4, y + toe * 1.3 - toward * 0.6)], 0.4, "whisker", high)


def cat_over(c, frame):
    """Over a window or a pallet: 0 gathering itself, 1 its paws up on the ledge, 2 the
    spring, 3 perched on it with all four together, 4 a look down, 5 pouring over the edge,
    6 down on its fore paws, 7 the rest of it."""
    body = [(8.6, 6.4), (10.2, 5.6), (11.8, 5.0), (7.4, 6.2), (7.8, 6.0), (11.8, 5.0), (9.6, 5.6), (8.8, 6.6)][frame]
    head = [(7.8, 0.0), (10.6, 0.0), (12.2, 0.0), (7.2, 0.0), (9.0, -1.4), (12.6, 0.0), (9.0, 0.0), (8.2, 0.0)][frame]
    high = [4.4, 6.4, 8.6, 9.4, 8.8, 7.0, 5.2, 4.2][frame]
    fore = [(6.8, 5.2, 1.6), (14.6, 3.6, 5.0), (16.6, 3.2, 6.4), (6.6, 4.4, 8.6), (9.4, 4.0, 8.0), (17.0, 2.8, 4.0), (11.0, 5.6, 1.6), (6.4, 7.0, 1.6)][frame]
    hind = [(-5.0, 6.4, 1.6), (-6.4, 6.0, 1.6), (-10.6, 3.6, 5.0), (-3.4, 5.4, 8.6), (-3.8, 5.4, 8.6), (-8.0, 3.8, 8.0), (-10.0, 3.6, 6.0), (-6.0, 7.0, 1.6)][frame]
    lean = [-1.0, 0.4, 0.8, 0.0, 0.4, 0.8, 0.4, -0.4][frame]
    if frame in (1, 2, 5):
        _cat_arms(c, {-1: (fore[0], -fore[1]), 1: (fore[0], fore[1])}, fore[2])
        paws = []
    else:
        paws = [(fore[0], -fore[1], fore[2]), (fore[0], fore[1], fore[2])]
    kit.cat_figure(c, body, head, high, paws + [(hind[0], -hind[1], hind[2]), (hind[0], hind[1], hind[2])], frame * 0.9, lean,
                   0.0, 0.8 if frame in (0, 2, 5) else 0.0)


def cat_fall(c, frame):
    """Falling: legs spread wide, feeling for the ground."""
    kick = [0.0, 1.0, 0.0, -1.0][frame]
    _cat_arms(c, {-1: (12.6 - kick * 1.8, -9.6), 1: (12.6 + kick * 1.8, 9.6)}, 6.0)
    for side in (-1, 1):
        x, y = -11.6 + side * kick * 1.8, side * 9.4
        c.capsule([(-5.4, side * 4.0), (x + 1.0, y - side)], 1.8, "cat", 5.6)
        c.ellipse(x, y, 2.3, 1.9, "cat", 6.4)
    kit.cat_figure(c, (9.6, 5.6), (10.0, kick * 0.6), 7.0, [], frame * 1.6, 0.0, 0.0, 0.8)


def cat_strike(c, frame):
    """A swing with its right paw: 0 drawn back, 1 up beside it, 2 coming round, 3 across,
    4 past, 5 back on its feet. A lunge: 6 flung out with both paws, 7 they close."""
    if frame >= 6:
        wide, out = (4.4, 17.4) if frame == 6 else (1.6, 16.0)
        _cat_arms(c, {-1: (out, -wide), 1: (out, wide)}, 7.6)
        for side in (-1, 1):
            _claws(c, out, side * wide, 8.6, side)
        return kit.cat_figure(c, (12.8, 4.8), (12.6, 0.0), 6.8, [(-11.6, -4.0, 2.4), (-11.6, 4.0, 2.4)], frame * 0.7, 0.8, 0.0, 1.2)
    paw = [(0.6, 10.6), (7.4, 12.0), (14.6, 7.4), (17.0, 0.6), (14.0, -6.6), (9.0, -2.0)][frame]
    elbow = [(3.6, 7.4), (6.4, 7.4), (9.6, 5.4), (10.0, 1.6), (9.4, -1.6), (6.6, 2.0)][frame]
    lean = [-1.8, -0.8, 0.8, 1.8, 1.2, 0.2][frame]
    turn = [1.8, 1.4, 0.4, -0.8, -1.6, -0.4][frame]
    high = [8.0, 9.0, 8.4, 7.6, 6.8, 4.0][frame]
    c.capsule([(4.6, 3.8), elbow, paw], 1.8, "cat", high)
    c.ellipse(paw[0], paw[1], 2.5, 2.3, "cat", high + 0.8)
    for toe in (-1.1, 0.0, 1.1):
        c.ellipse(paw[0] + 1.5, paw[1] + toe, 0.7, 0.6, "pink", high + 1.0)
    if 0 < frame < 5:
        _claws(c, paw[0], paw[1], high + 1.0, 1.0)
    kit.cat_figure(c, (10.2, 5.8), (9.8 + lean, turn), 6.6, HIND + [(7.2, -6.4, 1.6)], frame * 0.6, lean, 0.0, 1.0)


def cat_dazed(c, frame):
    """Hit on the head: 0 thrown back, 1 down on its haunches, 2 to 5 its head going
    round, 6 and 7 shaking it off."""
    if frame == 0:
        return kit.cat_figure(c, (8.6, 6.4), (6.0, 1.0), 6.4, [(6.8, -7.0, 5.6), (6.8, 7.0, 5.6), (-6.4, -7.4, 1.6), (-6.4, 7.4, 1.6)], 2.0, -3.0, 0.0, 1.8)
    spread = [(5.0, -7.2, 1.6), (4.6, 7.2, 1.6), (-5.0, -8.0, 1.6), (-5.0, 8.0, 1.6)]
    if frame == 1:
        return kit.cat_figure(c, (8.0, 7.0), (6.4, -1.0), 4.4, spread, 1.0, -2.0, 0.0, 1.6)
    if frame >= 6:
        side = -1 if frame == 6 else 1
        return kit.cat_figure(c, (9.0, 6.4), (8.4, side * 3.0), 5.4, spread, frame * 1.4, -0.6, side * -0.5, 0.4)
    angle = (frame - 2) * math.pi / 2.0
    kit.cat_figure(c, (8.2, 7.0), (7.0 + 1.6 * math.cos(angle), 2.8 * math.sin(angle)), 4.2, spread, frame * 0.8, -1.6, 0.8 * math.sin(angle), 1.4)


def cat_licking(c, frame):
    """Only its head, around the middle like cat_head: 0 the paw coming up, 1 to 4 licked,
    5 going down again."""
    x, y = [(3.0, 5.6), (6.6, 2.4), (6.8, 1.0), (7.0, -0.4), (6.8, 1.0), (3.0, 5.6)][frame]
    c.capsule([(-4.0, 5.4), (0.6, 6.6), (x, y)], 1.7, "cat", 6.0)
    c.ellipse(x, y, 2.4, 2.2, "cat", 6.8)
    for toe in (-1.0, 0.2, 1.4):
        c.ellipse(x - 1.2, y + toe, 0.7, 0.6, "pink", 7.6)
    if 1 <= frame <= 4:
        c.capsule([(3.6, 0.4), (5.4, 0.4 + (y - 1.0) * 0.4)], 0.9, "pink", 8.2)
    nod = [0.0, 0.6, 0.2, -0.4, 0.2, 0.0][frame]
    kit.cat_head(c, 0.0, nod, 7.0, 0.3)


POSES = {  # name: (drawing(canvas, frame), frames, side)
    "mouse_door": (mouse_door, 6, 32),
    "mouse_inside": (mouse_inside, 6, 32),
    "mouse_peek": (mouse_peek, 4, 44),
    "mouse_over": (mouse_over, 7, 40),
    "mouse_dive": (mouse_dive, 2, 44),
    "mouse_fall": (mouse_fall, 4, 44),
    "mouse_lever": (mouse_lever, 4, 32),
    "mouse_pulled": (mouse_pulled, 4, 32),
    "mouse_hang": (mouse_hang, 8, 44),
    "mouse_struggle": (mouse_struggle, 8, 44),
    "mouse_hang_bad": (mouse_hang_bad, 12, 44),
    "mouse_impaled": (mouse_impaled, 6, 44),
    "mouse_hook_death": (mouse_hook_death, 12, 44),
    "mouse_hook_dead": (mouse_hook_dead, 4, 44),
    "cat_door": (cat_door, 8, 48),
    "cat_grab": (cat_grab, 8, 48),
    "cat_over": (cat_over, 8, 48),
    "cat_fall": (cat_fall, 4, 48),
    "cat_strike": (cat_strike, 8, 48),
    "cat_dazed": (cat_dazed, 8, 48),
    "cat_licking": (cat_licking, 6, 48),
}


def pose_sheet(draw, frames, side):
    sheet = Image.new("RGBA", (side * frames, side * 8))
    for row in range(8):
        for frame in range(frames):
            c = kit.Canvas((side, side), angle=row * math.pi / 4.0)
            draw(c, frame)
            sheet.paste(Image.fromarray(c.render()), (frame * side, row * side))
    return sheet


def main(preview=None):
    os.makedirs(os.path.join(kit.OUT, "motion"), exist_ok=True)
    made = {}
    for name, (draw, stages, side) in PARTS.items():
        made[name] = part_sheet(draw, stages, side)
        made[name].save(os.path.join(kit.OUT, "motion", name + ".png"))
    for name, (draw, frames, side) in POSES.items():
        made[name] = pose_sheet(draw, frames, side)
        made[name].save(os.path.join(kit.OUT, "characters", name + ".png"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        for name, sheet in made.items():
            kit._on_ground(sheet, 3 if sheet.height > 200 else 5).save(os.path.join(preview, "motion_%s.png" % name))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
