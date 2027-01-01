"""Generates the pixel-art sprites in assets/sprites/ (a first pass, seen from above).

Pure Python + Pillow + numpy, deterministic: running it again gives the same files.
    python tools/make_sprites.py [--preview DIR]

Every sprite is described as a height map and a material map, built from simple
shapes in the sprite's own frame (facing "forward"); it is then turned for each
direction and shaded with one light for all of them (from the top left), with a
dark outline and a soft drop shadow, in a small fixed palette. So an object or a
character looks lit the same way whichever way it faces.

Objects: 4 directions (the side they face: south, west, north, east), 16 px per
map cell. Characters: 8 directions (east, south-east, south, south-west, west,
north-west, north, north-east: 45 degrees apart, clockwise on screen), with walk,
run, crouch and (mouse) crawl animations of 4 frames each.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")

# --- Palette: per material (shadow, base, light) --------------------------------
PALETTE = {
    "fur": ((74, 70, 72), (122, 116, 112), (168, 160, 150)),        # mouse
    "fur_dark": ((52, 48, 50), (84, 78, 80), (110, 104, 104)),
    "pink": ((150, 82, 96), (206, 126, 136), (236, 170, 172)),
    "eye": ((14, 12, 16), (24, 20, 26), (70, 70, 90)),
    "cat": ((42, 40, 52), (70, 66, 84), (112, 106, 130)),            # the cat: dark slate
    "cat_stripe": ((30, 28, 38), (46, 44, 58), (64, 60, 78)),
    "cat_eye": ((180, 150, 20), (240, 210, 60), (255, 240, 140)),
    "whisker": ((150, 150, 160), (190, 190, 200), (220, 220, 230)),
    "metal": ((66, 72, 80), (104, 112, 122), (150, 160, 170)),
    "metal_dark": ((40, 44, 50), (60, 66, 74), (86, 92, 100)),
    "rust": ((96, 52, 34), (138, 78, 48), (176, 112, 70)),
    "hazard": ((150, 120, 20), (220, 180, 40), (250, 220, 100)),
    "black": ((16, 16, 18), (28, 28, 32), (46, 46, 52)),
    "wood": ((92, 60, 34), (140, 96, 56), (184, 136, 86)),
    "wood_dark": ((66, 42, 24), (98, 66, 40), (128, 90, 56)),
    "red": ((120, 24, 24), (176, 40, 36), (220, 80, 70)),
    "paint": ((88, 32, 40), (140, 52, 60), (186, 90, 96)),            # car
    "locker": ((92, 56, 52), (128, 80, 72), (156, 108, 96)),          # faded red paint
    "locker_door": ((110, 70, 62), (150, 98, 86), (178, 130, 114)),
    "glass": ((50, 76, 96), (84, 120, 150), (150, 190, 214)),
    "light": ((200, 190, 120), (240, 232, 170), (255, 250, 220)),
    "tyre": ((16, 16, 18), (30, 30, 34), (50, 50, 56)),
    "brick": ((112, 58, 46), (150, 84, 66), (182, 112, 90)),
    "mortar": ((96, 86, 80), (130, 120, 110), (156, 146, 136)),
    "plaster": ((128, 118, 102), (168, 156, 136), (196, 186, 166)),
    "wood_light": ((150, 104, 56), (196, 146, 84), (228, 186, 120)),
    "white": ((150, 156, 164), (200, 206, 212), (236, 240, 244)),
    "leaf": ((34, 78, 40), (52, 112, 54), (84, 148, 74)),
    "leaf_dark": ((20, 54, 30), (32, 80, 42), (52, 108, 60)),
    "leaf_light": ((70, 120, 52), (104, 160, 72), (146, 196, 98)),
    "fabric": ((30, 76, 66), (46, 108, 92), (76, 144, 124)),
    "blood": ((74, 4, 10), (122, 12, 18), (182, 36, 38)),
    "rust": ((52, 34, 28), (84, 56, 44), (116, 82, 64)),
    "wool": ((70, 42, 98), (112, 72, 150), (158, 116, 194)),           # the soft sock
    "straw": ((126, 96, 40), (184, 148, 66), (226, 196, 108)),
    "cloth": ((190, 190, 194), (228, 228, 230), (250, 250, 250)),   # washing: tinted in the game
    "water": ((28, 60, 120), (44, 88, 160), (96, 150, 210)),
    "stone": ((70, 72, 78), (104, 106, 114), (140, 142, 150)),
    "stone_light": ((86, 88, 92), (124, 126, 130), (160, 162, 166)),
    "step": ((150, 150, 150), (196, 196, 196), (226, 226, 226)),      # stairs: tinted in the game
    "step_edge": ((120, 120, 120), (160, 160, 160), (190, 190, 190)),
    "void": ((10, 12, 12), (18, 20, 20), (28, 32, 30)),
    "exit": ((40, 110, 60), (60, 160, 90), (110, 210, 140)),
    "earth": ((62, 52, 40), (82, 70, 54), (104, 90, 70)),
    "bark": ((60, 40, 24), (86, 58, 34), (112, 80, 50)),
    # (the hooks: old timber, iron bands, steel, blood)
    "timber": ((38, 27, 22), (64, 46, 36), (94, 70, 54)),
    "timber_cut": ((66, 48, 36), (100, 76, 56), (132, 104, 78)),
    "band": ((34, 34, 38), (60, 58, 60), (112, 104, 100)),
    "hook_steel": ((72, 74, 84), (142, 146, 154), (226, 228, 226)),
    "hatch_deep": ((16, 46, 48), (22, 66, 66), (30, 88, 84)),               # (light from far below)
    "hatch_glow": ((62, 150, 138), (112, 214, 190), (190, 250, 228)),
    "hook_blood": ((92, 6, 12), (160, 16, 22), (232, 62, 56)),
}
OUTLINE = (12, 10, 14, 255)
SHADOW = (0, 0, 0, 80)
LIGHT = np.array([-0.55, -0.65, 0.95])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


# --- Rendering a height + material map ------------------------------------------

def shade(height, material):
    """RGBA image from a height map (0 = nothing) and a material map (names)."""
    h, w = height.shape
    gy, gx = np.gradient(height)
    normal = np.dstack([-gx, -gy, np.ones_like(height) * 1.4])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    lit = normal @ LIGHT
    image = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        for x in range(w):
            if height[y, x] <= 0:
                continue
            tones = PALETTE[material[y][x]]
            value = lit[y, x]
            tone = tones[0] if value < 0.62 else (tones[2] if value > 0.86 else tones[1])
            image[y, x] = (*tone, 255)
    return image


def finish(image):
    """Outline around the sprite and a soft shadow below it (down right)."""
    alpha = image[:, :, 3] > 0
    h, w = alpha.shape
    out = np.zeros_like(image)
    # Drop shadow.
    for y in range(h):
        for x in range(w):
            if alpha[y, x] and y + 2 < h and x + 1 < w:
                out[y + 2, x + 1] = SHADOW
    # Outline: empty pixels next to the sprite.
    for y in range(h):
        for x in range(w):
            if alpha[y, x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and alpha[ny, nx]:
                    out[y, x] = OUTLINE
                    break
    out[alpha] = image[alpha]
    return out


class Canvas:
    """A height map and a material map; shapes are painted in local coordinates
    (x forward, y to the right) turned by `angle` around the middle."""

    def __init__(self, size, angle=0.0):
        self.w, self.h = size
        self.height = np.zeros((self.h, self.w))
        self.material = [[None] * self.w for _ in range(self.h)]
        self.angle = angle

    def _local(self, x, y):
        cx, cy = x + 0.5 - self.w / 2.0, y + 0.5 - self.h / 2.0
        c, s = math.cos(-self.angle), math.sin(-self.angle)
        return cx * c - cy * s, cx * s + cy * c

    def shape(self, inside, material, top, dome=True):
        """Paints every pixel whose local point is inside (inside(lx, ly) -> 0..1
        depth, < 0 outside), raising it to `top` (domed by the depth if `dome`)."""
        for y in range(self.h):
            for x in range(self.w):
                lx, ly = self._local(x, y)
                depth = inside(lx, ly)
                if depth < 0:
                    continue
                value = top * (0.55 + 0.45 * math.sqrt(depth)) if dome else top
                if value >= self.height[y, x]:
                    self.height[y, x] = value
                    self.material[y][x] = material

    def ellipse(self, cx, cy, rx, ry, material, top, dome=True):
        def inside(lx, ly):
            d = ((lx - cx) / rx) ** 2 + ((ly - cy) / ry) ** 2
            return 1.0 - d if d <= 1.0 else -1.0
        self.shape(inside, material, top, dome)

    def capsule(self, points, radius, material, top):
        """A thick line through `points` (a tail, whiskers)."""
        def inside(lx, ly):
            best = 1e9
            for (ax, ay), (bx, by) in zip(points, points[1:]):
                dx, dy = bx - ax, by - ay
                t = max(0.0, min(1.0, ((lx - ax) * dx + (ly - ay) * dy) / (dx * dx + dy * dy + 1e-9)))
                best = min(best, math.hypot(lx - ax - dx * t, ly - ay - dy * t))
            return 1.0 - best / radius if best <= radius else -1.0
        self.shape(inside, material, top)

    def triangle(self, a, b, c, material, top):
        def inside(lx, ly):
            def side(p, q):
                return (q[0] - p[0]) * (ly - p[1]) - (q[1] - p[1]) * (lx - p[0])
            s1, s2, s3 = side(a, b), side(b, c), side(c, a)
            ok = (s1 >= 0 and s2 >= 0 and s3 >= 0) or (s1 <= 0 and s2 <= 0 and s3 <= 0)
            return 0.6 if ok else -1.0
        self.shape(inside, material, top)

    def box(self, x0, y0, x1, y1, material, top, dome=False):
        def inside(lx, ly):
            if x0 <= lx <= x1 and y0 <= ly <= y1:
                edge = min(lx - x0, x1 - lx, ly - y0, y1 - ly)
                return min(1.0, edge / 2.0 + 0.2)
            return -1.0
        self.shape(inside, material, top, dome)

    def render(self):
        return finish(shade(self.height, self.material))


# --- Characters ---------------------------------------------------------------------

DIRECTIONS = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
FRAMES = 4


def legs(c, phase, stride, spread, front_x, back_x, size, material, lift=1.4):
    """Four paws: diagonal pairs swing together (a trot)."""
    swing = math.sin(phase) * stride
    for x, y, sign in ((front_x, -spread, 1), (front_x, spread, -1), (back_x, -spread, -1), (back_x, spread, 1)):
        c.ellipse(x + swing * sign, y, size[0], size[1], material, lift)


def mouse_figure(c, body, head, height, paws, tail, x=0.0, y=0.0):
    """A mouse in any pose: `body` (long, wide) around (x, y), its head at `head`, `paws`
    [(x, y, how high)], `tail` the points it goes through from the body's end."""
    for px, py, lift in paws:
        c.ellipse(px, py, 1.6, 1.2, "pink", lift)
    c.capsule([(x - body[0] + 0.5, y)] + tail, 0.9, "pink", 1.3)
    c.ellipse(x, y, body[0], body[1], "fur", height)
    hx, hy = head
    c.ellipse(hx, hy, 4.0, 3.4, "fur", height - 0.3)
    for side in (-1, 1):
        c.ellipse(hx - 1.6, hy + side * 3.6, 2.6, 2.2, "fur", height + 0.3)
        c.ellipse(hx - 1.4, hy + side * 3.8, 1.6, 1.3, "pink", height + 0.6)
        c.ellipse(hx + 1.8, hy + side * 1.7, 1.05, 1.0, "eye", height + 0.4)
    c.ellipse(hx + 4.0, hy, 1.2, 1.1, "pink", height - 0.8)


