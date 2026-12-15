#!/usr/bin/env python3
"""Compose the scenery layers the same way the game does.

Writes the map's spot cards to assets/art/ui/ and, with --preview, full-screen
mockups to /tmp/mock_<spot>_<time>.png for checking the look without Godot.

Run after gen_art.py:  python3 tools/mockup.py [--preview]
"""
import json
import math
import os
import random
import sys

import cairocffi as cairo

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "..", "assets", "art")
SCN = json.load(open(os.path.join(HERE, "..", "data", "scenery.json")))
W = 720


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def load(*parts):
    return cairo.ImageSurface.create_from_png(os.path.join(ART, *parts))


def tinted(img, color):
    """Godot-style modulate: multiply RGB by color, keep alpha."""
    w, h = img.get_width(), img.get_height()
    out = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    c = cairo.Context(out)
    c.set_source_surface(img)
    c.paint()
    c.set_operator(cairo.OPERATOR_MULTIPLY)
    c.set_source_rgb(*color)
    c.paint()
    c.set_operator(cairo.OPERATOR_DEST_IN)
    c.set_source_surface(img)
    c.paint()
    return out


def vgrad(ctx, y0, y1, c0, c1, x=0, w=W):
    g = cairo.LinearGradient(0, y0, 0, y1)
    g.add_color_stop_rgb(0, *c0)
    g.add_color_stop_rgb(1, *c1)
    ctx.rectangle(x, y0, w, y1 - y0)
    ctx.set_source(g)
    ctx.fill()


def glow(ctx, x, y, r, color, alpha):
    g = cairo.RadialGradient(x, y, 0, x, y, r)
    g.add_color_stop_rgba(0, *color, alpha)
    g.add_color_stop_rgba(1, *color, 0)
    ctx.arc(x, y, r, 0, 2 * math.pi)
    ctx.set_source(g)
    ctx.fill()


