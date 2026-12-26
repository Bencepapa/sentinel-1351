"""The second display's still parts (VDC, 80 columns), and the tables v2.asm draws by.

The VDC's RAM (16 KB) as the boot code fills it (blob()):
  $0000  the game's screen: 80 x 25 characters, $0800 its attributes
  $1000  the title's screen (keys, map legend), $1800 its attributes
  $2000  the character set the KERNAL copied there; ours replace codes $B0-$F7
         (reversed graphics nobody needs), and codes $80-$87 hold the words
         that v2.asm lets the VDC copy (V2WORDS)

The map is drawn with cells of 4 x 3 characters. A cell's inside is 3 x 2: the icon takes two
characters of one row, the ship's or the target's mark two of the other. The icons keep to the
map's outer side, so the four sectors around the middle leave the planet its own 3 x 3
characters (issue #1: it was cut by squadrons, and they changed colour with it).
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
GAME, TITLE, ATTR = 0x0000, 0x1000, 0x0800
FONT = 0x2000

# attribute colours (RGBI)
BLACK, DGRAY, DBLUE, BLUE, DGREEN, GREEN, DCYAN, CYAN = range(8)
DRED, RED, DPURPLE, PURPLE, BROWN, YELLOW, LGRAY, WHITE = range(8, 16)
BLINK = 0x10

MAPX, MAPY = 3, 2           # the grid's top left character
CELLW, CELLH = 4, 3
COLS, ROWS = 10, 6
PANEL = 46                  # the right half's first column

WORDS = ['OK', 'LOW', 'DOWN', 'SAFE', 'SIEGE', 'LOST']
LEVELS = ['SKIRMISH', 'ASSAULT', 'BATTLE', 'INVASION', 'ARMAGEDDON']
SYSTEMS = ['PHASOR CANNONS', 'LONG RANGE SCANNER', 'SHORT RANGE SCANNER', 'STELLAR GRID',
           'AUTOMATIC TRACKING COMPUTER', 'HYPERSPACE COORDINATOR', 'LONG RANGE SCAN SEQUENCER',
           'COMMUNICATIONS MODULE']


def code(ch):
    ch = ch.upper()
    return ord(ch) - 64 if '@' <= ch <= 'Z' else ord(ch)


# ---- characters -------------------------------------------------------------------
def double(nibble):
    return sum(3 << (6 - 2 * b) for b in range(4) if nibble & (8 >> b))


ICONS = [       # the game's own glyphs ($66-$6A), twice as wide; then two marks of ours
    ('FRBASE', [0x00, 0x18, 0x7E, 0xE7, 0xFF, 0x7E, 0x3C, 0x00]),
    ('ENBASE', [0x00, 0x3C, 0x7E, 0xE7, 0xFF, 0x7E, 0x3C, 0x00]),
    ('SQ1', [0x00, 0x00, 0x08, 0x1C, 0x08, 0x00, 0x00, 0x00]),
    ('SQ2', [0x00, 0x20, 0x70, 0x20, 0x00, 0x04, 0x0E, 0x04]),
    ('SQ3', [0x10, 0x38, 0x10, 0x02, 0x07, 0x42, 0xE0, 0x40]),
    ('SHIP', [0x00, 0x00, 0x18, 0x18, 0x3C, 0x7E, 0x42, 0x00]),
    ('TARGET', [0x00, 0x66, 0x42, 0x00, 0x00, 0x42, 0x66, 0x00]),
    ('BLANK', [0] * 8),
]
CH = 0xB0


def characters():
    """(codes by name, the bytes of characters $B0...)."""
    names, chars = {}, []

    def add(name, rows):
        names[name] = CH + len(chars)
        chars.append(bytes(rows) + bytes(8))
    V, H = 0x18, 0xFF
    add('V', [V] * 8)
    add('H', [0, 0, 0, H, 0, 0, 0, 0])
    for name, up, down, left, right in (
            ('X', 1, 1, 1, 1), ('TL', 0, 1, 0, 1), ('TR', 0, 1, 1, 0), ('BL', 1, 0, 0, 1), ('BR', 1, 0, 1, 0),
            ('TT', 0, 1, 1, 1), ('TB', 1, 0, 1, 1), ('TW', 1, 1, 0, 1), ('TE', 1, 1, 1, 0)):
        mid = (0xF8 if left else 0) | (0x1F if right else 0)
        add(name, [V * up] * 3 + [mid | V] + [V * down] * 4)
    for name, rows in ICONS:
        add(name, [double(b >> 4) for b in rows])
        add(name + '2', [double(b & 15) for b in rows])
    names['PLANET'] = CH + len(chars)
    ref = os.path.join(HERE, '..', 'c128-map', 'ref')
    frames = open(os.path.join(ref, 'planet-sprites.bin'), 'rb').read()[:256] + \
        open(os.path.join(ref, 'planet-sprite-3d.bin'), 'rb').read()[:64]
    # five frames of 24 x 21 pixels -> 5 x 9 characters (the ones that are alike are kept: 9 a frame)
    planet = []
    for f in range(5):
        sprite = frames[f * 64:f * 64 + 63]
        for cy in range(3):
            for cx in range(3):
                planet.append(bytes(sprite[r * 3 + cx] if 0 <= r < 21 else 0
                                    for r in range(cy * 8 - 1, cy * 8 + 7)) + bytes(8))
    return names, chars, planet


# ---- the two screens ----------------------------------------------------------------
class Screen:
    def __init__(self, colour=LGRAY):
        self.ch = bytearray([32] * 2000)
        self.at = bytearray([colour] * 2000)

    def put(self, x, y, chars, colour):
        assert 0 <= x and x + len(chars) <= 80 and 0 <= y < 25, (x, y, chars)
        o = y * 80 + x
        self.ch[o:o + len(chars)] = bytes(chars)
        self.at[o:o + len(chars)] = bytes([colour] * len(chars))

    def text(self, x, y, s, colour=LGRAY):
        self.put(x, y, [code(c) for c in s], colour)


def heading(s, names, x, y, text, width):
    s.text(x, y, text, YELLOW)
    s.put(x + len(text) + 1, y, [names['H']] * (width - len(text) - 1), BROWN)


NUMBERS = [     # (label, x, y, value's column, HUD offset from $4800 or None, digits or the count's index)
    ('SHIELDS', PANEL, 12, 56, 0x32, 2), ('ENERGY', PANEL, 13, 56, 0x3E, 4),
    ('PROTONS', PANEL + 17, 12, 74, 0x5A, 2), ('TARGETS', PANEL + 17, 13, 74, 0x75, 2),
    ('SECTOR', PANEL, 14, 56, 'S1', 2), (None, 0, 14, 59, 'S2', 2),
    ('TIME', PANEL + 17, 14, 74, 0x4A, 2), (None, 0, 14, 77, 0x4D, 2),
    ('ENEMY SHIPS', PANEL, 17, 58, None, 0), ('SQUADRONS', PANEL, 18, 58, None, 1),
    ('ENEMY BASES', PANEL + 17, 17, 76, None, 2), ('OWN BASES', PANEL + 17, 18, 76, None, 3),
]
SYSX = 74
MSGX, MSGY = 20, 23
PLATX, PLATY = PANEL + 10, 19
LEVX, LEVY = PANEL + 24, 19


def game_screen(names):
    s = Screen()
    s.text(3, 0, 'SENTINEL 128', WHITE)
    s.text(17, 0, 'TACTICAL DISPLAY', LGRAY)
    for c in range(COLS):
        s.text(MAPX + c * CELLW + 1, 1, '%02d' % (c + 1), DCYAN)
    for r in range(ROWS):
        s.text(0, MAPY + r * CELLH + 1, '%02d' % (r + 1), DCYAN)
    w, h = COLS * CELLW, ROWS * CELLH
    for y in range(h + 1):
        for x in range(w + 1):
            vert, hor = x % CELLW == 0, y % CELLH == 0
            if not (vert or hor):
                continue
            if vert and hor:
                n = {(0, 0): 'TL', (w, 0): 'TR', (0, h): 'BL', (w, h): 'BR'}.get((x, y)) or \
                    ('TT' if y == 0 else 'TB' if y == h else 'TW' if x == 0 else 'TE' if x == w else 'X')
            else:
                n = 'V' if vert else 'H'
            s.put(MAPX + x, MAPY + y, [names[n]], BROWN)
    heading(s, names, PANEL, 2, 'SHIP SYSTEMS', 33)
    for i, n in enumerate(SYSTEMS):
        s.text(PANEL, 3 + i, n, LGRAY)
    for label, x, y, vx, src, n in NUMBERS:
        if label:
            s.text(x, y, label, CYAN)
        digits = 3 if src is None else n
        s.at[y * 80 + vx:y * 80 + vx + digits] = bytes([WHITE] * digits)
    s.text(58, 14, '.', WHITE)
    s.text(76, 14, ':', WHITE)
    heading(s, names, PANEL, 16, 'STAR CLUSTER', 33)
    s.text(PANEL, 19, 'JARALOBA', CYAN)
    s.text(PANEL + 17, 19, 'LEVEL', CYAN)
    heading(s, names, 3, 22, 'COMMUNICATIONS', 76)
    for x in range(MSGX, MSGX + 40):
        s.at[MSGY * 80 + x] = WHITE
    return s


KEYS = [
    ('MOUSE / JOYSTICK PORT 2', 'AIM AND STEER'),
    ('LEFT BUTTON / FIRE', 'PHASORS, SELECT, DEFLECTOR'),
    ('RIGHT BUTTON / C=', 'SECTOR MAP'),
    ('BOTH BUTTONS / SPACE', 'PROTON TORPEDO'),
    ('A', 'TRACKING COMPUTER'),
    ('W', 'THRUST (HOLD, TAKES ENERGY)'),
    ('E', 'NEW / ORIGINAL LOOK'),
    ('F1', 'PAUSE'),
    ('F3', 'SKIP THE REPAIR REPORT'),
    ('F5', 'DIFFICULTY, LOOK, SPEED'),
    ('F7', 'START / ABANDON THE MISSION'),
]


def title_screen(names):
    s = Screen()
    s.text(3, 1, 'SENTINEL 128', WHITE)
    s.text(17, 1, 'VERSION 2.0', LGRAY)
    heading(s, names, 3, 3, 'CONTROLS', 40)
    y = 4
    for key, what in KEYS:
        s.text(3, y, key, CYAN)
        s.text(28, y, what, LGRAY)
        y += 1
    heading(s, names, 3, 16, 'THE SECOND DISPLAY', 73)
    s.text(3, 17, 'THIS SCREEN SHOWS THE STAR CLUSTER WHILE YOU FLY: EVERY SQUADRON AND', LGRAY)
    s.text(3, 18, 'MOTHERSHIP, YOUR SHIP\'S SYSTEMS AND THE MESSAGES. IT IS ALWAYS CURRENT,', LGRAY)
    s.text(3, 19, 'ALSO WHEN THE SECTOR MAP IS CLOSED.', LGRAY)
    heading(s, names, 57, 3, 'MAP LEGEND', 19)
    for i, (n, c, label) in enumerate((('SHIP', WHITE, 'YOUR SHIP'), ('TARGET', YELLOW, 'CURSOR, TARGET'), ('SQ1', LGRAY, 'HUNTERS'),
                                       ('SQ2', GREEN, 'TYPE 2 SQUADRON'), ('SQ3', PURPLE, 'TYPE 3 SQUADRON'),
                                       ('FRBASE', BLUE, 'FRIENDLY BASE'), ('ENBASE', RED, 'ENEMY BASE'))):
        s.put(57, 4 + i, [names[n], names[n] + 1], c)
        s.text(60, 4 + i, label, LGRAY)
    for cy in range(3):
        s.put(57, 12 + cy, [names['PLANET'] + cy * 3 + i for i in range(3)], CYAN)
    s.text(61, 13, 'JARALOBA', LGRAY)
    s.text(3, 22, 'ORIGINAL GAME BY BRYAN BRANDENBURG, 1984 SYNAPSE SOFTWARE', DCYAN)
    s.text(3, 23, 'C128 PORT BY BURWOR 2026', DCYAN)
    return s


# ---- what the boot code and v2.asm get ----------------------------------------------
WORDCODE = 0x80


def blob():
    """[(VDC address, bytes)], everything the boot code writes."""
    names, chars, planet = characters()
    game, title = game_screen(names), title_screen(names)
    assert CH + len(chars) + len(planet) <= 0x100, 'too many characters'
    words = b''.join(bytes(code(c) for c in w.ljust(6)) for w in WORDS) + \
        b''.join(bytes(code(c) for c in w.ljust(10)) for w in LEVELS)
    assert len(words) <= 128
    return [(ATTR, bytes(game.at)), (TITLE + ATTR, bytes(title.at)), (GAME, bytes(game.ch)), (TITLE, bytes(title.ch)),
            (FONT + CH * 16, b''.join(chars + planet)), (FONT + WORDCODE * 16, words)]


def tables(sector):
    """The assembler text for v2.asm; sector: the HUD offset of the sector's five characters."""
    names, chars, planet = characters()
    lines = []

    def const(n, v):
        lines.append(f'{n} = {v}')

    def table(n, values):
        lines.append(f'{n}: .BYTE ' + ','.join(str(v) for v in values))
    for n, _ in ICONS:
        const('V2' + n, names[n])
    const('V2PLCH', names['PLANET'])
    const('V2WORDSH', (FONT + WORDCODE * 16) >> 8)
    const('V2LEVELS', 6 * len(WORDS))
    const('V2MSGAT', GAME + MSGY * 80 + MSGX)
    const('V2PLAT', GAME + PLATY * 80 + PLATX)
    const('V2LEVAT', GAME + LEVY * 80 + LEVX)
    # v2.asm's items: 0-59 the sectors, 60 a new round, then
    item = 61
    for n, count in (('SYS', 8), ('NUM', len(NUMBERS)), ('MSG', 5), ('PLA', 3), ('WRD', 3), ('ITEMS', 0)):
        const('V2' + n, item)
        item += count
    # the icons on the map's outer side: left half column 1, right half column 2; upper half
    # row 1, lower half row 2; the marks in the cell's other row
    table('V2COL', [MAPX + c * CELLW + (1 if c < COLS // 2 else 2) for c in range(COLS)])
    icon = [GAME + 80 * (MAPY + r * CELLH + (1 if r < ROWS // 2 else 2)) for r in range(ROWS)]
    mark = [GAME + 80 * (MAPY + r * CELLH + (2 if r < ROWS // 2 else 1)) for r in range(ROWS)]
    system = [GAME + 80 * (3 + i) + SYSX for i in range(8)]
    planet_at = [GAME + 80 * (MAPY + 3 * CELLH - 1 + i) + MAPX + 5 * CELLW - 1 for i in range(3)]
    value = [GAME + 80 * y + vx for _, _, y, vx, _, _ in NUMBERS]
    for n, at in (('V2I', icon), ('V2M', mark), ('V2S', system), ('V2P', planet_at), ('V2N', value)):
        suffix = ('VLO', 'VHI') if n in ('V2P', 'V2N') else ('LO', 'HI')
        table(n + suffix[0].replace('VLO', 'VL'), [v & 255 for v in at])
        table(n + suffix[1].replace('VHI', 'VH'), [v >> 8 for v in at])
    table('V2NN', [0x80 if src is None else n for _, _, _, _, src, n in NUMBERS])
    where = {'S1': sector, 'S2': sector + 3}
    table('V2NSL', [n if src is None else where.get(src, src) for _, _, _, _, src, n in NUMBERS])
    return '\n'.join(lines) + '\n'


if __name__ == '__main__':
    print(tables(0x67))
    print(sum(len(d) for _, d in blob()), 'bytes for the VDC')