MOUSE_POSES = ("heal", "self_heal", "search", "unhook", "climb", "vault_slow", "stagger", "carried")


def mouse_pose(c, animation, frame):
    """What a mouse does with its paws. heal: sitting, pressing a bandage on in front.
    self_heal: winding one around itself. search: digging in a chest, head down.
    unhook: reaching up with both paws. climb: squeezing in or out of a locker. vault_slow: clambering over.
    stagger: legs apart, swaying after a fall. carried: kicking on the cat's shoulder."""
    swing = math.sin(frame / FRAMES * math.tau)
    sit = [(-4.2, -4.8, 1.2), (-4.2, 4.8, 1.2)]
    curl = [(-9.0, 2.5), (-12.0, 1.5)]
    if animation == "heal":
        press = [0.0, 1.2, 1.8, 0.8][frame]
        c.box(8.6 + press, -2.2, 10.8 + press, 2.2, "white", 3.2)
        mouse_figure(c, (6.4, 5.6), (4.8, 0.0), 3.6, sit + [(8.4 + press, -2.6, 4.2), (8.4 + press, 2.6, 4.2)], curl)
    elif animation == "self_heal":
        mouse_figure(c, (6.4, 5.8), (4.4, 2.0), 3.6, sit + [(2.6 + swing * 1.4, 6.6, 4.6), (4.6 - swing * 1.4, -5.6, 3.2)], [(-9.0, -2.5), (-12.0, -1.5)])
        c.box(-2.6, -5.2, -2.6 + 1.4 + frame, 5.2, "white", 4.4)              # more of it every time
    elif animation == "search":
        mouse_figure(c, (7.4, 5.0), (7.4 + swing * 0.8, 0.0), 3.8, [(-5.0, -4.6, 1.2), (-5.0, 4.6, 1.2),
                     (10.6 + swing * 2.0, -2.8, 4.4), (10.6 - swing * 2.0, 2.8, 4.4)], [(-10.0, swing), (-14.0, -swing)])
    elif animation == "unhook":
        up = [0.0, 1.4, 2.2, 1.0][frame]
        for side in (-1, 1):
            c.capsule([(3.0, side * 3.4), (9.0 + up, side * 2.6)], 1.2, "fur", 6.6)
            c.ellipse(10.0 + up, side * 2.4, 1.5, 1.3, "pink", 7.4)
        mouse_figure(c, (5.6, 5.0), (3.6 + up * 0.4, 0.0), 6.0, [(-3.6, -4.2, 1.2), (-3.6, 4.2, 1.2)], curl)
    elif animation == "climb":
        thin = [4.8, 3.8, 3.2, 4.0][frame]
        on = [0.0, 1.0, 2.2, 1.4][frame]
        mouse_figure(c, (7.6, thin), (6.8 + on, 0.0), 4.4, [(9.6 + on, -2.0, 4.0), (6.6 + on, 4.0, 1.4), (-5.0, -thin, 1.2), (-6.6 + on, thin, 1.2)],
                     [(-11.0, 0.8), (-14.0, -0.6)])
    elif animation == "vault_slow":
        x, long, high = [(-1.5, 6.4, 4.2), (0.0, 7.4, 6.2), (0.8, 7.8, 6.0), (0.4, 6.8, 4.0)][frame]
        fore = [(8.4, 5.2), (9.4, 4.4), (8.4, 2.0), (6.4, 1.2)][frame]
        hind = [(-6.5, 1.2), (-5.8, 1.4), (-3.4, 4.0), (-1.6, 3.4)][frame]     # (pulled up and over last)
        mouse_figure(c, (long, 4.8), (long + x - 0.6, 0.0), high, [(fore[0], -3.0, fore[1]), (fore[0] - 1.0, 3.0, fore[1]),
                     (hind[0], -5.0, hind[1]), (hind[0] - 1.4, 5.0, hind[1])], [(-long - 4.0, 1.2), (-long - 7.0, 0.0)], x)
    elif animation == "stagger":
        mouse_figure(c, (6.8, 5.2), (5.8, swing * 2.2), 3.0, [(4.6, -6.4, 1.2), (4.6, 6.4, 1.2), (-5.0, -6.0, 1.2), (-5.0, 6.0, 1.2)],
                     [(-10.0, -swing * 2.0), (-13.5, swing * 2.0)], 0.0, swing * 0.9)
    else:  # carried
        mouse_figure(c, (7.0, 4.2), (6.4, -swing * 1.2), 5.0, [(3.6 + swing * 2.0, -5.0, 2.4), (3.6 - swing * 2.0, 5.0, 2.4),
                     (-5.0 - swing * 2.2, -4.8, 2.0), (-5.0 + swing * 2.2, 4.8, 2.0)], [(-10.0, swing * 1.6), (-14.0, -swing * 1.6)])


def mouse(c, animation, frame):
    if animation in MOUSE_POSES:
        return mouse_pose(c, animation, frame)
    phase = frame / FRAMES * math.tau
    tail_sway = math.sin(phase) * 1.6
    if animation in ("vault", "work", "push"):
        return mouse_action(c, animation, frame)
    if animation == "walk":
        body, head_x, height, stride, spread, ears = (7.0, 5.0), 7.0, 5.0, 1.6, 4.2, 0.0
    elif animation == "run":
        body, head_x, height, stride, spread, ears = (8.0, 4.4), 8.0, 5.0, 3.0, 4.0, -1.0
    elif animation == "crouch":
        body, head_x, height, stride, spread, ears = (6.4, 5.8), 5.8, 3.2, 0.9, 4.8, 0.5
    else:  # crawl: flat, paws splayed, dragging itself on
        body, head_x, height, stride, spread, ears = (7.6, 5.2), 7.2, 2.2, 2.2, 6.0, 0.8
        tail_sway *= 0.4
    bob = math.sin(phase * 2) * (0.5 if animation == "run" else 0.0)
    legs(c, phase, stride, spread + 1.2, 3.6, -4.2, (1.6, 1.2), "pink", 1.2)
    tail = [(-body[0] + 0.5, 0.0)]
    for k in range(1, 6):
        t = k / 5.0
        tail.append((-body[0] - t * 8.0, tail_sway * math.sin(t * 2.4)))
    c.capsule(tail, 0.9, "pink", 1.3)
    c.ellipse(bob, 0.0, body[0], body[1], "fur", height)
    c.ellipse(head_x, 0.0, 4.0, 3.4, "fur", height - 0.3)
    for side in (-1, 1):
        c.ellipse(head_x - 1.6 + ears, side * 3.6, 2.6, 2.2, "fur", height + 0.3)   # ear: fur round ...
        c.ellipse(head_x - 1.4 + ears, side * 3.8, 1.6, 1.3, "pink", height + 0.6)  # ... pink inside
        c.ellipse(head_x + 1.8, side * 1.7, 1.05, 1.0, "eye", height + 0.4)
    c.ellipse(head_x + 4.0, 0.0, 1.2, 1.1, "pink", height - 0.8)