def render(spot, tod, H=1280, bobber=True, hud=False):
    pal = {k: (hexc(v) if isinstance(v, str) else v) for k, v in SCN["palette"][tod].items()}
    lay = SCN["layout"]
    sp = SCN["spots"][spot]
    horizon = H * lay["horizon"]
    fg_h = lay["fg_h"]
    fg_y = H - fg_h
    shore_y = fg_y + sp["bank_top"]
    rnd = random.Random(4)

    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    ctx = cairo.Context(s)

    # Sky
    vgrad(ctx, 0, horizon + 2, pal["sky_top"], pal["sky_low"])
    if tod == "night":
        for _ in range(70):
            ctx.arc(rnd.uniform(0, W), rnd.uniform(0, horizon * 0.9), rnd.uniform(0.6, 1.8), 0, 2 * math.pi)
            ctx.set_source_rgba(1, 1, 1, rnd.uniform(0.4, 0.9))
            ctx.fill()
        mx, my = W * 0.2, horizon * 0.62
        glow(ctx, mx, my, 70, (0.8, 0.85, 1.0), 0.25)
        ctx.arc(mx, my, 20, 0, 2 * math.pi)
        ctx.set_source_rgb(0.97, 0.95, 0.85)
        ctx.fill()
        ctx.arc(mx + 9, my - 6, 18, 0, 2 * math.pi)
        ctx.set_source_rgb(*pal["sky_top"])
        ctx.fill()
    else:
        sun = {"dawn": (W * 0.22, horizon * 0.78), "day": (W * 0.8, horizon * 0.6),
               "dusk": (W * 0.7, horizon * 0.82)}[tod]
        col = {"dawn": (1.0, 0.85, 0.6), "day": (1.0, 0.98, 0.85), "dusk": (1.0, 0.7, 0.45)}[tod]
        glow(ctx, *sun, 120, col, 0.45)
        ctx.arc(*sun, 26, 0, 2 * math.pi)
        ctx.set_source_rgb(*col)
        ctx.fill()

    # Far hills and treeline
    far = tinted(load("scenery", "far_hills.png"), pal["far"])
    near = tinted(load("scenery", "near_trees.png"), pal["near"])
    ctx.set_source_surface(far, 0, horizon - lay["far_hills_h"] + 6)
    ctx.paint()
    # Haze between layers
    g = cairo.LinearGradient(0, horizon - 60, 0, horizon)
    g.add_color_stop_rgba(0, *pal["sky_low"], 0)
    g.add_color_stop_rgba(1, *pal["sky_low"], 0.55)
    ctx.rectangle(0, horizon - 60, W, 60)
    ctx.set_source(g)
    ctx.fill()
    ctx.set_source_surface(near, 0, horizon - lay["near_trees_h"] + 4)
    ctx.paint()

    # Water
    vgrad(ctx, horizon, H, pal["water_far"], pal["water_near"])
    # Reflection of the treeline
    ctx.save()
    ctx.translate(0, horizon + 2)
    ctx.scale(1, -0.6)
    ctx.set_source_surface(near, 0, -lay["near_trees_h"])
    ctx.paint_with_alpha(0.35)
    ctx.restore()
    if tod != "night":
        sx = {"dawn": W * 0.22, "day": W * 0.8, "dusk": W * 0.7}[tod]
        for i in range(22):
            f = i / 22
            y = horizon + 8 + f * f * 420
            w = (60 - 40 * f) * rnd.uniform(0.4, 1.2)
            ctx.rectangle(sx - w / 2 + rnd.uniform(-14, 14), y, w, 2 + 2 * f)
            ctx.set_source_rgba(1, 0.95, 0.8, 0.3 * (1 - f))
            ctx.fill()
    else:
        for i in range(12):
            y = horizon + 14 + i * 18
            w = 30 - i * 1.5
            ctx.rectangle(W * 0.2 - w / 2 + rnd.uniform(-5, 5), y, w, 2.5)
            ctx.set_source_rgba(0.95, 0.95, 1, 0.3 * (1 - i / 12))
            ctx.fill()
    # Glints
    for _ in range(26):
        x, y = rnd.uniform(0, W), rnd.uniform(horizon + 30, shore_y - 20)
        ctx.rectangle(x, y, rnd.uniform(10, 26), 2)
        ctx.set_source_rgba(1, 1, 1, 0.1 + 0.15 * pal["glint"])
        ctx.fill()
    # Horizon line
    ctx.rectangle(0, horizon, W, 2)
    ctx.set_source_rgba(1, 1, 1, 0.25)
    ctx.fill()

    # Lily pads
    if sp["lily_pads"]:
        for i, (fx, fy) in enumerate([(0.15, 0.55), (0.8, 0.42), (0.62, 0.78), (0.3, 0.86), (0.9, 0.7)]):
            pad = tinted(load("props", f"lilypad_{i % 2}.png"), pal["tint"])
            y = horizon + (shore_y - horizon) * fy
            sc = 0.5 + 0.6 * fy
            ctx.save()
            ctx.translate(W * fx, y)
            ctx.scale(sc, sc)
            ctx.set_source_surface(pad, -60, -35)
            ctx.paint()
            ctx.restore()

    # Lamp light pools on the water
    lamps_on = tod in ("dusk", "night")
    if lamps_on:
        for lx, ly in sp["lamps"]:
            ctx.save()
            ctx.translate(lx, fg_y + sp["bank_top"] - 40)
            ctx.scale(1, 0.4)
            glow(ctx, 0, 0, 200, (1.0, 0.85, 0.5), 0.35)
            ctx.restore()

    # Bobber and line
    if bobber:
        bx, by = W * 0.46, horizon + (shore_y - horizon) * 0.45
        tip = (W * 0.86, fg_y + 40)
        ctx.move_to(*tip)
        ctx.curve_to(tip[0] - 60, tip[1] + 120, bx + 60, by - 10, bx, by - 14)
        ctx.set_source_rgba(1, 1, 1, 0.55)
        ctx.set_line_width(1.4)
        ctx.stroke()
        ctx.save()
        ctx.translate(bx, by)
        ctx.scale(1, 0.35)
        ctx.arc(0, 0, 26, 0, 2 * math.pi)
        ctx.restore()
        ctx.set_source_rgba(1, 1, 1, 0.35)
        ctx.set_line_width(2)
        ctx.stroke()
        b = tinted(load("props", "bobber.png"), pal["tint"])
        ctx.save()
        ctx.translate(bx, by)
        ctx.scale(0.6, 0.6)
        ctx.set_source_surface(b, -32, -64)
        ctx.paint()
        ctx.restore()

    # Foreground
    fg = tinted(load("scenery", sp["fg"]), pal["tint"])
    ctx.set_source_surface(fg, 0, fg_y)
    ctx.paint()

    # Rod from the bottom-right corner
    if bobber:
        ctx.move_to(W + 20, H + 20)
        ctx.line_to(W * 0.86, fg_y + 40)
        ctx.set_line_cap(cairo.LINE_CAP_ROUND)
        ctx.set_source_rgb(0.22, 0.16, 0.12)
        ctx.set_line_width(7)
        ctx.stroke()
        ctx.move_to(W + 20, H + 20)
        ctx.line_to(W * 0.95, H - 150)
        ctx.set_source_rgb(0.12, 0.1, 0.08)
        ctx.set_line_width(14)
        ctx.stroke()

    # Lamps and fireflies on top
    if lamps_on:
        for lx, ly in sp["lamps"]:
            glow(ctx, lx, fg_y + ly, 70, (1.0, 0.85, 0.5), 0.6)
            glow(ctx, lx, fg_y + ly, 18, (1.0, 0.95, 0.8), 0.9)
    if tod in ("dusk", "night") and spot != "pier":
        for _ in range(14):
            x, y = rnd.uniform(20, W - 20), rnd.uniform(shore_y - 260, shore_y + 120)
            glow(ctx, x, y, 12, (0.85, 1.0, 0.5), 0.55)
            ctx.arc(x, y, 2, 0, 2 * math.pi)
            ctx.set_source_rgb(1, 1, 0.8)
            ctx.fill()

    if hud:
        draw_hud(ctx, spot, tod)
    return s


