"""Haven level designs, carved-tunnel style (like the hand-made Level1-5).
Run:  python tools/levelkit/levels.py Levels        (--show prints maps; add names to build only those)

How a level is built: start from solid rock, carve rooms / caves / paths in ROUTE ORDER (each leaves a
hidden waypoint for the bot), finalize() outlines everything with 1-tile walls, then hazards go onto the
tunnel surfaces. Path widths: 3 = squeeze, 5 = normal, 7 = wide. Coordinates are 32px cells, y down.
Physics budget: one launch ~23 cells up; touching anything refills the launch; red contact = 1200px/s shove
(never put red where it blocks a narrow tunnel or near the flag); glass needs cracks + speed, or a cannon.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen import Grid, to_tscn


# ======================================================================== basics (no hazards)
def burrow():
    g = Grid(110, 72)
    g.room(3, 54, 14, 62)
    g.path([(14, 60), (30, 60)], 3)
    g.path([(30, 60), (44, 46)], 5)
    g.room(42, 38, 58, 50)
    g.path([(55, 38), (55, 22)], 3)
    g.cave(66, 18, 11, 6)
    g.path([(74, 22), (88, 36)], 5)
    g.room(86, 36, 100, 48)
    g.path([(94, 48), (94, 58)], 3)
    g.room(86, 58, 104, 66)
    g.finalize()
    g.solid(46, 46, 49, 46); g.solid(52, 42, 55, 42)
    g.on_floor(6, 'P', 54); g.on_floor(100, 'F', 58)
    g.arrow(10, 58, 'r')
    return g


def ricochet():
    """Spikes + blue magnet + glass + heal: take a crack on purpose, smash the gate, heal after."""
    g = Grid(62, 100)
    g.room(4, 86, 18, 96)
    g.path([(11, 86), (11, 70)], 5)
    g.path([(11, 70), (26, 56)], 5)
    g.room(22, 40, 40, 58)
    g.path([(36, 40), (36, 26)], 3)
    g.path([(36, 26), (26, 16)], 5); g.path([(36, 26), (46, 16)], 5)     # fork around a wedge
    g.path([(26, 16), (36, 6)], 5); g.path([(46, 16), (36, 6)], 5)
    g.path([(36, 6), (52, 6)], 3)
    g.room(50, 2, 58, 10)
    g.finalize()
    g.solid(22, 52, 27, 52); g.solid(34, 47, 40, 47)
    g.spike_floor(30, 39, 50, 58); g.on_floor(24, 's', 44)
    g.spike_lwall(19, 29, 11, 19)                       # left branch: spiky outer wall
    g.wall_to(37, 12, 41, 20, 'B')                      # right branch: wedge pulls you in
    g.spike_ceiling(40, 43, 4, 6); g.plug(46, 5, 46, 7)
    g.on_floor(54, 's', 2)
    g.on_floor(8, 'P', 86); g.on_floor(56, 'F', 2)
    return g


def undertow():
    """Long descent, a glass wall in the cave (spike floor gives the crack), red pad to start the climb."""
    g = Grid(100, 80)
    g.room(3, 3, 14, 11)
    g.path([(14, 9), (30, 25)], 5)
    g.path([(30, 25), (16, 39)], 5)
    g.path([(16, 39), (40, 63)], 5)
    g.cave(52, 64, 18, 7)
    g.path([(68, 64), (76, 64)], 3)
    g.path([(76, 64), (76, 28)], 5)
    g.path([(76, 28), (88, 16)], 5)
    g.room(84, 6, 96, 16)
    g.finalize()
    g.spike_rwall(20, 31, 26, 34)
    g.spike_floor(36, 43, 60, 72)
    g.solid(44, 66, 46, 71); g.plug(51, 56, 51, 72); g.on_floor(55, 's', 57)
    g.solid(58, 63, 60, 71)
    g.wall_to(74, 65, 78, 67, 'R')
    g.solid(77, 44, 78, 44); g.solid(74, 36, 75, 36)
    g.on_floor(90, 's', 6)
    g.on_floor(5, 'P', 3); g.on_floor(92, 'F', 6)
    g.arrow(12, 7, 'dr')
    return g


def spike_alley():
    g = Grid(130, 60)
    g.room(3, 40, 13, 48)
    g.path([(13, 46), (40, 46)], 5)
    g.room(40, 36, 56, 50)
    g.path([(56, 38), (70, 24)], 5)
    g.path([(70, 24), (100, 24)], 5)
    g.room(100, 16, 116, 30)
    g.path([(112, 16), (112, 6)], 3)
    g.room(104, 2, 124, 8)
    g.finalize()
    for a, b in [(17, 21), (28, 32)]: g.spike_ceiling(a, b, 43, 44)
    g.spike_floor(41, 55, 40, 50)
    g.solid(45, 47, 46, 50); g.solid(51, 44, 52, 50); g.on_floor(45, 's', 40)
    g.spike_floor(76, 80, 25, 27); g.spike_ceiling(88, 92, 21, 23)
    g.on_floor(84, 's', 22)
    g.spike_floor(104, 110, 20, 30); g.on_floor(114, 's', 20)
    g.on_floor(5, 'P', 40); g.on_floor(120, 'F', 2)
    return g


def thorn_tunnels():
    """Spikes, healing, a blue patch in the cave and a red pad under the last shaft."""
    g = Grid(120, 60)
    g.room(3, 8, 13, 16)
    g.path([(13, 14), (28, 14)], 5)
    g.path([(28, 14), (28, 34)], 5)
    g.room(18, 34, 40, 44)
    g.path([(40, 40), (60, 40)], 3)
    g.path([(60, 40), (72, 28)], 5)
    g.cave(82, 24, 10, 6)
    g.path([(90, 22), (104, 22)], 3)
    g.path([(104, 22), (104, 8)], 5)
    g.room(98, 2, 116, 8)
    g.finalize()
    g.on_floor(18, 's', 8)
    g.spike_lwall(26, 26, 20, 24); g.spike_rwall(30, 30, 27, 31)
    g.spike_floor(19, 39, 34, 44)
    g.solid(28, 42, 31, 44); g.on_floor(29, 's', 38)
    g.spike_ceiling(44, 47, 39, 41); g.spike_ceiling(55, 58, 39, 41)
    g.spike_ceiling(76, 86, 18, 22); g.on_floor(80, 's', 24)
    g.wall_to(85, 29, 88, 31, 'B')
    g.wall_to(102, 24, 106, 25, 'R')
    g.spike_lwall(102, 102, 12, 16)
    g.on_floor(5, 'P', 8); g.on_floor(112, 'F', 2)
    return g


def shatter():
    g = Grid(100, 50)
    g.room(3, 20, 15, 30)
    g.path([(15, 28), (34, 28)], 5)
    g.room(34, 18, 50, 32)
    g.path([(50, 20), (64, 6)], 5)
    g.cave(74, 8, 9, 5)
    g.path([(80, 12), (80, 32)], 5)
    g.room(70, 32, 92, 42)
    g.finalize()
    g.spike_floor(8, 11, 20, 30)
    g.plug(24, 20, 24, 34)
    g.on_floor(38, 's', 18); g.on_floor(39, 's', 18)
    g.solid(43, 18, 47, 22); g.spike_ceiling(43, 47, 23, 23)
    g.plug(57, 8, 57, 18)
    g.plug(77, 22, 83, 22)
    g.spike_floor(72, 74, 32, 42)
    g.on_floor(5, 'P', 20); g.on_floor(88, 'F', 32)
    return g


def glass_maze():
    """Two roads: the low road is a cannon shot through glass, the high road is longer and spiky."""
    g = Grid(130, 50)
    g.room(3, 30, 13, 40)
    g.path([(13, 38), (30, 38)], 5)
    g.room(30, 26, 46, 42)
    g.path([(46, 40), (76, 40)], 3)                       # low road (cannon + glass)
    g.path([(40, 26), (56, 10)], 5)                       # high road
    g.cave(64, 8, 8, 4)
    g.path([(70, 10), (80, 24)], 5)
    g.room(76, 24, 92, 42)
    g.path([(92, 30), (112, 30)], 5)
    g.room(112, 22, 126, 36)
    g.finalize()
    g.spike_ceiling(16, 20, 35, 37)
    g.set(48, 40, '6'); g.plug(60, 39, 60, 41)
    g.spike_floor(48, 54, 17, 22); g.spike_ceiling(60, 66, 4, 6)
    g.on_floor(84, 's', 24)
    g.set(95, 30, '6'); g.plug(99, 28, 99, 32); g.spike_ceiling(101, 103, 27, 29); g.plug(106, 28, 106, 32)
    g.on_floor(5, 'P', 30); g.on_floor(122, 'F', 22)
    return g


def blue_drift():
    """Blue magnets + spikes, a red pad, and a glass seal on the last shaft."""
    g = Grid(100, 64)
    g.room(3, 20, 13, 28)
    g.path([(13, 26), (34, 26)], 5)
    g.path([(34, 26), (34, 46)], 5)
    g.room(26, 46, 50, 56)
    g.path([(50, 50), (70, 50)], 3)
    g.path([(70, 50), (84, 36)], 5)
    g.path([(84, 36), (84, 14)], 5)
    g.room(76, 4, 96, 14)
    g.finalize()
    g.wall_to(20, 23, 23, 23, 'B'); g.spike_floor(19, 24, 24, 28)
    g.wall_to(31, 32, 31, 34, 'B'); g.spike_rwall(36, 36, 38, 41)
    g.wall_to(37, 57, 39, 57, 'B'); g.spike_floor(33, 36, 46, 56); g.spike_floor(41, 43, 46, 56)
    g.wall_to(46, 57, 49, 57, 'R'); g.on_floor(28, 's', 46)
    g.wall_to(58, 48, 60, 48, 'B')
    g.wall_to(81, 28, 81, 30, 'B'); g.plug(82, 22, 86, 22)
    g.on_floor(80, 's', 4); g.on_floor(86, 's', 4)
    g.on_floor(5, 'P', 20); g.on_floor(92, 'F', 4)
    return g


def red_rise():
    """Gentle red magnet intro: no spikes."""
    g = Grid(110, 60)
    g.room(3, 40, 17, 50)
    g.path([(14, 40), (14, 16)], 5)
    g.room(8, 6, 26, 16)
    g.path([(26, 12), (40, 26)], 5)
    g.room(40, 26, 58, 36)
    g.path([(56, 26), (56, 8)], 5)
    g.cave(68, 6, 10, 4)
    g.path([(76, 8), (92, 8)], 3)
    g.path([(92, 8), (92, 30)], 5)
    g.room(84, 30, 104, 40)
    g.finalize()
    g.wall_to(13, 51, 15, 51, 'R')                     # pad under the first shaft
    g.wall_to(39, 30, 39, 32, 'R')                     # a red wall that shoves you right
    g.wall_to(55, 37, 57, 37, 'R')                     # pad under the second shaft
    g.on_floor(5, 'P', 40); g.on_floor(100, 'F', 30)
    g.arrow(10, 48, 'r')
    return g


def magnet_lift():
    """Red pads up the shafts, then a cannon at the top blasts you through glass."""
    g = Grid(64, 104)
    g.room(2, 92, 14, 100)
    g.path([(10, 92), (10, 72)], 5)
    g.path([(10, 72), (26, 72)], 3)
    g.room(26, 62, 36, 76)
    g.path([(31, 62), (31, 40)], 5)
    g.path([(31, 40), (48, 40)], 3)
    g.room(48, 34, 58, 46)
    g.path([(53, 34), (53, 12)], 5)
    g.path([(53, 12), (36, 12)], 3)
    g.room(22, 4, 36, 16)
    g.finalize()
    g.wall_to(9, 101, 11, 101, 'R'); g.spike_rwall(12, 12, 78, 81)
    g.wall_to(30, 77, 32, 77, 'R'); g.wall_to(28, 50, 28, 52, 'B'); g.on_floor(34, 's', 62)
    g.wall_to(52, 47, 54, 47, 'R'); g.spike_lwall(51, 51, 20, 24); g.on_floor(56, 's', 34)
    g.set(53, 12, '4'); g.plug(44, 11, 44, 13)
    g.spike_floor(4, 6, 92, 100)
    g.on_floor(8, 'P', 92); g.on_floor(26, 'F', 4)
    return g


def magnet_maze():
    g = Grid(84, 60)
    rows = [52, 42, 32, 22, 12]
    for i, y in enumerate(rows):
        a, b = (6, 76) if i % 2 == 0 else (76, 6)
        g.path([(a, y), (b, y)], 5)
        if i + 1 < len(rows):
            g.path([(b, y), (b, rows[i + 1])], 5)
    g.finalize()
    for x, y in [(76, 55), (6, 45), (76, 35), (6, 25)]:
        g.wall_to(x - 1, y, x + 1, y, 'R')
    g.spike_floor(28, 34, 50, 54); g.wall_to(44, 49, 46, 49, 'B'); g.spike_floor(42, 48, 50, 54)
    g.spike_ceiling(40, 48, 40, 42); g.on_floor(20, 's', 40)
    g.wall_to(40, 35, 41, 35, 'B'); g.spike_floor(37, 39, 30, 34); g.spike_floor(42, 44, 30, 34)
    g.spike_ceiling(15, 25, 20, 22); g.spike_floor(50, 56, 20, 24)
    g.spike_ceiling(30, 40, 10, 12)
    g.on_floor(60, 's', 50); g.on_floor(60, 's', 30); g.on_floor(30, 's', 20)
    g.on_floor(9, 'P', 50); g.on_floor(72, 'F', 10)
    return g


# ======================================================================== cannons


def cannonade():
    g = Grid(76, 50)
    g.room(3, 30, 13, 42)
    g.path([(13, 36), (50, 36)], 5)
    g.room(50, 28, 64, 44)
    g.path([(60, 28), (60, 10)], 5)
    g.cave(60, 6, 8, 4)
    g.path([(52, 7), (26, 7)], 5)
    g.room(14, 2, 26, 12)
    g.finalize()
    g.set(8, 36, '6'); g.plug(20, 33, 20, 39)          # cannon shots stay short: gravity drags the ball
    g.spike_ceiling(30, 44, 33, 35)
    g.set(60, 39, '8'); g.plug(58, 26, 62, 26)
    g.set(66, 7, '4'); g.plug(54, 4, 54, 10)
    g.spike_floor(52, 55, 28, 44)
    g.on_floor(5, 'P', 30); g.on_floor(18, 'F', 2)
    return g


def relay():
    """Cannon relay: cannons fire straight into the next cannon (a two-tall catcher, an up-shot into a
    side-shot, a drop into a down-shot into a side-shot), with one hand-played room in the middle."""
    g = Grid(100, 56)
    g.room(3, 38, 14, 50)
    g.path([(14, 44), (22, 44)], 5)
    g.path([(22, 44), (22, 22)], 5)
    g.path([(22, 22), (40, 22)], 5)
    g.room(40, 14, 56, 28)
    g.path([(53, 14), (53, 4)], 3)
    g.path([(53, 4), (70, 4)], 3)
    g.path([(70, 4), (70, 30)], 5)
    g.path([(70, 30), (86, 30)], 5)
    g.room(86, 24, 98, 36)
    g.finalize()
    g.set(9, 44, '6')                                   # A: hop in, fires right...
    g.set(22, 44, '8'); g.set(22, 45, '8')              # B: ...into a two-tall catcher that fires up...
    g.set(22, 21, '6'); g.plug(31, 20, 31, 24)          # C: ...into a side-shot through glass
    g.spike_floor(41, 55, 24, 28); g.solid(45, 24, 49, 24); g.on_floor(47, 's', 18)
    g.wall_to(42, 13, 46, 13, 'B')
    for x in (69, 70, 71): g.set(x, 9, '2')
    g.plug(68, 19, 72, 19)           # D: drop into a down-shot through glass...
    for x in (69, 70, 71): g.set(x, 31, '6')                                  # E: ...into a side-shot to the exit
    g.on_floor(5, 'P', 38); g.on_floor(94, 'F', 24)
    return g


def finale():
    g = Grid(146, 80)
    g.room(3, 64, 13, 74)
    g.path([(13, 72), (36, 72)], 5)
    g.room(38, 60, 54, 76)
    g.path([(54, 64), (70, 48)], 5)
    g.room(64, 42, 78, 50)
    g.path([(71, 42), (71, 22), (76, 18)], 5)
    g.cave(82, 18, 10, 5)
    g.path([(92, 18), (126, 18)], 3)
    g.room(126, 10, 140, 28)
    g.finalize()
    g.spike_ceiling(18, 30, 69, 71)
    g.plug(36, 60, 37, 78)
    g.on_floor(46, 's', 60)
    g.wall_to(60, 52, 66, 58, 'B')
    g.wall_to(70, 51, 72, 51, 'R')
    g.spike_lwall(69, 69, 30, 34)
    g.set(88, 18, '6'); g.plug(104, 16, 104, 20); g.plug(114, 16, 114, 20)
    g.spike_floor(128, 132, 10, 28)
    g.on_floor(66, 's', 42); g.on_floor(84, 's', 13)
    g.on_floor(5, 'P', 64); g.on_floor(136, 'F', 10)
    return g


# ======================================================================== secret
def core():
    """The Core (secret, unlocked by beating every par time). Twice as long as a normal level and roomier
    (5-7 wide), but every surface you don't need is spiked: chimney, pillar-hop gallery, glass gate, red
    ping-pong shaft, a cannon relay into a spike-lined drop, an island-hop cavern, a spiked chute and a
    spiked final climb. One heal, no blue magnets."""
    g = Grid(170, 100)
    # A: chimney and gallery
    g.room(4, 86, 14, 94)
    g.path([(10, 86), (10, 58)], 5)
    g.room(8, 46, 44, 56)
    g.path([(44, 50), (58, 50)], 5)
    # B: red shaft and heal cave
    g.path([(58, 50), (64, 44), (64, 14), (70, 10)], 7)
    g.cave(78, 10, 11, 5)
    # C: cannon relay
    g.path([(86, 10), (100, 10)], 5)
    g.path([(101, 10), (101, 40), (106, 46)], 5)
    # D: cavern, chute, final climb
    g.cave(118, 50, 18, 9)
    g.path([(134, 52), (148, 66)], 5)
    g.room(146, 64, 160, 74)
    g.path([(156, 64), (156, 30)], 5)
    g.room(146, 22, 164, 30)
    g.finalize()

    g.spike_lwall(8, 8, 76, 80); g.spike_rwall(12, 12, 68, 72); g.spike_lwall(8, 8, 60, 64)
    g.spike_floor(13, 43, 46, 56)
    for x in (20, 28, 36):
        g.solid(x, 53, x + 1, 56)
    g.spike_ceiling(22, 26, 46, 47); g.spike_ceiling(30, 34, 46, 47); g.spike_ceiling(38, 43, 46, 47)
    g.plug(51, 47, 51, 53)
    g.spike_lwall(61, 61, 20, 38); g.wall_to(68, 34, 68, 36, 'R'); g.wall_to(68, 22, 68, 24, 'R')
    g.spike_ceiling(72, 86, 5, 7); g.on_floor(76, 's', 8)
    g.set(87, 10, '6'); g.spike_ceiling(91, 99, 8, 8); g.spike_floor(91, 99, 12, 12)
    g.set(101, 10, '2'); g.set(101, 11, '2')
    g.spike_lwall(99, 99, 18, 34); g.spike_rwall(103, 103, 18, 34); g.plug(99, 22, 103, 22)
    g.solid(102, 50, 108, 51)
    g.spike_floor(109, 135, 52, 59); g.spike_ceiling(110, 128, 41, 44)
    for x0, y0 in [(114, 49), (122, 53), (129, 48)]:          # safe islands over the spike floor
        g.solid(x0, y0, x0 + 2, y0 + 1)
    g.spike_floor(137, 147, 52, 68)
    g.spike_floor(147, 151, 64, 74); g.wall_to(152, 75, 154, 75, 'R')
    g.spike_rwall(158, 158, 56, 60); g.spike_lwall(154, 154, 46, 50); g.spike_rwall(158, 158, 36, 40)
    g.on_floor(6, 'P', 86); g.on_floor(160, 'F', 22)
    g.spike_floor(147, 153, 22, 30); g.spike_floor(162, 163, 22, 30)
    return g


def _pull_signs(g):
    """Start-room signs sit a few rows above the ball so the zoomed camera shows them."""
    px, py = next((x, y) for y in range(g.h) for x in range(g.w) if g.g[y][x] == 'P')
    near = [i for i, (x, y, t) in enumerate(g.labels) if abs(x - px) < 16 and py - 14 < y < py]
    if near:
        top = min(g.labels[i][1] for i in near)
        shift = max(0, (py - 6) - top)
        for i in near:
            x, y, t = g.labels[i]; g.labels[i] = (x, y + shift, t)


LEVELS = {
    'OpenFields': burrow, 'Ricochet': ricochet, 'Canyon': undertow,
    'SpikeAlley': spike_alley, 'ThornGarden': thorn_tunnels,
    'Shatter': shatter, 'Glasshouse': glass_maze,
    'BlueDrift': blue_drift, 'RedRise': red_rise, 'MagnetLift': magnet_lift, 'MagnetMaze': magnet_maze,
    'Cannonade': cannonade, 'Skyway': relay, 'Finale': finale, 'Core': core,
}

if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    outdir = args[0] if args else None
    only = set(args[1:])
    ok = True
    for name, fn in LEVELS.items():
        if only and name not in only:
            continue
        g = fn()
        _pull_signs(g)
        if '--show' in sys.argv or not outdir:
            print(f'== {name} ({g.w}x{g.h})\n{g.show()}')
        errs = g.check()
        if errs: ok = False; print(name, 'ERRORS:', errs)
        if outdir:
            with open(os.path.join(outdir, f'{name}.tscn'), 'w', encoding='utf8', newline='\n') as f:
                f.write(to_tscn(g))
    sys.exit(0 if ok else 1)