def mouse_action(c, animation, frame):
    """Vault: crouch, leap (stretched, paws out), fly, land. Work: sitting, the
    fore paws busy in front. Push: a shove forward and back."""
    t = frame / FRAMES
    if animation == "vault":
        stretch, lift, reach = [(0.85, 3.2, 0.5), (1.25, 6.5, 2.6), (1.2, 7.0, 2.4), (0.95, 4.0, 1.0)][frame]
        body = (7.0 * stretch, 4.4)
        legs(c, 0.0, 0.0, 4.6, 3.6 + reach, -4.2 - reach, (1.6, 1.2), "pink", 1.2)
        tail = [(-body[0] + 0.5, 0.0)] + [(-body[0] - k * 1.7, math.sin(k * 0.8) * 0.8) for k in range(1, 6)]
        c.capsule(tail, 0.9, "pink", 1.3)
        c.ellipse(0, 0, body[0], body[1], "fur", lift)
        head_x, height = body[0] + 0.4, lift
    elif animation == "work":
        body = (6.4, 5.6)
        for side, swing in ((-1, math.sin(t * math.tau)), (1, -math.sin(t * math.tau))):
            c.ellipse(6.8 + swing * 1.6, side * 2.2, 1.4, 1.1, "pink", 3.6)   # busy fore paws
        c.ellipse(-4.2, -4.6, 1.6, 1.2, "pink", 1.2)
        c.ellipse(-4.2, 4.6, 1.6, 1.2, "pink", 1.2)
        c.capsule([(-5.5, 0.0), (-9.0, 2.5), (-12.0, 1.5)], 0.9, "pink", 1.3)
        c.ellipse(0, 0, body[0], body[1], "fur", 3.4)
        head_x, height = 5.4, 3.6
    else:  # push
        shove = [0.0, 1.6, 2.6, 1.0][frame]
        body = (7.2 + shove * 0.3, 4.6)
        for side in (-1, 1):
            c.ellipse(7.5 + shove, side * 2.6, 1.6, 1.2, "pink", 3.0)        # paws out in front
        legs(c, 0.0, 0.0, 4.8, 3.0, -4.6, (1.6, 1.2), "pink", 1.2)
        c.capsule([(-6.5, 0.0), (-11.0, 1.0), (-14.0, 0.0)], 0.9, "pink", 1.3)
        c.ellipse(shove * 0.5, 0, body[0], body[1], "fur", 4.6)
        head_x, height = 7.0 + shove * 0.7, 4.6
    for side in (-1, 1):
        c.ellipse(head_x - 1.6, side * 3.6, 2.6, 2.2, "fur", height + 0.3)
        c.ellipse(head_x - 1.4, side * 3.8, 1.6, 1.3, "pink", height + 0.6)
        c.ellipse(head_x + 1.8, side * 1.7, 1.05, 1.0, "eye", height + 0.4)
    c.ellipse(head_x, 0.0, 4.0, 3.4, "fur", height - 0.3)
    c.ellipse(head_x + 4.0, 0.0, 1.2, 1.1, "pink", height - 0.8)
    for side in (-1, 1):
        c.ellipse(head_x + 1.8, side * 1.7, 1.05, 1.0, "eye", height + 0.4)


def cat_head(c, x, y, height, ears=0.0):
    """The cat's head at (x, y); `ears` lays its ears back."""
    c.ellipse(x, y, 4.6, 4.3, "cat", height + 0.5)
    for side in (-1, 1):
        c.triangle((x - 3.2 - ears, y + side * 1.2), (x + 0.2 - ears, y + side * 3.4), (x - 3.0 - ears * 2, y + side * 6.2), "cat", height + 1.4)
        c.triangle((x - 2.6 - ears, y + side * 2.2), (x - 0.8 - ears, y + side * 3.4), (x - 2.6 - ears * 1.6, y + side * 5.0), "pink", height + 1.6)
        c.ellipse(x + 2.2, y + side * 1.8, 1.1, 1.0, "cat_eye", height + 1.0)
        c.capsule([(x + 3.8, y + side * 1.4), (x + 6.2, y + side * 4.0)], 0.4, "whisker", height + 0.2)


def cat_figure(c, body, head, height, paws, frame, x=0.0, y=0.0, ears=0.0):
    """A cat in any pose: like mouse_figure(), its tail lashing."""
    for px, py, lift in paws:
        c.ellipse(px, py, 2.4, 1.8, "cat", lift)
    c.capsule([(x - body[0] + 0.5, y)] + [(x - body[0] - k * 1.9, y + math.sin(k * 0.6 + frame) * 1.6) for k in range(1, 7)], 1.4, "cat", 2.2)
    c.ellipse(x, y, body[0], body[1], "cat", height)
    for stripe in (-6.0, -2.5, 1.0, 4.5):
        c.box(x + stripe, y - body[1] * 0.55, x + stripe + 1.2, y + body[1] * 0.55, "cat_stripe", height + 0.15)
    cat_head(c, head[0], head[1], height, ears)


CAT_POSES = ("stagger", "kick", "hang")


def cat_pose(c, animation, frame):
    """stagger: legs apart after a fall.
    kick: drawing back, then a fore paw goes out hard. hang: both paws lift something
    high up in front."""
    swing = math.sin(frame / FRAMES * math.tau)
    hind = [(-6.0, -6.4, 1.6), (-6.0, 6.4, 1.6)]
    if animation == "stagger":
        cat_figure(c, (9.6, 6.0), (9.4, -swing * 1.2), 5.0, [(7.6, -7.4, 1.6), (7.6, 7.4, 1.6), (-6.6, -7.2, 1.6), (-6.6, 7.2, 1.6)],
                   frame, 0.0, swing * 0.8, 0.6)
    elif animation == "kick":
        back = [-1.0, -2.6, 2.4, 0.6][frame]
        out = [8.0, 6.0, 17.5, 11.0][frame]
        c.capsule([(5.0 + back, 3.2), (out, 2.2)], 1.8, "cat", 7.2)
        c.ellipse(out + 0.8, 2.2, 2.2, 2.0, "pink" if frame == 2 else "cat", 7.6)
        cat_figure(c, (10.0, 5.8), (9.4 + back, -1.6), 7.0, hind + [(6.5, -6.4, 1.6)], frame, back)
    else:  # hang
        up = [0.0, 2.0, 4.0, 4.0][frame]
        for side in (-1, 1):
            c.capsule([(6.0, side * 3.6), (11.0 + up, side * 2.6)], 1.6, "cat", 7.0 + up)
            c.ellipse(12.0 + up, side * 2.4, 2.0, 1.8, "cat", 7.6 + up)
        cat_figure(c, (9.4 - up * 0.3, 5.8), (8.4 + up * 0.3, 0.0), 7.0 + up * 0.5, hind, frame)


def cat_smash(c, frame):
    """Both fore paws come down on a pallet."""
    down = [0.0, 2.5, 4.0, 1.0][frame]
    for side in (-1, 1):
        c.ellipse(11.0 + down, side * 3.0, 2.4, 2.0, "cat", 8.0 - down)
    cat_figure(c, (10.0, 5.8), (10.0, 0.0), 7.0 - down * 0.4, [(-6.0, -6.4, 1.6), (-6.0, 6.4, 1.6)], frame)


def cat(c, animation, frame):
    if animation in CAT_POSES:
        return cat_pose(c, animation, frame)
    if animation == "head": # by itself, around the middle: it looks another way than the body goes
        return cat_head(c, 0.0, 0.0, 7.0)
    headless = animation == "body"
    if headless:
        animation = "walk"
    phase = frame / FRAMES * math.tau
    tail_sway = math.sin(phase) * 2.6
    if animation == "smash":
        return cat_smash(c, frame)
    if animation == "walk":
        body, head_x, height, stride, spread = (10.0, 5.6), 10.0, 7.0, 2.0, 5.0
    elif animation == "run":
        body, head_x, height, stride, spread = (11.5, 5.0), 11.5, 7.0, 3.8, 4.6
    else:  # crouch: low, ready to pounce
        body, head_x, height, stride, spread = (9.0, 6.6), 8.6, 4.4, 1.0, 5.6
    legs(c, phase, stride, spread + 1.4, 5.5, -6.0, (2.4, 1.7), "cat", 1.6)
    tail = [(-body[0] + 0.5, 0.0)]
    for k in range(1, 7):
        t = k / 6.0
        tail.append((-body[0] - t * 11.0, tail_sway * math.sin(t * 3.0)))
    c.capsule(tail, 1.4, "cat", 2.2)
    c.ellipse(0.0, 0.0, body[0], body[1], "cat", height)
    for x in (-6.0, -2.5, 1.0, 4.5): # tabby stripes across the back
        c.box(x, -body[1] * 0.55, x + 1.2, body[1] * 0.55, "cat_stripe", height + 0.15)
    if headless:
        c.ellipse(head_x - 3.0, 0.0, 3.6, 3.6, "cat", height)                 # the neck
    else:
        cat_head(c, head_x, 0.0, height)


# role: (drawing(canvas, animation, frame), frame size, animations); in other furs: skin_sprites.py
CHARACTERS = {"mouse": (mouse, 32, ["walk", "run", "crouch", "crawl", "vault", "work", "push", *MOUSE_POSES]),
              "cat": (cat, 48, ["walk", "run", "crouch", "smash", "body", "head", *CAT_POSES])}


def character_sheet(draw, size, animations):
    sheets = {}
    for animation in animations:
        sheet = Image.new("RGBA", (size * FRAMES, size * len(DIRECTIONS)))
        for row, _ in enumerate(DIRECTIONS):
            for frame in range(FRAMES):
                c = Canvas((size, size), angle=row * math.pi / 4.0)
                draw(c, animation, frame)
                sheet.paste(Image.fromarray(c.render()), (frame * size, row * size))
        sheets[animation] = sheet
    return sheets


# --- Objects (drawn facing south, front at the bottom) ------------------------------

OBJECT_DIRECTIONS = ["south", "west", "north", "east"]


def generator(c):
    c.box(-13, -11, 13, 11, "metal", 7.0)
    c.box(-13, 8, 13, 11, "hazard", 7.5)                 # the control side, in front
    for x in (-9, -5, -1, 3, 7, 11):
        c.box(x, 9, x + 1, 10, "black", 7.6)
    for x in (-6, -1.5, 3, 7.5):                        # the slots of the four pistons
        c.box(x - 1.5, -9, x + 1.5, 4, "black", 7.2)    # (ObjectHighlights moves them)
    c.box(10.5, -10, 12.5, -6, "rust", 11.0)            # exhaust
    c.box(-12, -10, -9, 6, "metal_dark", 8.0)


