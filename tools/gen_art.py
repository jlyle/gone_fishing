#!/usr/bin/env python3
"""Generate Gone Fishing's soft-flat art into assets/art/.

Needs cairocffi:  pip install cairocffi
Run:              python3 tools/gen_art.py

Everything here is vector-drawn so it can be regenerated at any size.
Hand-made art can replace any PNG; keep the same file name and size.
"""
import math
import os
import random

import cairocffi as cairo

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")


def hexc(h, a=1.0):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


def mixc(c1, c2, t):
    return tuple(a + (b - a) * t for a, b in zip(c1, c2))


def surface(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    return s, cairo.Context(s)


def save(s, *parts):
    path = os.path.join(ROOT, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    s.write_to_png(path)
    print(os.path.relpath(path, ROOT))


def soft_ellipse(ctx, x, y, rx, ry, color, layers=8):
    """Fake blur: stacked translucent ellipses, big and faint to small and stronger."""
    r, g, b, a = color
    for i in range(layers):
        t = 1 - i / layers
        ctx.save()
        ctx.translate(x, y)
        ctx.scale(rx * t, ry * t)
        ctx.arc(0, 0, 1, 0, 2 * math.pi)
        ctx.restore()
        ctx.set_source_rgba(r, g, b, a / layers * 1.6)
        ctx.fill()


# =========================================================================
# Fish
# =========================================================================

FW, FH = 512, 256


class Fish:
    """A side-view fish facing left. Coordinates are in a 512x256 box."""

    def __init__(self, **kw):
        self.x0 = kw.get("x0", 40)           # nose
        self.x1 = kw.get("x1", 392)          # tail base (peduncle)
        self.cy = kw.get("cy", 128)
        self.H = kw.get("H", 150)            # body depth
        self.ped = kw.get("ped", 34)         # peduncle depth
        self.peak = kw.get("peak", 0.36)     # where the back is highest (0..1)
        self.belly = kw.get("belly", 0.0)    # extra belly sag
        self.nose_dy = kw.get("nose_dy", 6)  # mouth below centerline
        self.back = hexc(kw["back"])
        self.side = hexc(kw["side"])
        self.bellyc = hexc(kw["bellyc"])
        self.fin = hexc(kw.get("fin", kw["back"]))
        self.tail = kw.get("tail", "forked")
        self.tail_len = kw.get("tail_len", 96)
        self.tail_h = kw.get("tail_h", 70)
        self.eye_r = kw.get("eye_r", 11)
        self.eye_color = hexc(kw.get("eye_color", "#d8b24a"))
        self.mouth = kw.get("mouth", 0.08)   # mouth length as fraction of L
        self.seed = kw.get("seed", 1)

    @property
    def L(self):
        return self.x1 - self.x0

    def at(self, fx, fy):
        """Point at fraction fx along the body, fy in -1..1 of half-depth."""
        return self.x0 + self.L * fx, self.cy + fy * self.H / 2

    def body_path(self, ctx):
        L, cy, H, ped = self.L, self.cy, self.H, self.ped
        x0, x1 = self.x0, self.x1
        px = x0 + L * self.peak
        bx = x0 + L * (self.peak + 0.05)
        bh = H / 2 * (1 + self.belly)
        ctx.move_to(x0, cy + self.nose_dy)
        ctx.curve_to(x0 + L * 0.03, cy - H * 0.32, px - L * 0.2, cy - H / 2, px, cy - H / 2)
        ctx.curve_to(px + L * 0.28, cy - H / 2, x1 - L * 0.14, cy - ped * 0.8, x1, cy - ped / 2)
        ctx.line_to(x1, cy + ped / 2)
        ctx.curve_to(x1 - L * 0.14, cy + ped * 0.8, bx + L * 0.28, cy + bh, bx, cy + bh)
        ctx.curve_to(bx - L * 0.22, cy + bh, x0 + L * 0.03, cy + H * 0.28, x0, cy + self.nose_dy)
        ctx.close_path()

    def fin_shape(self, ctx, path, base=(), tips=(), alpha=0.85, ray_alpha=0.22):
        """Fill a fin, draw rays clipped inside it, then a soft edge."""
        r, g, b, _ = self.fin
        path(ctx)
        grad = cairo.LinearGradient(0, self.cy - self.H, 0, self.cy + self.H)
        grad.add_color_stop_rgba(0, r * 0.8, g * 0.8, b * 0.8, alpha)
        grad.add_color_stop_rgba(1, min(1, r * 1.25), min(1, g * 1.25), min(1, b * 1.25), alpha * 0.8)
        ctx.set_source(grad)
        ctx.fill()
        if base:
            ctx.save()
            path(ctx)
            ctx.clip()
            ctx.set_source_rgba(r * 0.5, g * 0.5, b * 0.5, ray_alpha)
            ctx.set_line_width(1.6)
            for (ax, ay), (bx, by) in zip(base, tips):
                ctx.move_to(ax, ay)
                ctx.line_to(bx, by)
            ctx.stroke()
            ctx.restore()
        path(ctx)
        ctx.set_source_rgba(r * 0.6, g * 0.6, b * 0.6, 0.45)
        ctx.set_line_width(1.5)
        ctx.stroke()

    # --- Fins -------------------------------------------------------------

    def draw_tail(self, ctx):
        x1, cy, ped = self.x1, self.cy, self.ped
        tl, th = self.tail_len, self.tail_h
        kind = self.tail

        def path(ctx):
            ctx.move_to(x1 - 8, cy - ped / 2)
            if kind == "forked":
                ctx.curve_to(x1 + tl * 0.4, cy - ped, x1 + tl * 0.8, cy - th * 0.9, x1 + tl, cy - th)
                ctx.curve_to(x1 + tl * 0.8, cy - th * 0.35, x1 + tl * 0.55, cy - 4, x1 + tl * 0.55, cy)
                ctx.curve_to(x1 + tl * 0.55, cy + 4, x1 + tl * 0.8, cy + th * 0.35, x1 + tl, cy + th)
                ctx.curve_to(x1 + tl * 0.8, cy + th * 0.9, x1 + tl * 0.4, cy + ped, x1 - 8, cy + ped / 2)
            elif kind == "rounded":
                ctx.curve_to(x1 + tl * 0.3, cy - th, x1 + tl * 1.05, cy - th * 0.9, x1 + tl, cy)
                ctx.curve_to(x1 + tl * 1.05, cy + th * 0.9, x1 + tl * 0.3, cy + th, x1 - 8, cy + ped / 2)
            else:  # slightly notched fan (sunfish)
                ctx.curve_to(x1 + tl * 0.45, cy - th * 0.8, x1 + tl * 0.8, cy - th, x1 + tl, cy - th * 0.92)
                ctx.curve_to(x1 + tl * 0.88, cy - th * 0.3, x1 + tl * 0.82, cy - 4, x1 + tl * 0.82, cy)
                ctx.curve_to(x1 + tl * 0.82, cy + 4, x1 + tl * 0.88, cy + th * 0.3, x1 + tl, cy + th * 0.92)
                ctx.curve_to(x1 + tl * 0.8, cy + th, x1 + tl * 0.45, cy + th * 0.8, x1 - 8, cy + ped / 2)
            ctx.close_path()

        n = 11
        base = [(x1 - 4, cy + (i / (n - 1) - 0.5) * ped * 0.8) for i in range(n)]
        tips = [(x1 + tl * 1.1, cy + (i / (n - 1) - 0.5) * th * 2.2) for i in range(n)]
        self.fin_shape(ctx, path, base, tips)

    def draw_dorsal(self, ctx, start, end, height, spiny=False, notch=None, base_y=-0.7):
        """Fin along the back from fraction start..end; height in px above the back."""
        sx, sy = self.at(start, base_y)
        ex, ey = self.at(end, base_y)
        back = self.cy - self.H / 2 + 4
        n = 10 if spiny else 24
        tops = []
        for i in range(n + 1):
            t = i / n
            if spiny:
                h = height * math.sin(math.pi * min(1.0, 0.12 + t * 0.95)) ** 0.6
                if notch is not None and abs(t - notch) < 0.12:
                    h *= 0.5
            else:
                h = height * math.sin(math.pi * (t ** 0.75)) ** 0.8
            tops.append((sx + (ex - sx) * t, back - h))

        def path(ctx):
            ctx.move_to(sx, sy)
            ctx.line_to(tops[0][0], back)
            if spiny:
                for i in range(1, len(tops)):
                    (ax, ay), (bx, by) = tops[i - 1], tops[i]
                    dip = (back - min(ay, by)) * 0.22
                    mx = (ax + bx) / 2
                    ctx.curve_to(ax + 2, ay + dip, mx, max(ay, by) + dip, bx, by)
            else:
                for x, y in tops[1:]:
                    ctx.line_to(x, y)
            ctx.curve_to(ex + 6, back + 2, ex + 2, ey - 2, ex, ey)
            ctx.close_path()

        base = [(sx + (ex - sx) * i / n, sy) for i in range(n + 1)]
        tips = [(x + 6, y - 20) for x, y in tops]
        self.fin_shape(ctx, path, base, tips, 0.82, 0.3 if spiny else 0.2)

    def draw_anal(self, ctx, start, end, height):
        sx, sy = self.at(start, 0.65)
        ex, ey = self.at(end, 0.55)
        bot = self.cy + self.H / 2 * (1 + self.belly) + height

        def path(ctx):
            ctx.move_to(sx, sy)
            ctx.curve_to(sx + (ex - sx) * 0.2, bot, sx + (ex - sx) * 0.6, bot + 2, ex, bot - height * 0.35)
            ctx.curve_to(ex + 4, ey + height * 0.3, ex, ey + 4, ex, ey)
            ctx.close_path()
        n = 7
        base = [(sx + (ex - sx) * i / n, sy) for i in range(n + 1)]
        tips = [(sx + (ex - sx) * (i + 0.5) / n, bot + 10) for i in range(n + 1)]
        self.fin_shape(ctx, path, base, tips, 0.8)

    def draw_pelvic(self, ctx, at=0.36, length=46):
        x, y = self.at(at, 0.8)

        def path(ctx):
            ctx.move_to(x - 10, y - 8)
            ctx.curve_to(x - 4, y + length * 0.5, x + length * 0.35, y + length * 0.75, x + length * 0.55, y + length * 0.6)
            ctx.curve_to(x + length * 0.45, y + 10, x + 16, y - 2, x + 12, y - 10)
            ctx.close_path()
        self.fin_shape(ctx, path, alpha=0.75)

    def draw_pectoral(self, ctx, at=0.3, length=48):
        x, y = self.at(at, 0.15)
        ctx.move_to(x, y)
        ctx.curve_to(x + length * 0.5, y - 14, x + length, y - 2, x + length * 1.05, y + 10)
        ctx.curve_to(x + length * 0.6, y + 18, x + length * 0.2, y + 16, x, y + 6)
        ctx.close_path()
        r, g, b, _ = self.fin
        ctx.set_source_rgba(min(1, r * 1.3), min(1, g * 1.3), min(1, b * 1.2), 0.55)
        ctx.fill_preserve()
        ctx.set_source_rgba(r * 0.6, g * 0.6, b * 0.6, 0.35)
        ctx.set_line_width(1.2)
        ctx.stroke()

    # --- Body ---------------------------------------------------------------

    def draw_body(self, ctx, markings=None):
        self.body_path(ctx)
        top, bot = self.cy - self.H / 2, self.cy + self.H / 2 * (1 + self.belly)
        g = cairo.LinearGradient(0, top, 0, bot)
        g.add_color_stop_rgba(0.0, *self.back)
        g.add_color_stop_rgba(0.42, *self.side)
        g.add_color_stop_rgba(0.72, *mixc(self.side, self.bellyc, 0.7))
        g.add_color_stop_rgba(1.0, *self.bellyc)
        ctx.set_source(g)
        ctx.fill_preserve()

        ctx.save()
        ctx.clip()
        if markings:
            markings(self, ctx)
        # Soft top highlight and belly shade
        soft_ellipse(ctx, *self.at(0.4, -0.45), self.L * 0.32, self.H * 0.16, (1, 1, 1, 0.16))
        soft_ellipse(ctx, *self.at(0.55, 1.0), self.L * 0.5, self.H * 0.18, (0, 0, 0, 0.06))
        # Gill cover line
        gx, gy = self.at(0.24, -0.55)
        ctx.move_to(gx - 4, gy)
        ctx.curve_to(gx + 14, gy + self.H * 0.25, gx + 12, gy + self.H * 0.55, gx - 6, gy + self.H * 0.8)
        ctx.set_source_rgba(0, 0, 0, 0.18)
        ctx.set_line_width(2.5)
        ctx.stroke()
        ctx.restore()

        # Gentle outline
        self.body_path(ctx)
        r, g2, b, _ = self.back
        ctx.set_source_rgba(r * 0.55, g2 * 0.55, b * 0.55, 0.6)
        ctx.set_line_width(2)
        ctx.stroke()

    def draw_face(self, ctx):
        L = self.L
        # Mouth
        mx, my = self.x0 + 2, self.cy + self.nose_dy
        ctx.move_to(mx, my)
        ctx.curve_to(mx + L * self.mouth * 0.5, my + 4, mx + L * self.mouth * 0.9, my + 2, mx + L * self.mouth, my - 2)
        r, g, b, _ = self.back
        ctx.set_source_rgba(r * 0.4, g * 0.4, b * 0.4, 0.8)
        ctx.set_line_width(2.5)
        ctx.set_line_cap(cairo.LINE_CAP_ROUND)
        ctx.stroke()
        # Eye
        ex, ey = self.x0 + L * 0.1 + self.eye_r * 0.6, self.cy - self.H * 0.14
        ctx.arc(ex, ey, self.eye_r + 2.5, 0, 2 * math.pi)
        ctx.set_source_rgba(1, 1, 1, 0.35)
        ctx.fill()
        ctx.arc(ex, ey, self.eye_r, 0, 2 * math.pi)
        ctx.set_source_rgba(*self.eye_color)
        ctx.fill()
        ctx.arc(ex - 1, ey, self.eye_r * 0.62, 0, 2 * math.pi)
        ctx.set_source_rgba(0.06, 0.06, 0.08, 1)
        ctx.fill()
        ctx.arc(ex - self.eye_r * 0.35, ey - self.eye_r * 0.35, self.eye_r * 0.25, 0, 2 * math.pi)
        ctx.set_source_rgba(1, 1, 1, 0.95)
        ctx.fill()
        return ex, ey


def bars(n, start, end, alpha=0.18, width=0.05):
    def f(fish, ctx):
        for i in range(n):
            t = start + (end - start) * i / max(1, n - 1)
            x, _ = fish.at(t, 0)
            w = fish.L * width
            ctx.move_to(x - w / 2, fish.cy - fish.H)
            ctx.curve_to(x + w * 0.3, fish.cy - fish.H * 0.2, x - w * 0.3, fish.cy + fish.H * 0.2, x - w / 2 + 4, fish.cy + fish.H * 0.45)
            ctx.line_to(x + w / 2 + 4, fish.cy + fish.H * 0.45)
            ctx.curve_to(x + w * 0.3 + w / 2, fish.cy + fish.H * 0.2, x + w * 0.6, fish.cy - fish.H * 0.2, x + w / 2, fish.cy - fish.H)
            ctx.close_path()
            ctx.set_source_rgba(0.05, 0.08, 0.1, alpha)
            ctx.fill()
    return f


def speckles(count, color, rmin, rmax, seed, region=(0.08, 0.98), alpha=0.6):
    def f(fish, ctx):
        rnd = random.Random(seed)
        for _ in range(count):
            x, y = fish.at(rnd.uniform(*region), rnd.uniform(-1, 0.75))
            r = rnd.uniform(rmin, rmax)
            ctx.save()
            ctx.translate(x, y)
            ctx.rotate(rnd.uniform(0, math.pi))
            ctx.scale(r, r * rnd.uniform(0.6, 1.0))
            ctx.arc(0, 0, 1, 0, 2 * math.pi)
            ctx.restore()
            ctx.set_source_rgba(*hexc(color, alpha))
            ctx.fill()
    return f


def combine(*fns):
    def f(fish, ctx):
        for fn in fns:
            fn(fish, ctx)
    return f


def ear_flap(fish, ctx, color="#1a1f2e", edge=None):
    x, y = fish.at(0.27, -0.12)
    if edge:
        ctx.save()
        ctx.translate(x + 4, y)
        ctx.scale(19, 13)
        ctx.arc(0, 0, 1, 0, 2 * math.pi)
        ctx.restore()
        ctx.set_source_rgba(*hexc(edge))
        ctx.fill()
    ctx.save()
    ctx.translate(x, y)
    ctx.scale(15, 11)
    ctx.arc(0, 0, 1, 0, 2 * math.pi)
    ctx.restore()
    ctx.set_source_rgba(*hexc(color))
    ctx.fill()


def gen_fish():
    out = {}

    # Bluegill: deep round body, dark bars, black ear flap, orange breast
    f = Fish(back="#2f4a57", side="#5f8a7e", bellyc="#f0b24c", fin="#4f6b66", H=168, ped=36,
             peak=0.42, tail="fan", tail_len=86, tail_h=64, mouth=0.05, eye_r=12)
    def draw(ctx):
        f.draw_tail(ctx)
        f.draw_dorsal(ctx, 0.3, 0.95, 34, spiny=True, base_y=-0.75)
        f.draw_anal(ctx, 0.6, 0.95, 28)
        f.draw_pelvic(ctx, 0.36, 40)
        f.draw_body(ctx, bars(6, 0.3, 0.88, 0.16))
        ear_flap(f, ctx)
        # dark spot at rear of soft dorsal
        soft_ellipse(ctx, *f.at(0.86, -0.78), 14, 10, (0.05, 0.08, 0.12, 0.6))
        f.draw_pectoral(ctx, 0.3, 46)
        f.draw_face(ctx)
    out["bluegill"] = draw

    r = Fish(back="#5d6a3c", side="#a9a966", bellyc="#f3dc93", fin="#7f8450", H=160, ped=36,
             peak=0.42, tail="fan", tail_len=86, tail_h=62, mouth=0.05, eye_r=12)
    def draw(ctx):
        r.draw_tail(ctx)
        r.draw_dorsal(ctx, 0.3, 0.95, 32, spiny=True, base_y=-0.75)
        r.draw_anal(ctx, 0.6, 0.95, 26)
        r.draw_pelvic(ctx, 0.36, 40)
        r.draw_body(ctx, speckles(26, "#6b5a2a", 3, 6, 4, alpha=0.35))
        ear_flap(r, ctx, edge="#e0552d")
        r.draw_pectoral(ctx, 0.3, 46)
        r.draw_face(ctx)
    out["redear"] = draw

    w = Fish(back="#4a3826", side="#8b6b45", bellyc="#e2c78c", fin="#6d5537", H=150, ped=36,
             peak=0.38, tail="fan", tail_len=84, tail_h=60, mouth=0.1, eye_r=12,
             eye_color="#c2412b")
    def draw(ctx):
        w.draw_tail(ctx)
        w.draw_dorsal(ctx, 0.3, 0.95, 30, spiny=True, base_y=-0.75)
        w.draw_anal(ctx, 0.6, 0.95, 26)
        w.draw_pelvic(ctx, 0.36, 40)
        def stripes(fish, ctx):
            speckles(14, "#3a2a18", 8, 16, 9, alpha=0.3)(fish, ctx)
            ex, ey = fish.x0 + fish.L * 0.1 + 7, fish.cy - fish.H * 0.14
            ctx.set_source_rgba(0.2, 0.12, 0.08, 0.55)
            ctx.set_line_width(4)
            for a in (-0.15, 0.25, 0.6):
                ctx.move_to(ex, ey)
                ctx.line_to(ex + 60 * math.cos(a), ey + 60 * math.sin(a))
            ctx.stroke()
        w.draw_body(ctx, stripes)
        w.draw_pectoral(ctx, 0.3, 44)
        w.draw_face(ctx)
    out["warmouth"] = draw

    c = Fish(back="#43544a", side="#b4bcaa", bellyc="#eef1e6", fin="#8a9282", H=150, ped=30,
             peak=0.45, tail="forked", tail_len=90, tail_h=58, mouth=0.1, eye_r=13, nose_dy=0)
    def draw(ctx):
        c.draw_tail(ctx)
        c.draw_dorsal(ctx, 0.48, 0.92, 50, spiny=True, base_y=-0.75)
        c.draw_anal(ctx, 0.5, 0.93, 44)
        c.draw_pelvic(ctx, 0.36, 38)
        c.draw_body(ctx, speckles(70, "#1f2a22", 2.5, 7, 12, alpha=0.55))
        c.draw_pectoral(ctx, 0.3, 42)
        c.draw_face(ctx)
    out["crappie"] = draw

    b = Fish(x0=34, x1=380, back="#35501f", side="#8ca25d", bellyc="#f1f2d3", fin="#617a3e", H=118,
             ped=34, peak=0.4, tail="forked", tail_len=94, tail_h=56, mouth=0.2, eye_r=11, nose_dy=8)
    def draw(ctx):
        b.draw_tail(ctx)
        b.draw_dorsal(ctx, 0.3, 0.56, 34, spiny=True, base_y=-0.8)
        b.draw_dorsal(ctx, 0.58, 0.86, 30, base_y=-0.7)
        b.draw_anal(ctx, 0.66, 0.9, 26)
        b.draw_pelvic(ctx, 0.36, 40)
        def stripe(fish, ctx):
            rnd = random.Random(3)
            ctx.move_to(*fish.at(0.22, 0.02))
            pts = []
            for i in range(14):
                t = 0.22 + 0.76 * i / 13
                pts.append(fish.at(t, rnd.uniform(-0.12, 0.08)))
            for x, y in pts:
                ctx.line_to(x, y - 9)
            for x, y in reversed(pts):
                ctx.line_to(x, y + 9 + rnd.uniform(-3, 3))
            ctx.close_path()
            ctx.set_source_rgba(0.13, 0.2, 0.08, 0.55)
            ctx.fill()
        b.draw_body(ctx, stripe)
        b.draw_pectoral(ctx, 0.3, 40)
        b.draw_face(ctx)
    out["largemouth"] = draw

    k = Fish(x0=30, x1=372, back="#4d5866", side="#97a2ae", bellyc="#eef1f3", fin="#6c7784", H=96,
             ped=30, peak=0.3, tail="forked", tail_len=110, tail_h=70, mouth=0.07, eye_r=8,
             nose_dy=10, eye_color="#c9b88a")
    def draw(ctx):
        k.draw_tail(ctx)
        k.draw_dorsal(ctx, 0.3, 0.42, 40, base_y=-0.8)
        k.draw_dorsal(ctx, 0.78, 0.86, 14, base_y=-0.7)  # adipose fin
        k.draw_anal(ctx, 0.62, 0.93, 22)
        k.draw_pelvic(ctx, 0.5, 34)
        k.draw_body(ctx, speckles(22, "#20262e", 2.5, 4.5, 21, region=(0.25, 0.95), alpha=0.6))
        k.draw_pectoral(ctx, 0.24, 46)
        # Barbels
        mx, my = k.x0 + 6, k.cy + k.nose_dy - 2
        ctx.set_source_rgba(0.15, 0.17, 0.2, 0.9)
        ctx.set_line_cap(cairo.LINE_CAP_ROUND)
        for (dx, dy, w_) in [(-30, 34, 3), (-8, 44, 2.5), (-34, -8, 3), (6, 40, 2)]:
            ctx.set_line_width(w_)
            ctx.move_to(mx + 4, my)
            ctx.curve_to(mx + dx * 0.3, my + dy * 0.2, mx + dx * 0.8, my + dy * 0.5, mx + dx, my + dy)
            ctx.stroke()
        k.draw_face(ctx)
    out["channel_catfish"] = draw

    g = Fish(x0=92, x1=410, back="#4f4d30", side="#968d5e", bellyc="#ece2b6", fin="#7a704a", H=62,
             ped=30, peak=0.5, tail="rounded", tail_len=70, tail_h=40, mouth=0.02, eye_r=8,
             nose_dy=0)
    def draw(ctx):
        g.draw_tail(ctx)
        g.draw_dorsal(ctx, 0.8, 0.94, 24, base_y=-0.7)
        g.draw_anal(ctx, 0.78, 0.94, 22)
        g.draw_pelvic(ctx, 0.5, 26)
        # Long snout
        sx, sy = g.x0 + 10, g.cy
        ctx.move_to(sx, sy - 16)
        ctx.curve_to(sx - 24, sy - 13, sx - 50, sy - 7, 26, sy - 4)
        ctx.curve_to(18, sy - 2, 18, sy + 5, 26, sy + 5)
        ctx.curve_to(sx - 44, sy + 8, sx - 24, sy + 14, sx, sy + 16)
        ctx.close_path()
        grd = cairo.LinearGradient(0, sy - 16, 0, sy + 16)
        grd.add_color_stop_rgba(0, *g.back)
        grd.add_color_stop_rgba(0.6, *g.side)
        grd.add_color_stop_rgba(1, *mixc(g.side, g.bellyc, 0.5))
        ctx.set_source(grd)
        ctx.fill_preserve()
        ctx.set_source_rgba(0.2, 0.2, 0.1, 0.5)
        ctx.set_line_width(1.5)
        ctx.stroke()
        ctx.move_to(26, sy + 1)
        ctx.line_to(sx + 6, sy + 3)
        ctx.set_source_rgba(0.15, 0.15, 0.08, 0.6)
        ctx.stroke()
        g.draw_body(ctx, speckles(40, "#2a2814", 3, 7, 31, alpha=0.55))
        g.draw_pectoral(ctx, 0.12, 30)
        # Spots on tail
        rnd = random.Random(5)
        for _ in range(10):
            ctx.arc(g.x1 + rnd.uniform(8, 60), g.cy + rnd.uniform(-28, 28), rnd.uniform(2.5, 4.5), 0, 2 * math.pi)
            ctx.set_source_rgba(0.16, 0.15, 0.08, 0.6)
            ctx.fill()
        g.draw_face(ctx)
    out["florida_gar"] = draw

    w2 = Fish(x0=34, x1=390, back="#3d4a29", side="#7d8a56", bellyc="#e3dca6", fin="#5d6b3a", H=104,
              ped=44, peak=0.35, tail="rounded", tail_len=86, tail_h=56, mouth=0.1, eye_r=9,
              nose_dy=6)
    def draw(ctx):
        w2.draw_tail(ctx)
        w2.draw_dorsal(ctx, 0.4, 0.98, 26, base_y=-0.8)
        w2.draw_anal(ctx, 0.78, 0.96, 22)
        w2.draw_pelvic(ctx, 0.44, 32)
        w2.draw_body(ctx, speckles(20, "#26301a", 8, 15, 41, alpha=0.28))
        # Eyespot near the tail
        ex, ey = w2.at(0.93, -0.15)
        ctx.arc(ex, ey, 14, 0, 2 * math.pi)
        ctx.set_source_rgba(*hexc("#e89a2e"))
        ctx.fill()
        ctx.arc(ex, ey, 10, 0, 2 * math.pi)
        ctx.set_source_rgba(0.06, 0.06, 0.06, 1)
        ctx.fill()
        w2.draw_pectoral(ctx, 0.26, 40)
        w2.draw_face(ctx)
    out["bowfin"] = draw

    for name, fn in out.items():
        s, ctx = surface(FW, FH)
        fn(ctx)
        save(s, "fish", name + ".png")
    return list(out)



# =========================================================================
# Scenery layers (drawn in light neutral tones; the game tints them by time)
# =========================================================================

import json

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "scenery.json")
SCN = json.load(open(DATA))
W = 720


def rounded_crowns(ctx, base_y, rnd, rmin, rmax, step_min, step_max, lift=0.0):
    """Union of overlapping circles along a baseline: a cozy rounded treeline."""
    x = -rmax
    while x < W + rmax:
        r = rnd.uniform(rmin, rmax)
        cy = base_y - r * rnd.uniform(0.35, 0.8) - lift
        ctx.arc(x, cy, r, 0, 2 * math.pi)
        ctx.close_path()
        x += rnd.uniform(step_min, step_max)


def gen_far_hills():
    h = SCN["layout"]["far_hills_h"]
    s, ctx = surface(W, h)
    rnd = random.Random(11)
    # Rolling hills
    ctx.move_to(0, h)
    pts = [(x, h - 60 - 40 * math.sin(x / 140 + 1.3) - 25 * math.sin(x / 61)) for x in range(0, W + 20, 20)]
    for x, y in pts:
        ctx.line_to(x, y)
    ctx.line_to(W, h)
    ctx.close_path()
    g = cairo.LinearGradient(0, 0, 0, h)
    g.add_color_stop_rgba(0, 1, 1, 1, 1)
    g.add_color_stop_rgba(1, 0.88, 0.88, 0.88, 1)
    ctx.set_source(g)
    ctx.fill()
    # Soft distant tree bumps on top
    ctx.set_source_rgba(0.95, 0.95, 0.95, 1)
    rounded_crowns(ctx, h - 4, rnd, 10, 22, 10, 22, lift=0)
    ctx.set_fill_rule(cairo.FILL_RULE_WINDING)
    ctx.fill()
    save(s, "scenery", "far_hills.png")


def gen_near_trees():
    h = SCN["layout"]["near_trees_h"]
    s, ctx = surface(W, h)
    rnd = random.Random(23)
    ctx.set_fill_rule(cairo.FILL_RULE_WINDING)
    # Back row
    ctx.set_source_rgba(0.86, 0.86, 0.86, 1)
    rounded_crowns(ctx, h, rnd, 18, 34, 18, 30)
    ctx.rectangle(0, h - 20, W, 20)
    ctx.fill()
    # Front row with a few taller pines
    ctx.set_source_rgba(1, 1, 1, 1)
    rounded_crowns(ctx, h + 6, rnd, 14, 26, 14, 26)
    ctx.rectangle(0, h - 10, W, 10)
    ctx.fill()
    for x in (rnd.uniform(60, 200), rnd.uniform(420, 560), rnd.uniform(600, 690)):
        ph = rnd.uniform(70, 100)
        ctx.move_to(x, h - ph)
        ctx.line_to(x - 20, h)
        ctx.line_to(x + 20, h)
        ctx.close_path()
        ctx.fill()
    # Subtle top-lit shading
    g = cairo.LinearGradient(0, 0, 0, h)
    g.add_color_stop_rgba(0, 1, 1, 1, 0)
    g.add_color_stop_rgba(1, 0, 0, 0, 0.18)
    ctx.set_operator(cairo.OPERATOR_ATOP)
    ctx.set_source(g)
    ctx.paint()
    save(s, "scenery", "near_trees.png")


def blade(ctx, x, y, h, lean, w, color):
    ctx.move_to(x - w / 2, y)
    ctx.curve_to(x - w / 4, y - h * 0.5, x + lean * 0.6, y - h * 0.8, x + lean, y - h)
    ctx.curve_to(x + lean * 0.5, y - h * 0.7, x + w / 3, y - h * 0.4, x + w / 2, y)
    ctx.close_path()
    ctx.set_source_rgba(*color)
    ctx.fill()


def bank_contour(top, amp, seed, wl=90.0):
    rnd = random.Random(seed)
    ph = rnd.uniform(0, 6)
    return [(x, top + amp * math.sin(x / wl + ph) + amp * 0.5 * math.sin(x / (wl * 0.37) + ph * 2))
            for x in range(-10, W + 21, 10)]


def fill_contour(ctx, pts, bottom):
    ctx.move_to(pts[0][0], bottom)
    for x, y in pts:
        ctx.line_to(x, y)
    ctx.line_to(pts[-1][0], bottom)
    ctx.close_path()


def cattail(ctx, x, base, h, lean, rnd):
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    ctx.move_to(x, base)
    ctx.curve_to(x, base - h * 0.4, x + lean * 0.5, base - h * 0.8, x + lean, base - h)
    ctx.set_source_rgba(*hexc("#5d7a3a"))
    ctx.set_line_width(3)
    ctx.stroke()
    tx, ty = x + lean * 0.92, base - h * 0.92
    ctx.save()
    ctx.translate(tx, ty)
    ctx.rotate(math.atan2(lean, h) * 0.9)
    ctx.rectangle(-5, -10, 10, 30)
    ctx.restore()
    ctx.set_source_rgba(*hexc("#7a4f2c"))
    ctx.fill()
    # leaves
    for side in (-1, 1):
        blade(ctx, x + side * 3, base, h * rnd.uniform(0.5, 0.8), side * rnd.uniform(10, 26), 7, hexc("#6d8f45"))


def flower(ctx, x, y, petal, center, r=4.5):
    for i in range(5):
        a = i * 2 * math.pi / 5
        ctx.arc(x + math.cos(a) * r, y + math.sin(a) * r, r * 0.8, 0, 2 * math.pi)
        ctx.set_source_rgba(*hexc(petal))
        ctx.fill()
    ctx.arc(x, y, r * 0.6, 0, 2 * math.pi)
    ctx.set_source_rgba(*hexc(center))
    ctx.fill()


def rock(ctx, x, y, rx, ry, base="#8c8c86"):
    ctx.save()
    ctx.translate(x, y)
    ctx.scale(rx, ry)
    ctx.arc(0, 0, 1, math.pi, 2 * math.pi)
    ctx.restore()
    ctx.close_path()
    g = cairo.LinearGradient(0, y - ry, 0, y)
    g.add_color_stop_rgba(0, *mixc(hexc(base), (1, 1, 1, 1), 0.35))
    g.add_color_stop_rgba(1, *hexc(base))
    ctx.set_source(g)
    ctx.fill()


def grass_bank(ctx, top, seed, grass_top, grass_bot, h):
    rnd = random.Random(seed)
    pts = bank_contour(top, 8, seed)
    # Mud line at the waterline
    fill_contour(ctx, [(x, y - 7) for x, y in pts], h)
    ctx.set_source_rgba(*hexc("#5d4d33"))
    ctx.fill()
    fill_contour(ctx, pts, h)
    g = cairo.LinearGradient(0, top - 10, 0, h)
    g.add_color_stop_rgba(0, *hexc(grass_top))
    g.add_color_stop_rgba(1, *hexc(grass_bot))
    ctx.set_source(g)
    ctx.fill()
    # Blades along the edge
    greens = [hexc(c) for c in ("#7fae55", "#6c9a46", "#8fbd62", "#5f8a3e")]
    for x, y in pts:
        for _ in range(4):
            bx = x + rnd.uniform(-6, 6)
            blade(ctx, bx, y + 6, rnd.uniform(10, 26), rnd.uniform(-8, 8), 5, rnd.choice(greens))
    # Tufts and texture across the bank
    for _ in range(60):
        x = rnd.uniform(0, W)
        y = rnd.uniform(top + 30, h - 10)
        c = rnd.choice(greens)
        for k in range(rnd.randint(3, 6)):
            blade(ctx, x + k * 3 - 6, y, rnd.uniform(8, 18), rnd.uniform(-6, 6), 4, mixc(c, (0, 0, 0, 1), 0.12))
    return pts, rnd


def gen_fg_pond():
    h = SCN["layout"]["fg_h"]
    top = SCN["spots"]["pond"]["bank_top"]
    s, ctx = surface(W, h)
    pts, rnd = grass_bank(ctx, top, 5, "#79a64f", "#4e7a36", h)
    for x in (70, 98, 120, 640):
        cattail(ctx, x + rnd.uniform(-6, 6), top + 14, rnd.uniform(130, 175), rnd.uniform(-14, 14), rnd)
    for x, rx in ((190, 22), (214, 14), (560, 26)):
        rock(ctx, x, top + 16, rx, rx * 0.7)
    for _ in range(26):
        x, y = rnd.uniform(20, W - 20), rnd.uniform(top + 50, h - 30)
        flower(ctx, x, y, rnd.choice(["#ffffff", "#ffe27a", "#f6b8cf"]), "#f0a830", rnd.uniform(3.5, 5.5))
    save(s, "scenery", "fg_pond.png")


def gen_fg_lake():
    h = SCN["layout"]["fg_h"]
    top = SCN["spots"]["lake"]["bank_top"]
    s, ctx = surface(W, h)
    rnd = random.Random(8)
    pts = bank_contour(top, 6, 8, wl=120)
    fill_contour(ctx, [(x, y - 6) for x, y in pts], h)
    ctx.set_source_rgba(*hexc("#9a8158"))
    ctx.fill()
    fill_contour(ctx, pts, h)
    g = cairo.LinearGradient(0, top, 0, h)
    g.add_color_stop_rgba(0, *hexc("#e4cf9e"))
    g.add_color_stop_rgba(0.35, *hexc("#d6bd88"))
    g.add_color_stop_rgba(1, *hexc("#b69a66"))
    ctx.set_source(g)
    ctx.fill()
    # Wet sand band
    fill_contour(ctx, pts, top + 26)
    ctx.set_source_rgba(*hexc("#b39a6c", 0.6))
    ctx.fill()
    for _ in range(90):
        x, y = rnd.uniform(0, W), rnd.uniform(top + 20, h)
        r = rnd.uniform(2, 6)
        ctx.arc(x, y, r, 0, 2 * math.pi)
        ctx.set_source_rgba(*mixc(hexc("#a8946c"), hexc("#6e6252"), rnd.random()))
        ctx.fill()
    # Driftwood log
    ctx.save()
    ctx.translate(500, top + 70)
    ctx.rotate(-0.08)
    ctx.rectangle(-110, -16, 220, 32)
    ctx.restore()
    lg = cairo.LinearGradient(0, top + 54, 0, top + 86)
    lg.add_color_stop_rgba(0, *hexc("#a88c6a"))
    lg.add_color_stop_rgba(1, *hexc("#6e5a44"))
    ctx.set_source(lg)
    ctx.fill()
    ctx.arc(392, top + 78, 16, 0, 2 * math.pi)
    ctx.set_source_rgba(*hexc("#c9b08c"))
    ctx.fill()
    ctx.arc(392, top + 78, 9, 0, 2 * math.pi)
    ctx.set_source_rgba(*hexc("#8f7556"))
    ctx.set_line_width(2)
    ctx.stroke()
    # Reeds on both sides
    reed_greens = [hexc(c) for c in ("#6f8c3e", "#829f4b", "#5c7834", "#93a95a")]
    for cx in (40, 110, 640, 690):
        for _ in range(16):
            x = cx + rnd.uniform(-30, 30)
            blade(ctx, x, top + 30 + rnd.uniform(0, 20), rnd.uniform(110, 230), rnd.uniform(-30, 30), 6,
                  rnd.choice(reed_greens))
    rock(ctx, 250, top + 18, 30, 20, "#8a8478")
    rock(ctx, 286, top + 22, 18, 12, "#9a9488")
    save(s, "scenery", "fg_lake.png")


def gen_fg_pier():
    h = SCN["layout"]["fg_h"]
    top = SCN["spots"]["pier"]["bank_top"]
    s, ctx = surface(W, h)
    rnd = random.Random(3)
    tl, tr = 120, 600   # deck edges at the far end
    bl, br = -120, 840  # deck edges at the bottom of the screen
    # Pilings under the far edge
    for x in (tl + 20, tr - 20, W / 2):
        ctx.rectangle(x - 9, top - 6, 18, 40)
        ctx.set_source_rgba(*hexc("#4e3b2a"))
        ctx.fill()
    # Deck
    ctx.move_to(tl, top)
    ctx.line_to(tr, top)
    ctx.line_to(br, h)
    ctx.line_to(bl, h)
    ctx.close_path()
    g = cairo.LinearGradient(0, top, 0, h)
    g.add_color_stop_rgba(0, *hexc("#b08a62"))
    g.add_color_stop_rgba(1, *hexc("#8c6744"))
    ctx.set_source(g)
    ctx.fill()
    # Boards converging toward the far end
    n = 12
    for i in range(1, n):
        t = i / n
        ctx.move_to(tl + (tr - tl) * t, top)
        ctx.line_to(bl + (br - bl) * t, h)
    ctx.set_source_rgba(*hexc("#5e4430", 0.6))
    ctx.set_line_width(2)
    ctx.stroke()
    # Cross gaps and nail dots
    for k in range(1, 6):
        y = top + (h - top) * (k / 6) ** 1.4
        f = (y - top) / (h - top)
        lx, rx = tl + (bl - tl) * f, tr + (br - tr) * f
        ctx.move_to(lx, y)
        ctx.line_to(rx, y)
        ctx.set_source_rgba(*hexc("#5e4430", 0.35))
        ctx.set_line_width(1.5)
        ctx.stroke()
    # Front edge board
    ctx.rectangle(tl - 6, top - 8, tr - tl + 12, 12)
    ctx.set_source_rgba(*hexc("#c49d72"))
    ctx.fill()
    # Rails along both sides
    for side in (-1, 1):
        x_far = tl if side < 0 else tr
        x_near = bl + 70 if side < 0 else br - 70
        for k in range(4):
            t = k / 3
            x = x_far + (x_near - x_far) * t
            y = top + (h - top) * t
            ph = 40 + 90 * t
            pw = 8 + 10 * t
            ctx.rectangle(x - pw / 2, y - ph, pw, ph + 4)
            ctx.set_source_rgba(*hexc("#7a5a3c"))
            ctx.fill()
        ctx.move_to(x_far, top - 40)
        ctx.line_to(x_near, h - 130)
        ctx.set_line_width(9)
        ctx.set_source_rgba(*hexc("#94704c"))
        ctx.stroke()
    # Lamp posts
    for lx, ly in SCN["spots"]["pier"]["lamps"]:
        ctx.rectangle(lx - 5, ly + 10, 10, top + 40 - ly)
        ctx.set_source_rgba(*hexc("#2f3336"))
        ctx.fill()
        ctx.move_to(lx - 16, ly - 12)
        ctx.line_to(lx + 16, ly - 12)
        ctx.line_to(lx + 11, ly + 12)
        ctx.line_to(lx - 11, ly + 12)
        ctx.close_path()
        ctx.set_source_rgba(*hexc("#f3e6b8"))
        ctx.fill()
        ctx.move_to(lx - 20, ly - 12)
        ctx.line_to(lx, ly - 26)
        ctx.line_to(lx + 20, ly - 12)
        ctx.close_path()
        ctx.set_source_rgba(*hexc("#2f3336"))
        ctx.fill()
    # Bucket and coiled rope on the deck
    bx, by = 520, h - 90
    ctx.move_to(bx - 26, by - 44)
    ctx.line_to(bx + 26, by - 44)
    ctx.line_to(bx + 20, by)
    ctx.line_to(bx - 20, by)
    ctx.close_path()
    ctx.set_source_rgba(*hexc("#5c8fb0"))
    ctx.fill()
    ctx.save()
    ctx.translate(bx, by - 44)
    ctx.scale(26, 7)
    ctx.arc(0, 0, 1, 0, 2 * math.pi)
    ctx.restore()
    ctx.set_source_rgba(*hexc("#3e6c8a"))
    ctx.fill()
    for r in (30, 22, 14):
        ctx.save()
        ctx.translate(170, h - 70)
        ctx.scale(r, r * 0.45)
        ctx.arc(0, 0, 1, 0, 2 * math.pi)
        ctx.restore()
        ctx.set_source_rgba(*hexc("#d8c08a"))
        ctx.set_line_width(0.25)
        ctx.stroke()
    save(s, "scenery", "fg_pier.png")


def draw_bobber(ctx, cx, cy, r, waterline=False):
    """Red-and-white bobber centered at (cx, cy) with radius r.
    With waterline=True only the part above cy + r*0.25 is drawn."""
    ctx.save()
    if waterline:
        ctx.rectangle(cx - r * 2, cy - r * 3, r * 4, r * 3 + r * 0.25)
        ctx.clip()
    ctx.rectangle(cx - r * 0.1, cy - r * 1.8, r * 0.2, r * 0.95)
    ctx.set_source_rgba(*hexc("#2d2d2d"))
    ctx.fill()
    g = cairo.RadialGradient(cx - r * 0.33, cy - r * 0.42, r * 0.08, cx, cy, r)
    g.add_color_stop_rgba(0, 1, 1, 1, 1)
    g.add_color_stop_rgba(1, *hexc("#d9d6cc"))
    ctx.arc(cx, cy, r, 0, 2 * math.pi)
    ctx.set_source(g)
    ctx.fill()
    g = cairo.RadialGradient(cx - r * 0.33, cy - r * 0.58, r * 0.08, cx, cy, r)
    g.add_color_stop_rgba(0, *hexc("#ff6b55"))
    g.add_color_stop_rgba(1, *hexc("#c0281d"))
    ctx.arc(cx, cy, r, math.pi, 2 * math.pi)
    ctx.close_path()
    ctx.set_source(g)
    ctx.fill()
    ctx.rectangle(cx - r, cy - r * 0.08, 2 * r, r * 0.16)
    ctx.set_source_rgba(*hexc("#2d2d2d", 0.5))
    ctx.fill()
    soft_ellipse(ctx, cx - r * 0.38, cy - r * 0.46, r * 0.3, r * 0.17, (1, 1, 1, 0.9), 6)
    ctx.restore()


def gen_props():
    # Bobber 64x80: stem, red cap, white base, highlight
    s, ctx = surface(64, 80)
    draw_bobber(ctx, 32, 50, 24)
    save(s, "props", "bobber.png")

    # Lily pads (two variants), 120x70
    for k, has_flower in enumerate((False, True)):
        s, ctx = surface(120, 70)
        ctx.save()
        ctx.translate(60, 36)
        ctx.scale(54, 28)
        ctx.move_to(0, 0)
        ctx.arc(0, 0, 1, -0.95 + 0.3 * k, -1.35 + 0.3 * k + 2 * math.pi)
        ctx.close_path()
        ctx.restore()
        g = cairo.RadialGradient(60, 36, 4, 60, 36, 54)
        g.add_color_stop_rgba(0, *hexc("#7fb35a"))
        g.add_color_stop_rgba(1, *hexc("#3f7a3c"))
        ctx.set_source(g)
        ctx.fill()
        ctx.set_source_rgba(*hexc("#2f5f2c", 0.35))
        ctx.set_line_width(1.5)
        for i in range(7):
            a = i * 2 * math.pi / 7 + 0.3
            ctx.move_to(60, 36)
            ctx.line_to(60 + math.cos(a) * 46, 36 + math.sin(a) * 24)
        ctx.stroke()
        if has_flower:
            for i in range(8):
                a = i * 2 * math.pi / 8
                ctx.save()
                ctx.translate(70 + math.cos(a) * 8, 30 + math.sin(a) * 4)
                ctx.rotate(a)
                ctx.scale(10, 5)
                ctx.arc(0, 0, 1, 0, 2 * math.pi)
                ctx.restore()
                ctx.set_source_rgba(*hexc("#fbe3ee"))
                ctx.fill()
            ctx.arc(70, 29, 5, 0, 2 * math.pi)
            ctx.set_source_rgba(*hexc("#f2c14e"))
            ctx.fill()
        save(s, "props", f"lilypad_{k}.png")


def gen_icons():
    """App icons: a full icon plus Android adaptive foreground/background (432px)."""
    def background(ctx, size):
        hz = size * 0.46
        g = cairo.LinearGradient(0, 0, 0, hz)
        g.add_color_stop_rgba(0, *hexc("#7ec3ec"))
        g.add_color_stop_rgba(1, *hexc("#ffd9b0"))
        ctx.rectangle(0, 0, size, hz)
        ctx.set_source(g)
        ctx.fill()
        soft_ellipse(ctx, size * 0.72, hz * 0.62, size * 0.2, size * 0.2, (1, 0.95, 0.8, 0.6))
        ctx.arc(size * 0.72, hz * 0.62, size * 0.07, 0, 2 * math.pi)
        ctx.set_source_rgba(1, 0.96, 0.82, 1)
        ctx.fill()
        rnd = random.Random(2)
        ctx.set_source_rgba(*hexc("#4f8a5a"))
        x = -20
        while x < size + 20:
            r = rnd.uniform(size * 0.04, size * 0.07)
            ctx.arc(x, hz - r * 0.4, r, 0, 2 * math.pi)
            ctx.close_path()
            x += r * 1.2
        ctx.rectangle(0, hz - size * 0.03, size, size * 0.03)
        ctx.fill()
        g = cairo.LinearGradient(0, hz, 0, size)
        g.add_color_stop_rgba(0, *hexc("#8fc8d8"))
        g.add_color_stop_rgba(1, *hexc("#2c7894"))
        ctx.rectangle(0, hz, size, size - hz)
        ctx.set_source(g)
        ctx.fill()

    def bobber(ctx, size, cx, cy, scale):
        for i, rr in enumerate((0.36, 0.26, 0.17)):
            ctx.save()
            ctx.translate(cx, cy + size * 0.02)
            ctx.scale(size * rr, size * rr * 0.32)
            ctx.arc(0, 0, 1, 0, 2 * math.pi)
            ctx.restore()
            ctx.set_source_rgba(1, 1, 1, 0.25 + 0.2 * i)
            ctx.set_line_width(size * 0.012)
            ctx.stroke()
        draw_bobber(ctx, cx, cy, 24 * scale, waterline=True)

    # Full icon (also used as the project icon and Android's legacy icon)
    n = 512
    s, ctx = surface(n, n)
    r = n * 0.22
    ctx.new_sub_path()
    ctx.arc(n - r, r, r, -math.pi / 2, 0)
    ctx.arc(n - r, n - r, r, 0, math.pi / 2)
    ctx.arc(r, n - r, r, math.pi / 2, math.pi)
    ctx.arc(r, r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()
    ctx.clip()
    background(ctx, n)
    bobber(ctx, n, n * 0.5, n * 0.68, n / 64 * 0.42)
    save(s, "ui", "icon.png")

    # Adaptive icon layers: Android crops them into circles, squircles, etc.
    n = 432
    s, ctx = surface(n, n)
    background(ctx, n)
    save(s, "ui", "icon_background.png")
    s, ctx = surface(n, n)
    bobber(ctx, n, n * 0.5, n * 0.6, n / 64 * 0.3)
    save(s, "ui", "icon_foreground.png")


if __name__ == "__main__":
    gen_fish()
    gen_far_hills()
    gen_near_trees()
    gen_fg_pond()
    gen_fg_lake()
    gen_fg_pier()
    gen_props()
    gen_icons()
