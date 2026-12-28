#!/usr/bin/env python3
"""Draws the fork's Android icons and in-app logo: a white check mark on green.

Own artwork, nothing of it comes from Vikunja's logo, which a fork that
distributes builds must not use (NOTICE.md, "Name and logo"). Needs Python's
standard library only. Overwrites the files in the app:

    python3 -I branding/fork/build_icons.py
"""
import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RES = os.path.join(ROOT, 'app/android/app/src/main/res')
LOGO = os.path.join(ROOT, 'app/assets/branding')

GREEN = (0x13, 0x79, 0x5B)
WHITE = (255, 255, 255)
# Android's densities as multiples of mdpi.
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}

# PNG colour types.
RGB, GREY_ALPHA, RGBA = 2, 4, 6

# The check mark in dp of the adaptive icon's 108 dp layer, inside the 66 dp
# circle no launcher mask cuts into.
CHECK = ((37.0, 55.5), (48.5, 67.0), (71.5, 42.0))
CHECK_WIDTH = 8.5
LAYER = 108.0
# What a launcher shows of the layer at most; the other icons show that part.
VISIBLE = 72.0


def png(path, size, colour_type, pixel):
    """Writes a square PNG; pixel(x, y) gives the bytes of one pixel."""
    rows = b''.join(b'\0' + b''.join(bytes(pixel(x + 0.5, y + 0.5)) for x in range(size)) for y in range(size))

    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))

    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, colour_type, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(rows, 9)) + chunk(b'IEND', b''))


def coverage(distance):
    """How much of a pixel a shape covers whose edge is this far away, in pixels; inside is negative."""
    return min(1.0, max(0.0, 0.5 - distance))


def to_segment(x, y, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    along = min(1.0, max(0.0, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy)))
    return math.hypot(x - a[0] - along * dx, y - a[1] - along * dy)


def check(points, width):
    """The coverage of a line with round ends and corners through the points, all in pixels."""
    pairs = list(zip(points, points[1:]))
    return lambda x, y: coverage(min(to_segment(x, y, a, b) for a, b in pairs) - width / 2)


def layer_check(size, shown=LAYER):
    """The check mark on an icon of size pixels that shows the layer's middle shown dp."""
    scale, offset = size / shown, (LAYER - shown) / 2
    return check([((x - offset) * scale, (y - offset) * scale) for x, y in CHECK], CHECK_WIDTH * scale)


def rounded_square(size, side, radius):
    """The coverage of a centred square with round corners; radius side / 2 makes it a circle."""
    def shape(x, y):
        dx, dy = (abs(v - size / 2) - side / 2 + radius for v in (x, y))
        return coverage(math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - radius)
    return shape


def badge(size, shape, mark):
    """White mark on a green shape on transparency."""
    def pixel(x, y):
        white = mark(x, y)
        return (*(round(g + (w - g) * white) for g, w in zip(GREEN, WHITE)), round(255 * shape(x, y)))
    return pixel


def main():
    for density, factor in DENSITIES.items():
        drawable, mipmap = (os.path.join(RES, f'{kind}-{density}') for kind in ('drawable', 'mipmap'))

        layer = round(LAYER * factor)
        mark = layer_check(layer)
        png(f'{drawable}/ic_launcher_background.png', layer, RGB, lambda x, y: GREEN)
        png(f'{drawable}/ic_launcher_foreground.png', layer, RGBA,
            lambda x, y, mark=mark: (*WHITE, round(255 * mark(x, y))))
        png(f'{drawable}/ic_launcher_monochrome.png', layer, GREY_ALPHA,
            lambda x, y, mark=mark: (255, round(255 * mark(x, y))))

        # Android 7, which has no adaptive icons.
        launcher = round(48 * factor)
        png(f'{mipmap}/ic_launcher.png', launcher, RGBA,
            badge(launcher, rounded_square(launcher, launcher * 0.92, launcher * 0.2), layer_check(launcher, VISIBLE)))

        # The status bar takes the shape from the alpha channel alone.
        status = round(24 * factor)
        line = check([(x * factor, y * factor) for x, y in ((4.0, 12.5), (9.5, 18.0), (20.0, 6.5))], 3.2 * factor)
        png(f'{drawable}/ic_notification.png', status, RGBA, lambda x, y, line=line: (*WHITE, round(255 * line(x, y))))

    for folder, size in (('', 72), ('2.0x', 144), ('3.0x', 216)):
        png(os.path.join(LOGO, folder, 'logo.png'), size, RGBA,
            badge(size, rounded_square(size, size, size / 2), layer_check(size, VISIBLE)))


if __name__ == '__main__':
    main()