def locker(c):
    """One tall cabinet, two cells wide along its wall and deeper than a cell (32 x
    20 px with its outline), big enough for a mouse: its back against the wall,
    its door the whole front. Faded red paint. The door (the side a mouse gets in
    and the cat opens it from) has a long row of black vent slits, through which
    one looks out, and a yellow handle."""
    c.box(-15, -9, 15, 3, "locker", 15.0)               # the top
    c.box(-15, -9, 15, -8, "locker_door", 15.3)         # a rim at the back
    for x in (-9.0, -3.0, 3.0, 9.0):
        c.box(x - 0.5, -6.5, x + 0.5, 1.5, "locker_door", 15.2)   # ribs on the top
    c.box(-15, 3, 15, 9, "locker_door", 13.5)           # the door, the whole front
    for y in (4.5, 6.5):
        c.box(-12.5, y - 0.4, 8.5, y + 0.4, "black", 13.7)       # vent slits
    c.box(11, 4, 13, 8, "hazard", 14.0)                 # the handle


def locker_single(c):
    """One cell wide: only where a map from the editor has no room for two."""
    c.box(-6, -9, 6, 3, "locker", 15.0)
    c.box(-6, 3, 6, 9, "locker_door", 13.5)
    for y in (4.5, 6.5):
        c.box(-4.5, y - 0.4, 1.5, y + 0.4, "black", 13.7)
    c.box(3, 4, 5, 8, "hazard", 14.0)


def _window(c, half):
    """A window to climb through, its opening along x (`half`: half its length):
    a painted frame (posts at both ends, rails along both faces of the wall) and
    a boarded sill between them with a few glass shards."""
    end = half - 1
    c.box(-end, -5, end, 5, "wood_light", 3.0)          # the sill
    for y in (-2.5, 2.5):
        c.box(-end, y - 0.5, end, y + 0.5, "wood", 3.2)          # its boards
    for y in (-5.0, 4.0):
        c.box(-end, y, end, y + 1, "white", 5.0)                 # frame rails on both faces
    for x in (-end, end - 3):
        c.box(x, -5, x + 3, 5, "white", 10.0)                    # the posts
    for x, y in ((-6, -1), (4, 1), (-1, 3), (7, -3)):
        if abs(x) < end - 4:
            c.box(x, y, x + 1, y + 1, "glass", 3.6)              # glass shards


def window(c):
    _window(c, 16)


def window_1(c):
    _window(c, 8)


def _fence_gap(c, half):
    """A gap in a fence: broken posts at both ends, the boards knocked down
    across it on the trodden earth."""
    end = half - 1
    c.box(-end, -5, end, 5, "earth", 1.0)
    for k in range(-end + 2, end - 2, 5):
        c.capsule([(k, -4), (k + 3, 4)], 1.2, "wood", 2.0)       # fallen boards
    for x in (-end, end - 3):
        c.box(x, -3, x + 3, 3, "wood_dark", 8.0)                 # broken posts


def fence_gap(c):
    _fence_gap(c, 16)


def fence_gap_1(c):
    _fence_gap(c, 8)


def pallet_up(c):
    """Standing on its end, leaning against the wall at the west end of its gap
    (the gap runs east-west): seen from above, its face rises toward the wall."""
    for k in range(4):
        x = -23 + k * 2
        c.box(x, -9, x + 1, 9, "wood", 15.0 - k * 2.0)
    for y in (-8, -3, 2, 7):
        c.box(-23, y, -16, y, "wood_dark", 15.4)          # gaps between the boards
    c.box(-23, -1, -16, 0, "wood_dark", 15.6)              # the middle stringer


def pallet_down(c):
    """Lying across the whole gap (3 cells), boards along it."""
    c.box(-23, -9, 23, 9, "wood_dark", 2.0)
    for y in range(-9, 10, 4):
        c.box(-23, y, 23, y + 2, "wood", 2.6)
    for x in (-21, -1, 19):
        c.box(x, -9, x + 2, 9, "wood_dark", 2.8)          # cross pieces


def chest(c):
    """Nearly as big as a locker (a little wider than its cell), searched from
    the front only: the side with the big brass lock."""
    c.box(-11, -8, 11, 6, "wood", 7.0, dome=True)
    for x in (-7, 7):
        c.box(x - 1.2, -8, x + 1.2, 6, "metal_dark", 7.3, dome=True)   # straps over the lid
    c.box(-11, 1.2, 11, 2.2, "wood_dark", 7.2, dome=True)        # the lid's edge
    c.box(-2.4, 1.6, 2.4, 8, "hazard", 7.6)             # the lock, sticking out in front
    c.box(-0.6, 4.2, 0.4, 6.2, "black", 7.8)


def car(c):
    c.box(-11, -22, 11, 22, "paint", 6.0, dome=True)
    c.box(-9, 4, 9, 12, "glass", 7.0)                    # windscreen (front at the bottom)
    c.box(-9, -12, 9, -6, "glass", 7.0)                  # rear window
    c.box(-8, -5, 8, 3, "paint", 8.0, dome=True)         # roof
    for x in (-8, 6):
        c.box(x, 19, x + 2, 21, "light", 6.2)            # headlights
        c.box(x, -22, x + 2, -21, "red", 6.2)            # tail lights
    for x, y in ((-12, -14), (11, -14), (-12, 12), (11, 12)):
        c.box(x, y, x + 1, y + 5, "tyre", 3.0)


OBJECTS = {  # name: (drawing, size in pixels, cells)
    "generator": (generator, (32, 32)),
    "locker": (locker, (32, 32)),
    "locker_single": (locker_single, (20, 20)),
    "window": (window, (32, 32)),
    "window_1": (window_1, (16, 16)),
    "fence_gap": (fence_gap, (32, 32)),
    "fence_gap_1": (fence_gap_1, (16, 16)),
    "pallet": (pallet_up, (48, 20)),
    "pallet_down": (pallet_down, (48, 20)),
    "chest": (chest, (28, 28)),
    "car": (car, (32, 48)),
}


def object_sheet(draw, size):
    """4 directions side by side, each in a square big enough for every turn."""
    side = max(size)
    sheet = Image.new("RGBA", (side * 4, side))
    for k in range(4):
        # Drawn facing south; turning the frame by 90 degrees per step (south,
        # west, north, east) keeps the light where it is.
        c = Canvas((side, side), angle=k * math.pi / 2.0)
        # In local coordinates x is "forward"; objects are drawn facing +y (south).
        c._local = _object_local(c, k)
        draw(c)
        sheet.paste(Image.fromarray(c.render()), (k * side, 0))
    return sheet


def _object_local(c, turns):
    def local(x, y):
        cx, cy = x + 0.5 - c.w / 2.0, y + 0.5 - c.h / 2.0
        for _ in range(turns):  # undo `turns` quarter turns (south -> west -> north -> east)
            cx, cy = cy, -cx
        return cx, cy
    return local


# --- Map tiles ------------------------------------------------------------------------
# Every wall kind gets an atlas of 16 tiles (4 x 4, 16 px each), one per way it joins
# its neighbours: index = N 1 + E 2 + S 4 + W 8. Line kinds (walls, fences, hedges)
# fill the cell, whatever their height (a stairs railing is a 6 px bar with arms
# toward the joined sides); area kinds (water, rocks, bushes ...) fill the cell, rounded where two open
# sides meet. Patterns repeat every 16 px, so neighbouring tiles join seamlessly.

T = 16
# How thick the walls are that do not fill their cell (as WallKind.THICKNESS); the
# patterns of glass and fences are drawn over just that many rows.
WALL_THICK = 16
THICK = {"interior wall": 10, "wooden fence": 8, "picket fence": 6, "glass": 6, "railing": 6}


