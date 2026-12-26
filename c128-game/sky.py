"""The sky's data (sky.asm): the sun's and the planet's shapes, the view's colours.

  image(code, menu)   bank 1 from SKYB1: what V2SKY copies into the fighters' shape slots (code,
                sun, planet), then the two tables of the view's colour RAM
                the planet's pictures (SKYPB) and the sectors' records (SKYSB);
                the level menu's three pages (MENUB1, menu.asm);
                last the frame's code and its picture, 16 times as the planet has 16 (FRAMEB1, FRAMEPB)
"""

import math

SKYB1, SKYDC, SKYPB, SKYSB, MENUB1, FRAMEB1, FRAMEPB, SKYEND = 0x9400, 0x9800, 0x9E00, 0xA600, 0xA800, 0xAB00, 0xAE00, 0xB200
VIEW, CELLS = 3 * 40, 15 * 40       # the 3D view's rows 3-17
CODE = 10                           # slots; then the sun's 4 and the planet's 1


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def sun():
    """2 x 2 multicolour sprites: 24 x 42 cells, each 4 x 2 pixels on the screen. Yellow (the
    sprite's own colour) goes over into red ($D026), and that into the sky, by dithering."""
    cells = [[0] * 24 for _ in range(42)]
    for y in range(42):
        for x in range(24):
            r = math.hypot((x - 11.5) * 4, (y - 20.5) * 2)
            t = (BAYER[y & 3][x & 3] + .5) / 16
            cells[y][x] = 2 if (30 - r) / 12 > t else 3 if (42 - r) / 11 > t else 0
    out = []
    for sy in (0, 21):
        for sx in (0, 12):
            out.append(bytes(sum(cells[sy + y][sx + 4 * b + p] << (6 - 2 * p) for p in range(4))
                             for y in range(21) for b in range(3)) + b'\0')
    return out


def grays():
    """The colour RAM of the view (issue #6): the stars dark gray around the vanishing point,
    then gray and light gray, white outside. A star needs no work for it: its pixels have the
    value that takes the colour RAM's colour."""
    out = []
    for row in range(15):
        for col in range(40):
            r = math.hypot((col - 19.5) * 8, (row + 3 - 12.4) * 8 * 1.15)
            out.append(1 if col < 4 or col > 35 else 11 if r < 34 else 12 if r < 66 else 15 if r < 104 else 1)
    return bytes(out)


def planet(side):
    """The planet Jaraloba: 16 pictures of a turn, 12 x 21 multicolour cells, drawn like the sun:
    cyan (the sprite's colour) goes over into blue ($D025) by dithering, the night side's rim
    into the dark.
    Lit from the sun's side: 0 left, 1 right. Land and sea: a few round patches on the sphere."""
    land = [(0.3, 0.35, .62), (1.0, -.15, .5), (2.2, .5, .55), (2.7, -.45, .6), (3.9, .1, .7),
            (4.9, -.6, .45), (5.3, .45, .5), (5.9, -.2, .35)]      # longitude, latitude, radius
    spots = [(math.cos(b) * math.cos(a), math.sin(b), math.cos(b) * math.sin(a), math.cos(r)) for a, b, r in land]
    lx, ly, lz = (-.72 if side == 0 else .72), -.38, .58
    out = []
    for frame in range(16):
        turn = frame * math.pi / 8
        rows = []
        for y in range(21):
            row = []
            for x in range(12):
                dx, dy = (x - 5.5) * 4 / 20.6, (y - 10) * 2 / 20.6
                rr = dx * dx + dy * dy
                if rr > 1:
                    row.append(0)
                    continue
                dz = math.sqrt(1 - rr)
                px, pz = dx * math.cos(turn) - dz * math.sin(turn), dx * math.sin(turn) + dz * math.cos(turn)
                solid = any(px * a + dy * b + pz * c > r for a, b, c, r in spots)
                light = max(0, dx * lx + dy * ly + dz * lz) * (1.25 if solid else .62)
                t = (BAYER[y & 3][x & 3] + .5) / 16
                row.append(2 if (light - .4) / .5 > t else 1 if (light + .3) / .34 > t else 0)
            rows.append(row)
        out.append(bytes(sum(rows[y][4 * b + p] << (6 - 2 * p) for p in range(4))
                         for y in range(21) for b in range(3)) + b'\0')
    return out


def records():
    """A sector's 8 bytes (SKREC): the sun's x at first (sprite coordinates, the view is 56-311),
    the planet's x and y (y: added to the sun's, from 93), its bit if it is in sight, the same if it is large,
    and the sun's side of it. The planet is between columns 4 and 5, rows 2 and 3; the sun is
    anywhere, but clear of it."""
    sun_x = [200, 184, 160, 72, 71, 200, 200, 120, 96, 80]
    out = bytearray()
    for row in range(6):
        for col in range(10):
            near = col in (4, 5) and row in (2, 3)
            seen = 3 <= col <= 6 and 1 <= row <= 4
            x = {3: 240, 4: 204 if near else 220, 5: 72 if near else 92, 6: 72}.get(col, 0)
            y = (9 if row == 2 else 0) if near else {1: 32, 2: 22, 3: 8, 4: 0}.get(row, 0)
            out += bytes([sun_x[col], x, y, 16 * seen, 16 * near, col >= 5, 0, 0])
    return bytes(out)


def frame():
    """The dashed rectangle around a group in an approach (frame.asm), 24 x 21 pixels, one colour."""
    across, down = 0b111100111100001111001111, '111100111000111001111'
    rows = [across if y in (0, 20) else (1 << 23 | 1) if down[y] == '1' else 0 for y in range(21)]
    return b''.join(row.to_bytes(3, 'big') for row in rows) + b'\0'


def image(code, menu, frame_code):
    assert len(code) <= CODE * 64, f'sky.asm is {len(code) - CODE * 64} bytes too long'
    left, right = planet(0), planet(1)
    slots = code.ljust(CODE * 64, b'\0') + b''.join(sun() + left[:1])
    assert len(slots) == 15 * 64
    out = bytearray(SKYEND - SKYB1)
    out[:960] = slots
    for at, table in ((SKYDC, grays()), (SKYDC + 0x300, bytes([1]) * CELLS)):
        out[at - SKYB1 + VIEW:at - SKYB1 + VIEW + CELLS] = table
    out[SKYPB - SKYB1:SKYSB - SKYB1] = b''.join(left + right)
    out[SKYSB - SKYB1:SKYSB - SKYB1 + 480] = records()
    assert len(menu) <= 704, f'menu.asm is {len(menu) - 704} bytes too long'
    out[MENUB1 + 1 - SKYB1:MENUB1 + 1 - SKYB1 + len(menu)] = menu     # (it runs at $6001)
    assert len(frame_code) <= FRAMEPB - FRAMEB1
    out[FRAMEB1 - SKYB1:FRAMEB1 - SKYB1 + len(frame_code)] = frame_code
    out[FRAMEPB - SKYB1:] = frame() * 16
    assert len(out) == SKYEND - SKYB1
    return bytes(out)