def pill(ctx, x, y, w, h, r, rgba):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()
    ctx.set_source_rgba(*rgba)
    ctx.fill()


def text(ctx, s, x, y, size, rgb=(1, 1, 1), bold=False, center=False):
    ctx.select_font_face("Poppins", cairo.FONT_SLANT_NORMAL,
                         cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
    ctx.set_font_size(size)
    if center:
        x -= ctx.text_extents(s)[4] / 2
    ctx.move_to(x, y)
    ctx.set_source_rgb(*rgb)
    ctx.show_text(s)


def draw_hud(ctx, spot, tod):
    name = {"pond": "Neighborhood Pond", "lake": "Lake Shoreline", "pier": "Lighted Fishing Pier"}[spot]
    clock = {"dawn": "6:12 AM", "day": "1:40 PM", "dusk": "6:35 PM", "night": "10:05 PM"}[tod]
    pill(ctx, 20, 24, 470, 76, 22, (0.07, 0.1, 0.16, 0.55))
    text(ctx, name, 42, 56, 24, bold=True)
    text(ctx, clock + "  ·  Spinning Rod", 42, 86, 19, (0.85, 0.9, 0.95))
    pill(ctx, 510, 24, 190, 76, 22, (0.07, 0.1, 0.16, 0.55))
    text(ctx, "$ 124", 605, 74, 28, (1, 0.85, 0.4), bold=True, center=True)
    pill(ctx, 110, 130, 500, 64, 32, (1, 1, 1, 0.88))
    text(ctx, "Waiting for a bite…", 360, 172, 24, (0.15, 0.2, 0.26), bold=True, center=True)
    H = 1280
    pill(ctx, 24, H - 128, 150, 92, 28, (1, 1, 1, 0.92))
    text(ctx, "Map", 99, H - 72, 26, (0.15, 0.2, 0.26), bold=True, center=True)
    pill(ctx, 190, H - 128, 506, 92, 28, (0.96, 0.62, 0.25, 0.96))
    text(ctx, "Bait: Cricket  ×8", 443, H - 72, 26, (1, 1, 1), bold=True, center=True)


def card(spot, tod, w=640, h=230):
    full = render(spot, tod, bobber=False)
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    ctx = cairo.Context(s)
    r = 28
    ctx.new_sub_path()
    ctx.arc(w - r, r, r, -math.pi / 2, 0)
    ctx.arc(w - r, h - r, r, 0, math.pi / 2)
    ctx.arc(r, h - r, r, math.pi / 2, math.pi)
    ctx.arc(r, r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()
    ctx.clip()
    sc = w / 560
    ctx.scale(sc, sc)
    y0 = {"pond": 1280 - 560, "lake": 1280 - 560, "pier": 1280 - 520}[spot]
    ctx.set_source_surface(full, -80, -y0 + 20)
    ctx.paint()
    os.makedirs(os.path.join(ART, "ui"), exist_ok=True)
    path = os.path.join(ART, "ui", f"spot_{spot}.png")
    s.write_to_png(path)
    print("ui/spot_%s.png" % spot)


if __name__ == "__main__":
    card("pond", "day")
    card("lake", "dawn")
    card("pier", "night")
    if "--preview" in sys.argv:
        for spot, tod in [("pond", "day"), ("lake", "dusk"), ("pier", "night"), ("pond", "night")]:
            render(spot, tod, hud=True).write_to_png(f"/tmp/mock_{spot}_{tod}.png")
            print(f"/tmp/mock_{spot}_{tod}.png")