def _hash(x, y, seed):
    n = (x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _noise(x, y, seed, period=T):
    return _hash(x % period, y % period, seed)


def pattern(name, x, y, along_x=True):
    """(material, height bump) of a material at tile pixel (x, y)."""
    u, v = (x, y) if along_x else (y, x)
    if name == "brick":
        row = v // 4
        if v % 4 == 3 or (u + (row % 2) * 4) % 8 == 7:
            return "mortar", -0.8
        return "brick", _noise(x, y, 1) * 0.6
    if name == "plaster":
        return "plaster", _noise(x, y, 2) * 0.3
    if name == "log":
        row = v % 4
        return ("wood" if row else "wood_dark"), 1.0 - abs(row - 1.5) * 0.5
    if name == "planks":
        # From above: a post every cell, boards nailed to both sides of the rail between them.
        if u < 3:
            return "wood_light", 2.0
        if v in (3, 4):
            return "wood", 1.4
        return ("wood_dark" if u % 4 == 2 else "wood"), _noise(x, y, 3) * 0.3
    if name == "picket":
        # A thin rail with pointed white pales standing apart from each other.
        if u % 4 < 2:
            return "white", 1.0 if 0 < v < 5 else 0.0
        return ("wood_light", 0.0) if v in (2, 3) else ("void", -3.0)
    if name == "broken":
        # A gap in a fence: the boards knocked down, lying across the gap on the
        # trodden ground, broken stubs where the fence stood.
        if v in (7, 8):
            return ("wood_dark" if u % 3 == 0 else "wood"), 2.0 + _noise(x, y, 4) * 1.5   # stubs
        board = (u + v // 2) % 7
        if board < 3:
            return ("wood" if board else "wood_dark"), 0.8 + _noise(x, y, 4) * 0.4         # fallen boards
        return "earth", _noise(x, y, 26) * 0.3
    if name in ("leaf", "leaf_dark", "leaf_light"):
        n = _noise(x, y, 5) + _noise(x // 2, y // 2, 6) * 0.8
        return (name if n > 0.5 else ("leaf_dark" if name != "leaf_dark" else "leaf")), n * 1.6
    if name == "fabric":
        return "fabric", math.sin(u * 1.2) * 0.8
    if name == "wheat":
        # Ears side by side, each lying across the row, dark between them.
        ear = (x + (y // 4) * 2) % 4
        return ("straw" if ear else "earth"), (1.6 if ear == 2 else 0.4) + (0.6 if y % 4 == 1 else 0.0) + _noise(x, y, 41) * 0.5
    if name == "cloth":
        return "cloth", math.sin(u * 0.8) * 0.5
    if name == "glass":
        # Panes in a white frame, a bar between two of them every cell, a glint on each.
        if v in (0, 5) or u in (0, 1):
            return "white", 1.0
        return ("white" if (u + v) % 16 in (9, 10, 13) else "glass"), 0.0
    if name == "water":
        return "water", (math.sin(x * 0.8 + math.sin(y * 0.6) * 2.0) + 1.0) * 0.25
    if name == "metal_sheet":
        return ("metal" if v % 3 else "metal_dark"), (0.5 if v % 3 == 1 else 0.0)
    if name == "crates":
        edge = x % 8 in (0, 7) or y % 8 in (0, 7)
        return ("wood_dark" if edge else "wood"), (0.0 if edge else 0.6) + _noise(x, y, 7) * 0.2
    if name in ("stone", "stone_light"):
        n = _noise(x // 2, y // 2, 8) * 0.7 + _noise(x, y, 9) * 0.5
        return name, n * 1.6
    if name == "logs":
        # Logs lying side by side, each lit along its middle, a few sawn through.
        row = y * 3 // 16
        middle = row * 16 / 3 + 2.2
        off = abs(y - middle)
        if (x + row * 7) % 16 == 3 or off > 2.2:
            return "wood_dark", 0.0
        bark = _noise(x // 3, y, 28)
        return ("wood_light" if off < 0.8 and bark > 0.4 else "wood"), 2.2 - off * 0.8 + bark * 0.4
    if name == "void":
        return "void", _noise(x, y, 10) * 0.6
    if name == "gate":
        return ("hazard" if (u // 3 + v // 3) % 2 and v % 8 < 2 else ("metal" if u % 3 else "metal_dark")), (0.6 if u % 3 else 0.0)
    if name == "rail":
        return ("metal" if v % 2 else "metal_dark"), 0.0
    if name == "steps":
        return ("step" if v % 4 else "step_edge"), (v % 4) * 0.3
    if name == "exit":
        return ("exit" if (x + y) % 8 < 4 else "metal_dark"), 0.0
    if name == "window":
        # A window to climb through, seen from above: the frame on both faces of the
        # wall, the sill between them (boards along it), a few glass shards on it.
        if v <= 1 or v >= 14:
            return "wood_dark", 2.0
        if _noise(x, y, 27) > 0.97:
            return "glass", 0.6
        return ("wood_dark" if v in (5, 10) else "wood"), (0.3 if v in (5, 10) else 0.8)
    return name, 0.0


# name: (shape "line" or "area", height class, pattern, top)
TILE_KINDS = {
    "border": ("area", 3, "void", 6.0),
    "brick wall": ("line", 3, "brick", 12.0),
    "interior wall": ("line", 2, "plaster", 9.0),
    "window": ("line", 1, "window", 3.0),
    "wooden fence": ("line", 2, "planks", 8.0),
    "picket fence": ("line", 1, "picket", 4.0),
    "fence gap": ("line", 1, "broken", 1.5),
    "hedge": ("line", 2, "leaf", 7.0),
    "tall hedge": ("line", 3, "leaf_dark", 10.0),
    "bush": ("area", 1, "leaf_light", 5.0),
    "curtain": ("line", 3, "fabric", 9.0),
    "glass": ("line", 3, "glass", 9.0),
    "water": ("area", 1, "water", 1.5),
    "car": ("area", 1, "crates", 5.0),
    "shed": ("area", 2, "metal_sheet", 8.0),
    "tree": ("area", 3, "leaf", 10.0),
    "furniture": ("area", 1, "crates", 5.0),
    "rock": ("area", 2, "stone", 8.0),
    "low rock": ("area", 1, "stone_light", 4.0),
    "log pile": ("area", 1, "logs", 4.0),
    "exit gate": ("line", 3, "gate", 11.0),
    "open exit": ("area", 0, "exit", 0.5),
    "stairs": ("area", 0, "steps", 1.0),
    "railing": ("line", 1, "rail", 5.0),
    "log wall": ("line", 3, "log", 12.0),
    "wheat": ("line", 2, "wheat", 6.0),
    "laundry": ("line", 2, "cloth", 6.0),
}


def _tile_shape(shape, thick, mask):
    """1 where the tile is covered, 0 elsewhere (16 x 16)."""
    cover = np.zeros((T, T))
    if shape == "line":
        t = thick
        a, b = (T - t) // 2, (T - t) // 2 + t
        cover[a:b, a:b] = 1
        if mask & 1:
            cover[0:b, a:b] = 1
        if mask & 2:
            cover[a:b, a:T] = 1
        if mask & 4:
            cover[a:T, a:b] = 1
        if mask & 8:
            cover[a:b, 0:b] = 1
        return cover
    cover[:, :] = 1
    radius = 5
    for corner, (bits, cx, cy) in enumerate(((1 | 8, 0, 0), (1 | 2, T - 1, 0), (4 | 2, T - 1, T - 1), (4 | 8, 0, T - 1))):
        if mask & bits:
            continue # a joined side: no rounding at this corner
        for y in range(T):
            for x in range(T):
                dx = abs(x - cx)
                dy = abs(y - cy)
                if dx < radius and dy < radius and math.hypot(radius - dx - 0.5, radius - dy - 0.5) > radius:
                    cover[y, x] = 0
    return cover


def map_tile(name, mask):
    shape, height_class, pat, top = TILE_KINDS[name]
    cover = _tile_shape(shape, THICK.get(name, WALL_THICK), mask)
    height = np.zeros((T, T))
    material = [[None] * T for _ in range(T)]
    along_x = not (mask & 5) or bool(mask & 10)
    for y in range(T):
        for x in range(T):
            if not cover[y, x]:
                continue
            m, bump = pattern(pat, x, y, along_x)
            # Lower toward open edges: the shading rounds them.
            edge = min(x if not mask & 8 else T, T - 1 - x if not mask & 2 else T,
                       y if not mask & 1 else T, T - 1 - y if not mask & 4 else T)
            fall = 1.0 if edge >= 3 or shape == "line" else 0.6 + 0.13 * edge
            height[y, x] = max(0.3, (top + bump) * fall)
            material[y][x] = m
    image = shade(height, material)
    # Outline on the shape's own edge (inside the tile): the open sides and the cut.
    alpha = cover > 0
    for y in range(T):
        for x in range(T):
            if not alpha[y, x]:
                continue
            open_edge = (x == 0 and not mask & 8) or (x == T - 1 and not mask & 2) \
                or (y == 0 and not mask & 1) or (y == T - 1 and not mask & 4)
            near_gap = any(0 <= x + dx < T and 0 <= y + dy < T and not alpha[y + dy, x + dx]
                           for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if (open_edge or near_gap) and top > 1.0:
                image[y, x] = OUTLINE
    return image


def tile_atlas(name):
    atlas = Image.new("RGBA", (T * 4, T * 4))
    for mask in range(16):
        atlas.paste(Image.fromarray(map_tile(name, mask)), ((mask % 4) * T, (mask // 4) * T))
    return atlas


def fill_texture(name):
    """The kind's pattern over a whole cell, for diagonal walls (drawn turned)."""
    _, _, pat, top = TILE_KINDS[name]
    height = np.zeros((T, T))
    material = [[None] * T for _ in range(T)]
    for y in range(T):
        for x in range(T):
            m, bump = pattern(pat, x, y)
            height[y, x] = max(0.3, top + bump)
            material[y][x] = m
    return Image.fromarray(shade(height, material))


# --- A small hill (MapHill): its top and its ramp ----------------------------------

HILL_GRASS = ((56, 72, 45), (63, 80, 50), (74, 92, 57))
HILL_LIP = (118, 138, 84)
HILL_EARTH = ((58, 44, 32), (82, 64, 46), (104, 84, 60))
HILL_FACE = {0: 3, 1: 4, 2: 6, 3: 3}   # how much of the cliff shows on each side (N, E, S, W)


def _hill_grass(x, y):
    n = _noise(x, y, 41)
    return HILL_GRASS[2 if n > 0.88 else 0 if n < 0.12 else 1]


def _hill_face(x, y, depth, deep):
    if depth == 0:
        return OUTLINE[:3]
    if depth == deep:
        return HILL_LIP
    n = _noise(x, y, 43)
    return HILL_EARTH[2 if n > 0.7 else 0 if n < 0.3 else 1]


def hill_tiles():
    """8 px blocks: a column per way a block joins its neighbours (N 1, E 2, S 4, W 8),
    a row per quarter of the 16 px pattern; the last row: the corners that go in."""
    img = np.zeros((40, 128, 4), dtype=np.uint8)
    for mask in range(16):
        for quarter in range(4):
            ox, oy = (quarter % 2) * 8, (quarter // 2) * 8
            for y in range(8):
                for x in range(8):
                    color = _hill_grass(ox + x, oy + y)
                    nearest = 99
                    for side, depth in enumerate((y, 7 - x, 7 - y, x)):
                        if not mask & (1 << side) and depth <= HILL_FACE[side] and depth < nearest:
                            nearest = depth
                            color = _hill_face(ox + x, oy + y, depth, HILL_FACE[side])
                    img[quarter * 8 + y, mask * 8 + x] = color + (255,)
    for corner, (across, down) in enumerate(((3, 0), (1, 0), (1, 2), (3, 2))):   # NW, NE, SE, SW
        for y in range(8):
            for x in range(8):
                dx = x if across == 3 else 7 - x
                dy = y if down == 0 else 7 - y
                if dx <= HILL_FACE[across] and dy <= HILL_FACE[down]:
                    far = dx == HILL_FACE[across] or dy == HILL_FACE[down]
                    color = HILL_LIP if far else OUTLINE[:3] if dx == 0 and dy == 0 else _hill_face(x, y, 1, 9)
                    img[32 + y, corner * 8 + x] = color + (255,)
    return Image.fromarray(img)


def hill_ramp():
    """The way up, 4 x 3 cells, coming down to the south: trodden earth, light at the
    top and dark at its foot, with logs laid across as steps and stones along its sides."""
    w, h = 64, 48
    img = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        t = 1.0 - y / (h - 1.0)
        for x in range(w):
            n = _noise(x, y, 47, 64)
            base = np.array(HILL_EARTH[2 if n > 0.8 else 0 if n < 0.15 else 1], dtype=float) * (0.8 + 0.65 * t)
            step = y % 9
            if 6 <= x < w - 6 and step in (4, 5, 6):   # a log, its shadow below
                wood = PALETTE["wood"][2 if step == 4 else 1] if step != 6 else (30, 22, 16)
                base = np.array(wood, dtype=float) * (0.7 + 0.45 * t)
                if step != 6 and x in (6, w - 7):
                    base = np.array(PALETTE["wood_dark"][1], dtype=float)
            alpha = 255
            if y >= h - 4 and 4 <= x < w - 4 and _noise(x, y, 53, 64) < (y - h + 5) / 5.0:
                alpha = 0   # its foot runs out into the ground
            img[y, x] = tuple(int(min(255, v)) for v in base) + (alpha,)
    for side in (0, 1):   # stones along the sides, as wide as their hitbox (MapHill.RAIL)
        for y in range(h):
            for x in range(4):
                tone = PALETTE["stone"][2 if x == 1 and y % 6 in (1, 2, 3) else 1 if y % 6 < 5 else 0]
                if x in (0, 3) or y % 6 == 5 or y == h - 1:
                    tone = OUTLINE[:3] if x in (0, 3) and (x == 0) else PALETTE["stone"][0]
                img[y, x if side == 0 else w - 1 - x] = tuple(tone) + (255,)
    return Image.fromarray(img)


# --- Ground textures (64 x 64, tinted in the game) ---------------------------------

def ground_detail():
    """Grey-white grass and dirt speckle, multiplied by the ground colour in the game."""
    img = np.zeros((64, 64, 4), dtype=np.uint8)
    for y in range(64):
        for x in range(64):
            n = _noise(x, y, 11, 64)
            v = 230 + int(_noise(x // 4, y // 4, 12, 16) * 25)
            if n > 0.93:
                v = 255   # a light blade
            elif n < 0.06:
                v = 175   # a dark speck
            img[y, x] = (v, v, v, 255)
    for k in range(40):   # small tufts
        x, y = int(_hash(k, 1, 13) * 64), int(_hash(k, 2, 13) * 64)
        for dx, dy in ((0, 0), (1, -1), (-1, -1), (0, -2)):
            img[(y + dy) % 64, (x + dx) % 64] = (255, 255, 255, 255)
    return Image.fromarray(img)


def wood_floor():
    img = np.zeros((64, 64, 4), dtype=np.uint8)
    for y in range(64):
        for x in range(64):
            board = y // 6
            joint = (x + board * 23) % 32 == 0
            base = (96, 72, 52) if board % 2 else (104, 78, 56)
            n = int(_noise(x, y, 14, 64) * 10)
            c = (68, 50, 36) if y % 6 == 5 or joint else tuple(min(255, ch + n) for ch in base)
            img[y, x] = (*c, 255)
    return Image.fromarray(img)


def asphalt():
    img = np.zeros((64, 64, 4), dtype=np.uint8)
    for y in range(64):
        for x in range(64):
            v = 46 + int(_noise(x, y, 15, 64) * 12)
            img[y, x] = (v, v, v + 4, 255)
    return Image.fromarray(img)


def paving():
    img = np.zeros((64, 64, 4), dtype=np.uint8)
    for y in range(64):
        for x in range(64):
            joint = x % 16 == 0 or y % 16 == 0
            v = 70 if joint else 96 + int(_noise(x, y, 16, 64) * 14)
            img[y, x] = (v, v - 2, v - 6, 255)
    return Image.fromarray(img)


# --- More objects -------------------------------------------------------------------

def gate_switch(c):
    c.box(-5, -4, 5, 4, "metal", 7.0)
    c.box(-4, -3, 4, 0, "metal_dark", 7.4)
    c.box(-1, 1, 1, 5, "hazard", 8.0)                   # the lever, toward the front
    c.ellipse(-3, -2, 0.8, 0.8, "red", 7.8)
    c.ellipse(3, -2, 0.8, 0.8, "exit", 7.8)


def pole(c):
    c.ellipse(0, 0, 2.4, 2.4, "wood_dark", 14.0)
    c.capsule([(-5, 0), (5, 0)], 0.7, "wood", 12.0)     # cross arm


def hatch_frame(c):
    """What the hatch is set in, three cells wide: a raised steel collar, striped yellow and black all
    round, a bolt in every corner. Nothing else on a floor looks like it."""
    c.shape(lambda x, y: 0.5 if 14.5 < max(abs(x), abs(y)) <= 23 else -1, "metal_dark", 2.4, False)
    for k in range(-24, 24, 8):                                             # the stripes
        for side in (-1, 1):
            c.shape(lambda x, y, k=k, side=side: 0.5 if 17 < side * y < 22 and abs(x) < 22 and 0 <= x - k + y * side * 0.8 - 14 < 4.4 else -1, "hazard", 3.0, False)
            c.shape(lambda x, y, k=k, side=side: 0.5 if 17 < side * x < 22 and abs(y) < 22 and 0 <= y - k + x * side * 0.8 - 14 < 4.4 else -1, "hazard", 3.0, False)
    for x in (-19.5, 19.5):
        for y in (-19.5, 19.5):
            c.box(x - 3.4, y - 3.4, x + 3.4, y + 3.4, "metal_dark", 3.6)
            c.ellipse(x, y, 2.4, 2.4, "metal", 5.2)


def hatch_door(c, y0, y1, top, back=False):
    """The lid, seen from above between y0 and y1 (its hinge at y0): plates, rivets, the wheel that
    locks it, or its ribbed inside."""
    deep = y1 - y0
    c.box(-15.5, y0, 15.5, y1, "metal", top)
    c.box(-13, y0 + deep * 0.08, 13, y1 - deep * 0.08, "metal_dark", top + 0.6)
    if back:
        for k in (0.3, 0.7):
            c.box(-13, y0 + deep * k - 1, 13, y0 + deep * k + 1, "metal", top + 1.6)
        return
    middle, high = (y0 + y1) / 2, deep / 31.0
    c.ellipse(0, middle, 9.4, 9.4 * high, "red", top + 3.0)
    c.ellipse(0, middle, 6.4, 6.4 * high, "black", top + 3.2, False)
    c.capsule([(-7, middle), (7, middle)], 1.3, "red", top + 4.4)
    c.capsule([(0, middle - 7 * high), (0, middle + 7 * high)], 1.3, "red", top + 4.4)
    c.ellipse(0, middle, 2.6, 2.6 * high, "hook_steel", top + 6.0)
    for x in (-13.6, 13.6):
        for k in (0.1, 0.36, 0.64, 0.9):
            c.ellipse(x, y0 + deep * k, 0.9, 0.9, "hook_steel", top + 2.0)


def hatch_shaft(c):
    """The way down: a dark well with light far below, and the ladder on its near side."""
    c.box(-15.5, -15.5, 15.5, 15.5, "black", 1.0, False)
    c.box(-13, -11, 13, 14, "void", 1.1, False)
    c.box(-9, -5, 9, 9, "hatch_deep", 1.2, False)
    c.box(-5.5, -1, 5.5, 5.5, "hatch_glow", 1.3, False)
    for x in (-5.4, 5.4):
        c.capsule([(x, 15), (x * 0.72, 1)], 1.0, "metal", 3.4)
    for k in range(4):
        y, half = 13.4 - k * 3.6, 5.2 - k * 0.42
        c.capsule([(-half, y), (half, y)], 0.8, "hook_steel" if k < 2 else "metal", 3.8 - k * 0.3)


def hatch_closed(c):
    hatch_frame(c)
    hatch_door(c, -15.5, 15.5, 4.0)
    for x in (-9, 9):
        c.box(x - 3, -18, x + 3, -14, "hook_steel", 6.0)                    # hinges


def hatch_open(c):
    hatch_frame(c)
    hatch_shaft(c)
    hatch_door(c, -30.5, -16, 8.0, True)                                    # the lid, flipped back
    for x in (-9, 9):
        c.box(x - 3, -18, x + 3, -14, "hook_steel", 9.5)


def chest_open(c):
    """Searched: the lid flipped back, empty inside, the lock hanging open."""
    c.box(-11, -2, 11, 6, "wood", 6.0, dome=True)
    c.box(-9, -1, 9, 4.6, "black", 6.5)                 # empty inside
    c.box(-11, -8, 11, -2, "wood_dark", 3.5, dome=True) # the open lid
    for x in (-7, 7):
        c.box(x - 1.2, -8, x + 1.2, -2, "metal_dark", 3.8, dome=True)
    c.box(-2.4, 4.4, 2.4, 8, "hazard", 4.0)             # the lock, hanging open


def generator_done(c):
    generator(c)
    for x in (-9, -5, -1, 3, 7, 11):
        c.box(x, 9, x + 1, 10, "exit", 7.7)             # green lights: running


def medkit(c):
    c.box(-5, -4, 5, 4, "white", 4.0, dome=True)
    c.box(-1, -3, 1, 3, "red", 4.4)
    c.box(-3, -1, 3, 1, "red", 4.4)


def toolbox(c):
    c.box(-6, -3, 6, 4, "red", 4.0, dome=True)
    c.capsule([(-3, -4), (3, -4)], 0.8, "metal", 5.0)   # handle
    c.box(-6, 0, 6, 0, "paint", 4.2)


def paper_map(c):
    c.box(-6, -5, 6, 5, "plaster", 1.5)
    for x in (-2, 2):
        c.box(x, -5, x, 5, "mortar", 1.6)                # folds
    c.capsule([(-4, 2), (-1, -1), (2, 1), (4, -3)], 0.5, "red", 1.8)   # a route


def crow(c):
    c.ellipse(0, 0, 3.2, 1.8, "black", 3.0)
    c.ellipse(2.8, 0, 1.4, 1.2, "black", 3.4)
    c.triangle((3.8, -0.5), (5.6, 0), (3.8, 0.5), "hazard", 3.4)     # beak
    c.triangle((-1, -1), (1.5, -6), (2.5, -1), "black", 2.6)          # wings up
    c.triangle((-1, 1), (1.5, 6), (2.5, 1), "black", 2.6)


OBJECTS.update({
    "medkit": (medkit, (16, 16)),
    "toolbox": (toolbox, (16, 16)),
    "map": (paper_map, (16, 16)),
    "crow": (crow, (16, 16)),
    "gate_switch": (gate_switch, (16, 16)),
    "pole": (pole, (16, 16)),
    "hatch_closed": (hatch_closed, (68, 68)),
    "hatch_open": (hatch_open, (68, 68)),
    "chest_open": (chest_open, (28, 28)),
    "generator_done": (generator_done, (32, 32)),
})


def make_car(cells_wide, cells_long):
    """A car of the given size in cells (drawn facing south)."""
    hw, hl = cells_wide * 8 - 1.5, cells_long * 8 - 1.5
    def draw(c):
        c.box(-hw, -hl, hw, hl, "paint", 6.0, dome=True)
        c.box(-hw + 2, hl * 0.18, hw - 2, hl * 0.52, "glass", 7.0)
        c.box(-hw + 2, -hl * 0.55, hw - 2, -hl * 0.3, "glass", 7.0)
        c.box(-hw + 1.5, -hl * 0.28, hw - 1.5, hl * 0.16, "paint", 8.0, dome=True)
        c.box(-hw + 1, hl - 2.5, -hw + 3, hl - 1, "light", 6.2)
        c.box(hw - 3, hl - 2.5, hw - 1, hl - 1, "light", 6.2)
        c.box(-hw + 1, -hl + 0.5, -hw + 3, -hl + 1.5, "red", 6.2)
        c.box(hw - 3, -hl + 0.5, hw - 1, -hl + 1.5, "red", 6.2)
    return draw


def canopy(cells):
    """A tree's crown filling its cells x cells (it is the tree's hitbox too)."""
    r = cells * 8 - 0.5
    def draw(c):
        for k in range(7):
            a = k / 7.0 * math.tau
            c.ellipse(math.cos(a) * r * 0.45, math.sin(a) * r * 0.45, r * 0.5, r * 0.5, "leaf", 12.0)
        c.ellipse(0, 0, r * 0.62, r * 0.62, "leaf_light" if cells < 3 else "leaf", 14.0)
        c.ellipse(-r * 0.15, -r * 0.2, r * 0.3, r * 0.3, "leaf_light", 15.0)
    return draw


# --- Ground decals: flat on the floor, no outline or shadow ------------------------

BLOOD_SIDE = 48  # one drawing in blood_drops.png
BLOOD_SIZES = [8.0, 12.0, 16.0, 21.0]  # about how far a spot of each row reaches from its middle


def blood_drops():
    """What a hurt mouse leaves on the ground: a row for each size, in it six shapes: two
    puddles, a long smear, a burst with drops flying off, a bunch of small ones, a crescent."""
    side, looks = BLOOD_SIDE, 6
    img = np.zeros((side * len(BLOOD_SIZES), side * looks, 4), dtype=np.uint8)
    for row, size in enumerate(BLOOD_SIZES):
        for look in range(looks):
            roll = lambda k, n: _hash(k + look * 17, n + row * 31, 41)
            turn = roll(0, 0) * math.tau
            blobs = []

            def blob(along, across, r):
                blobs.append((math.cos(turn) * along - math.sin(turn) * across,
                              math.sin(turn) * along + math.cos(turn) * across, max(r, 1.2)))
            if look in (0, 1):  # a puddle with bays
                blob(0, 0, size * 0.66)
                for k in range(1, 7):
                    a = (k + roll(k, 1) * 0.8) / 6 * math.tau
                    blob(math.cos(a) * size * 0.45, math.sin(a) * size * 0.45, size * (0.25 + roll(k, 2) * 0.25))
            elif look == 2:  # dragged along
                for k in range(7):
                    blob((k / 6 * 1.3 - 0.62) * size, (roll(k, 1) - 0.5) * size * 0.3, size * (0.45 - k * 0.045))
            elif look == 3:  # burst
                blob(0, 0, size * 0.5)
                for k in range(1, 9):
                    a = (k + roll(k, 1) * 0.7) / 8 * math.tau
                    for step in range(3):
                        d = size * (0.45 + step * (0.16 + roll(k, 2) * 0.12))
                        blob(math.cos(a) * d, math.sin(a) * d, size * (0.17 - step * 0.035))
            elif look == 4:  # several beside each other
                for k in range(1, 7):
                    a = roll(k, 1) * math.tau
                    d = size * (0.25 + roll(k, 2) * 0.6)
                    blob(math.cos(a) * d, math.sin(a) * d, size * (0.16 + roll(k, 3) * 0.26))
            else:  # crescent
                for k in range(8):
                    a = (k / 7 - 0.5) * 3.4
                    blob(math.cos(a) * size * 0.6 - size * 0.25, math.sin(a) * size * 0.6, size * (0.2 + 0.18 * math.cos(a)))
            for k in range(10, 14):  # and always a few drops round it
                a = roll(k, 1) * math.tau
                d = size * (0.85 + roll(k, 2) * 0.2)
                blob(math.cos(a) * d, math.sin(a) * d, 1.2 + roll(k, 3) * size * 0.06)
            for y in range(side):
                for x in range(side):
                    px, py = x + 0.5 - side / 2, y + 0.5 - side / 2
                    # Pixels to the edge of the nearest blob: the rim is as thin on a large spot as on a small one.
                    inside = max(r - math.hypot(px - bx, py - by) for bx, by, r in blobs)
                    if inside <= 0.0:
                        continue
                    colour = (150, 18, 24, 225) if inside < 1.3 else (112, 9, 15, 235) if inside < 4.5 else (88, 6, 12, 240)
                    if 1.8 < inside < 4.5 and _hash(x + look * side, y + row * side, 43) > 0.96:
                        colour = (206, 70, 66, 240)  # a glint
                    img[y + row * side, x + look * side] = colour
    return Image.fromarray(img)


def pallet_debris(along_x):
    """Splinters and scraped earth across a pallet gap, where the pallet falls
    (48 x 20 along x, or 20 x 48): seen from afar, a pallet is here."""
    w, h = (48, 20) if along_x else (20, 48)
    img = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        for x in range(w):
            u, v = (x, y) if along_x else (y, x)
            edge = abs(v + 0.5 - 10) / 7.0 + max(0.0, abs(u + 0.5 - 24) - 20) / 4.0
            if edge + (_hash(u, v, 28) - 0.5) * 0.4 < 1.0:
                img[y, x] = (70, 56, 40, 120)          # scraped earth
    for k in range(16):                                # splinters, long along the gap
        u0 = int(_hash(k, 1, 29) * 40) + 2
        v0 = int(_hash(k, 2, 29) * 12) + 4
        length = 3 + int(_hash(k, 3, 29) * 5)
        tone = (196, 146, 84, 255) if k % 3 else (140, 96, 56, 255)
        for t in range(length):
            u, v = u0 + t, v0 + (t // 3 if k % 2 else -(t // 3))
            if 0 <= u < 48 and 0 <= v < 20:
                x, y = (u, v) if along_x else (v, u)
                img[y, x] = tone
    return Image.fromarray(img)


def worn_wide(along_x):
    """Trodden ground in front of a thing two cells wide (32 x 16 along x, or 16 x 32)."""
    w, h = (32, 16) if along_x else (16, 32)
    img = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        for x in range(w):
            u, v = (x, y) if along_x else (y, x)
            d = ((u + 0.5 - 16) / 15.0) ** 2 + ((v + 0.5 - 8) / 4.5) ** 2 + (_hash(x, y, 30) - 0.5) * 0.35
            if d > 1.0:
                continue
            tone = (128, 106, 74) if _hash(x, y, 31) > 0.25 else (100, 82, 58)
            img[y, x] = (*tone, int(150 * (1.0 - d * 0.7)))
    return Image.fromarray(img)


def worn_spot():
    """Trodden ground where one stands to use something (16 x 16, frame 0 along x,
    frame 1 along y): a soft patch of bare, dusty earth over the floor."""
    sheet = Image.new("RGBA", (32, 16))
    for frame in range(2):
        img = np.zeros((16, 16, 4), dtype=np.uint8)
        for y in range(16):
            for x in range(16):
                u, v = (x, y) if frame == 0 else (y, x)
                d = ((u + 0.5 - 8) / 7.5) ** 2 + ((v + 0.5 - 8) / 4.5) ** 2 + (_hash(x, y, 24) - 0.5) * 0.35
                if d > 1.0:
                    continue
                alpha = int(150 * (1.0 - d * 0.7))
                tone = (128, 106, 74) if _hash(x, y, 25) > 0.25 else (100, 82, 58)
                img[y, x] = (*tone, alpha)
        sheet.paste(Image.fromarray(img), (frame * 16, 0))
    return sheet


# --- Main ---------------------------------------------------------------------------

def main():
    preview = None
    if "--preview" in sys.argv:
        preview = sys.argv[sys.argv.index("--preview") + 1]
    os.makedirs(os.path.join(OUT, "objects"), exist_ok=True)
    os.makedirs(os.path.join(OUT, "characters"), exist_ok=True)
    meta = {"objects": {}, "characters": {}, "character_directions": DIRECTIONS,
            "object_directions": OBJECT_DIRECTIONS, "frames": FRAMES}
    object_sheets = {}
    hitboxes = {"tiles": {}, "objects": {}, "cars": {}, "trees": {}}
    import hook_sprites # (the hooks; it uses this file)
    OBJECTS.update(hook_sprites.OBJECTS)
    hook_sprites.main()
    for name, (draw, size) in OBJECTS.items():
        sheet = object_sheet(draw, size)
        sheet.save(os.path.join(OUT, "objects", name + ".png"))
        object_sheets[name] = sheet
        hitboxes["objects"][name] = sheet_rects(object_sheet(*hook_sprites.BODIES[name]) if name in hook_sprites.BODIES else sheet)
        meta["objects"][name] = {"frame": max(size), "size": list(size)}
    character_sheets = {}
    for name, (draw, size, animations) in CHARACTERS.items():
        sheets = character_sheet(draw, size, animations)
        for animation, sheet in sheets.items():
            sheet.save(os.path.join(OUT, "characters", "%s_%s.png" % (name, animation)))
        character_sheets[name] = sheets
        meta["characters"][name] = {"frame": size, "animations": animations,
                                    "fps": {"walk": 6, "run": 10, "crouch": 4, "crawl": 3, "vault": 8, "work": 6,
                                            "push": 8, "attack": 12, "smash": 6, "lift": 4}} # (new poses are timed by the game)
    # The map: tiles, fills, ground, cars, trees.
    for folder in ("tiles", "fills", "ground", "cars", "trees"):
        os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    for name in TILE_KINDS:
        file_name = name.replace(" ", "_").replace("-", "_")
        atlas = tile_atlas(name)
        atlas.save(os.path.join(OUT, "tiles", file_name + ".png"))
        hitboxes["tiles"][file_name] = [solid_rects(atlas.crop(((m % 4) * T, (m // 4) * T, (m % 4) * T + T, (m // 4) * T + T)))
                                        for m in range(16)]
        fill_texture(name).save(os.path.join(OUT, "fills", file_name + ".png"))
    hill_tiles().save(os.path.join(OUT, "tiles", "hill.png"))
    hill_ramp().save(os.path.join(OUT, "objects", "hill_ramp.png"))
    ground_detail().save(os.path.join(OUT, "ground", "grass.png")) # (nature_sprites draws better grass over it)
    os.makedirs(os.path.join(OUT, "decals"), exist_ok=True)
    blood_drops().save(os.path.join(OUT, "decals", "blood_drops.png"))
    worn_spot().save(os.path.join(OUT, "decals", "worn_spot.png"))
    worn_wide(True).save(os.path.join(OUT, "decals", "worn_wide_h.png"))
    worn_wide(False).save(os.path.join(OUT, "decals", "worn_wide_v.png"))
    pallet_debris(True).save(os.path.join(OUT, "decals", "pallet_debris_h.png"))
    pallet_debris(False).save(os.path.join(OUT, "decals", "pallet_debris_v.png"))
    wood_floor().save(os.path.join(OUT, "ground", "wood_floor.png"))
    asphalt().save(os.path.join(OUT, "ground", "asphalt.png"))
    paving().save(os.path.join(OUT, "ground", "paving.png"))
    meta["cars"] = []
    for wide in (2, 3, 4):
        for long in (3, 4, 5, 6, 8, 10, 12):
            if long < wide:
                continue
            size = (wide * 16, long * 16)
            sheet = object_sheet(make_car(wide, long), size)
            sheet.save(os.path.join(OUT, "cars", "car_%dx%d.png" % (wide, long)))
            hitboxes["cars"]["%dx%d" % (wide, long)] = sheet_rects(sheet)
            meta["cars"].append([wide, long])
    for cells in (1, 2, 3, 4):
        side = cells * 16 + 16
        c = Canvas((side, side))
        canopy(cells)(c)
        crown = Image.fromarray(c.render())
        crown.save(os.path.join(OUT, "trees", "canopy_%d.png" % cells))
        hitboxes["trees"][str(cells)] = sheet_rects(crown)[0]
    with open(os.path.join(OUT, "sprites.json"), "w") as f:
        json.dump(meta, f, indent=1)
    with open(os.path.join(OUT, "hitboxes.json"), "w") as f:
        json.dump(hitboxes, f, separators=(",", ":"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        _previews(preview, object_sheets, character_sheets)
    import motion_sprites # (doors, lids and poses in motion; it uses this file)
    motion_sprites.main(preview)
    import ambient_sprites # (the little things that live on the map)
    ambient_sprites.main(preview)
    import indoor_sprites # (the buildings of the indoor maps and their floors)
    indoor_sprites.main(preview)
    import outdoor_sprites # (the styles of the outdoor maps)
    outdoor_sprites.main(preview)
    import suburb_sprites # (the things of the suburb, what stairs are made of)
    suburb_sprites.main(preview)
    import nature_sprites # (trees, camps, water, the ground and what covers it)
    nature_sprites.main(preview)
    import farm_sprites # (machines, hay, fences and crops of the farm)
    farm_sprites.main(preview)
    import warehouse_sprites # (goods, machines and floors of the warehouse)
    warehouse_sprites.main(preview)
    import hospital_sprites # (beds, instruments and floors of the hospital, the walls round the indoor maps)
    hospital_sprites.main(preview)
    import school_sprites # (desks, boards, rubble, floors and walls of the school)
    school_sprites.main(preview)
    import laboratory_sprites # (machines, the rift, floors and walls of the laboratory)
    laboratory_sprites.main(preview)
    import edge_sprites # (what stands beyond the edge of the forest and the suburb)
    edge_sprites.main()
    print("sprites written to", os.path.abspath(OUT))


# --- Hitboxes: the solid pixels of every sprite as rectangles --------------------------

def solid_rects(image):
    """The fully opaque pixels of an RGBA image (drop shadows are half transparent)
    as few rectangles [x, y, w, h]: runs per row, joined down while they match."""
    alpha = np.array(image)[:, :, 3] == 255
    h, w = alpha.shape
    rects, open_runs = [], {}
    for y in range(h + 1):
        runs = set()
        x = 0
        while y < h and x < w:
            if alpha[y, x]:
                start = x
                while x < w and alpha[y, x]:
                    x += 1
                runs.add((start, x))
            x += 1
        for run in list(open_runs):
            if run not in runs:
                rects.append(open_runs.pop(run))
        for run in runs:
            if run in open_runs:
                open_runs[run][3] += 1
            else:
                open_runs[run] = [run[0], y, run[1] - run[0], 1]
    return sorted(rects, key=lambda r: (r[1], r[0]))


def sheet_rects(sheet):
    """Per frame of an object sheet (square frames side by side): rectangles
    relative to the frame's middle."""
    side = sheet.height
    frames = []
    for k in range(sheet.width // side):
        frame = sheet.crop((k * side, 0, (k + 1) * side, side))
        frames.append([[x - side / 2, y - side / 2, w, h] for x, y, w, h in solid_rects(frame)])
    return frames


def _on_ground(image, scale, ground=(38, 44, 38, 255)):
    big = image.resize((image.width * scale, image.height * scale), Image.NEAREST)
    back = Image.new("RGBA", big.size, ground)
    back.alpha_composite(big)
    return back


def _previews(folder, object_sheets, character_sheets):
    rows = [_on_ground(sheet, 4) for sheet in object_sheets.values()]
    width = max(r.width for r in rows)
    sheet = Image.new("RGBA", (width, sum(r.height + 8 for r in rows)), (20, 22, 20, 255))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height + 8
    sheet.save(os.path.join(folder, "preview_objects.png"))
    for name, sheets in character_sheets.items():
        parts = [_on_ground(s, 3) for s in sheets.values()]
        out = Image.new("RGBA", (sum(p.width + 12 for p in parts), parts[0].height), (20, 22, 20, 255))
        x = 0
        for p in parts:
            out.paste(p, (x, 0))
            x += p.width + 12
        out.save(os.path.join(folder, "preview_%s.png" % name))
        # Animated: every animation, all 8 directions in a ring.
        for animation, s in sheets.items():
            size = s.width // FRAMES
            frames = []
            for frame in range(FRAMES):
                ring = Image.new("RGBA", (size * 3, size * 3), (38, 44, 38, 255))
                spots = [(2, 1), (2, 2), (1, 2), (0, 2), (0, 1), (0, 0), (1, 0), (2, 0)]
                for row, (gx, gy) in enumerate(spots):
                    cell = s.crop((frame * size, row * size, (frame + 1) * size, (row + 1) * size))
                    ring.alpha_composite(cell, (gx * size, gy * size))
                frames.append(ring.resize((ring.width * 4, ring.height * 4), Image.NEAREST).convert("RGB"))
            fps = {"walk": 6, "run": 10, "crouch": 4, "crawl": 3, "vault": 8, "work": 6, "push": 8,
                   "attack": 12, "smash": 6, "lift": 4}[animation]
            frames[0].save(os.path.join(folder, "anim_%s_%s.gif" % (name, animation)), save_all=True,
                           append_images=frames[1:], duration=int(1000 / fps), loop=0)


if __name__ == "__main__":
    main()
