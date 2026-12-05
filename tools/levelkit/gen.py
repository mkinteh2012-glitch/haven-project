"""Generate Haven levels from grid designs.

Legend:
  #  wall (TileMapLayer2, plain tileset)
  x  breakable  s  slow/heal  B  blue magnet  R  red magnet   (TileMapLayer, typed tileset)
  8 2 4 6  cannon portal firing up / down / left / right
  ^ v < >  spike strip cell (pointing up / down / left / right)
  P  player start   F  flag
"""
import base64, struct, math, sys, os

CELL = 32  # 16px tiles * scale 2
FLIP_H, FLIP_V, TRANSPOSE = 1 << 12, 1 << 13, 1 << 14
TYPED = {'x': (0, 0, 0), 's': (1, 0, 0), 'B': (2, 0, 0), 'R': (1, 1, 0),
         '8': (0, 1, 0), '2': (0, 1, FLIP_H | FLIP_V),
         '4': (0, 1, TRANSPOSE | FLIP_V), '6': (0, 1, TRANSPOSE | FLIP_H)}
SOLID = set('#xsBR8246')
SPIKE_ROT = {'^': None, 'v': '3.1415927', '>': '1.5707964', '<': '4.712389'}


class Grid:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.g = [['.'] * w for _ in range(h)]
        self.labels = []
        self.arrows = []    # (x, y, dir) in path order; the bot uses them as waypoints
        self.air = set()    # carve mode: open cells
        self.waypoints = [] # carve mode: hidden route points for the bot
        self.carved = False
        self.zoom = 1.5

    # ---- building helpers -------------------------------------------------
    def ground(self, x0, x1, top, ch='#'):
        """Solid ground from row `top` down to the bottom border."""
        self.rect(x0, top, x1, self.h - 1, ch)

    def plat(self, x, y, w, ch='#'):
        self.rect(x, y, x + w - 1, y, ch)

    def wall(self, x, y0, y1, ch='#'):
        self.rect(x, y0, x, y1, ch)

    def spikes(self, x0, x1, y, d='^'):
        """Horizontal (^ v) or vertical (< >) spike run; for < > x0 is the column and x1..y the rows."""
        if d in '^v':
            for x in range(x0, x1 + 1): self.g[y][x] = d
        else:
            for yy in range(x1, y + 1): self.g[yy][x0] = d

    def arrow(self, x, y, d='r'):
        self.arrows.append((x, y, d))

    # ---- carve mode: start from solid rock, carve rooms/tunnels, then outline them ------------
    # Call room/cave/path in route order (each leaves a hidden waypoint for the bot), then finalize(),
    # then place hazards with the surface helpers below.
    def _air(self, x, y):
        if 1 <= x < self.w - 1 and 1 <= y < self.h - 1:
            self.air.add((x, y))

    def _wp(self, x, y):
        if not self.waypoints or self.waypoints[-1] != (x, y):
            self.waypoints.append((x, y))

    def room(self, x0, y0, x1, y1):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self._air(x, y)
        self._wp((x0 + x1) // 2, (y0 + y1) // 2)

    def cave(self, cx, cy, rx, ry):
        for y in range(cy - ry, cy + ry + 1):
            for x in range(cx - rx, cx + rx + 1):
                if ((x - cx) / (rx + 0.5)) ** 2 + ((y - cy) / (ry + 0.5)) ** 2 <= 1.0:
                    self._air(x, y)
        self._wp(cx, cy)

    def path(self, pts, w=3):
        """Tunnel through points; w = width in cells (odd numbers: 3 squeeze, 5 normal, 7 wide)."""
        r = (w - 1) / 2 + 0.3
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            dx, dy = bx - ax, by - ay
            L2 = dx * dx + dy * dy or 1
            for y in range(min(ay, by) - w, max(ay, by) + w + 1):
                for x in range(min(ax, bx) - w, max(ax, bx) + w + 1):
                    t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / L2))
                    if (x - ax - t * dx) ** 2 + (y - ay - t * dy) ** 2 <= r * r:
                        self._air(x, y)
        for p in pts:
            self._wp(*p)

    def finalize(self):
        """Every rock cell touching air (incl. diagonally) becomes a 1-thick wall; the rest is void."""
        for y in range(self.h):
            for x in range(self.w):
                self.g[y][x] = '.'
        for y in range(self.h):
            for x in range(self.w):
                if (x, y) in self.air:
                    continue
                if any((x + dx, y + dy) in self.air for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                    self.g[y][x] = '#'
        self.carved = True

    def solid(self, x0, y0, x1, y1):
        """Ledges, pillars, wedges inside carved space."""
        self.rect(x0, y0, x1, y1, '#')

    def plug(self, x0, y0, x1, y1, ch='x'):
        """Fill the open cells of a rect (e.g. a glass gate across a tunnel)."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if self.g[y][x] == '.' and (x, y) in self.air:
                    self.g[y][x] = ch

    def wall_to(self, x0, y0, x1, y1, ch):
        """Turn the tunnel-facing wall cells in a rect into magnets / glass / cannons."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if self.g[y][x] == '#' and any((x + dx, y + dy) in self.air and self.g[y + dy][x + dx] == '.'
                                              for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    self.g[y][x] = ch

    def _surface(self, x0, y0, x1, y1, ch, dx, dy):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if self.g[y][x] == '.' and (x, y) in self.air and self.g[y + dy][x + dx] in SOLID:
                    self.g[y][x] = ch

    def spike_floor(self, x0, x1, y0, y1): self._surface(x0, y0, x1, y1, '^', 0, 1)
    def spike_ceiling(self, x0, x1, y0, y1): self._surface(x0, y0, x1, y1, 'v', 0, -1)
    def spike_lwall(self, x0, x1, y0, y1): self._surface(x0, y0, x1, y1, '>', -1, 0)
    def spike_rwall(self, x0, x1, y0, y1): self._surface(x0, y0, x1, y1, '<', 1, 0)

    def on_floor(self, x, ch, y0=0, y1=None):
        """Put ch (P, F, s) on the first floor found scanning down column x from y0."""
        for y in range(y0, (y1 if y1 is not None else self.h - 1)):
            if self.g[y][x] == '.' and (x, y) in self.air and self.g[y + 1][x] in SOLID:
                self.g[y][x] = ch
                return (x, y)
        raise ValueError(f'no floor in column {x} from row {y0}')

    def reachable(self):
        """Flood fill from P through open cells (glass/spikes/heal count as passable); True if F is reached."""
        start = next(((x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] == 'P'), None)
        if not start:
            return False
        seen, stack = {start}, [start]
        while stack:
            x, y = stack.pop()
            if self.g[y][x] == 'F':
                return True
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < self.w and 0 <= ny < self.h and (nx, ny) not in seen \
                        and self.g[ny][nx] in '.xs^v<>F8246':
                    seen.add((nx, ny)); stack.append((nx, ny))
        return False

    def rect(self, x0, y0, x1, y1, ch='#'):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.g[y][x] = ch

    def set(self, x, y, ch):
        self.g[y][x] = ch

    def border(self):
        self.rect(0, 0, self.w - 1, 0); self.rect(0, self.h - 1, self.w - 1, self.h - 1)
        self.rect(0, 0, 0, self.h - 1); self.rect(self.w - 1, 0, self.w - 1, self.h - 1)

    def label(self, x, y, text):
        self.labels.append((x, y, text))

    def show(self):
        return '\n'.join(f'{y:3d} ' + ''.join(r) for y, r in enumerate(self.g))

    def check(self):
        errs = []
        flat = ''.join(''.join(r) for r in self.g)
        if flat.count('P') != 1: errs.append('need exactly one P')
        if flat.count('F') != 1: errs.append('need exactly one F')
        for y in range(self.h):
            for x in range(self.w):
                if self.g[y][x] == 'F':
                    for yy in range(max(0, y - 3), min(self.h, y + 4)):
                        for xx in range(max(0, x - 3), min(self.w, x + 4)):
                            if self.g[yy][xx] == 'R':
                                errs.append(f'red magnet {xx},{yy} too close to flag (pushes the player away)')
                    if self.g[y + 1][x] not in set('#xsBR8246'):
                        errs.append('flag is not standing on anything')
        if self.carved and not self.reachable():
            errs.append('no open route from P to F')
        for (x, y, d) in self.arrows:
            if self.g[y][x] not in '.':
                errs.append(f'arrow at {x},{y} is inside a block')
        solid = set('#xsBR8246')
        support = {'^': (0, 1), 'v': (0, -1), '>': (-1, 0), '<': (1, 0)}
        for y in range(self.h):
            for x in range(self.w):
                c = self.g[y][x]
                if c in support:
                    dx, dy = support[c]
                    if self.g[y + dy][x + dx] not in solid and self.g[y + dy][x + dx] != c:
                        errs.append(f'unsupported spike {c} at {x},{y}')
        return errs


def center(x, y):
    return x * CELL + CELL // 2, y * CELL + CELL // 2


def pack(cells):
    b = bytearray(b'\x00\x00')
    for (x, y), (src, ax, ay, alt) in sorted(cells.items(), key=lambda k: (k[0][1], k[0][0])):
        b += struct.pack('<hhHHHH', x, y, src, ax, ay, alt)
    return base64.b64encode(bytes(b)).decode()


def spike_positions(grid):
    """Turn runs of spike cells into spike instances spaced ~46px apart (like the hand-made levels)."""
    out, seen = [], set()
    for y in range(grid.h):
        for x in range(grid.w):
            c = grid.g[y][x]
            if c not in SPIKE_ROT or (x, y) in seen:
                continue
            horiz = c in '^v'
            run = []
            cx, cy = x, y
            while 0 <= cx < grid.w and 0 <= cy < grid.h and grid.g[cy][cx] == c:
                run.append((cx, cy)); seen.add((cx, cy))
                if horiz: cx += 1
                else: cy += 1
            (sx, sy), (ex, ey) = center(*run[0]), center(*run[-1])
            length = max(abs(ex - sx), abs(ey - sy))
            n = max(1, round(length / 46) + 1)
            for i in range(n):
                t = 0 if n == 1 else i / (n - 1)
                px, py = sx + (ex - sx) * t, sy + (ey - sy) * t
                # nudge toward the supporting surface so the base sits on it
                off = {'^': (0, 4), 'v': (0, -4), '>': (-4, 0), '<': (4, 0)}[c]
                out.append((round(px + off[0]), round(py + off[1]), SPIKE_ROT[c]))
    return out


TILESETS = '''[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_typed"]
texture = ExtResource("3_tiles")
0:0/0 = 0
0:0/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
0:0/0/custom_data_0 = &"breakable"
1:0/0 = 0
1:0/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
1:0/0/custom_data_0 = &"slow"
2:0/0 = 0
2:0/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
2:0/0/custom_data_0 = &"bmagnet"
0:1/0 = 0
0:1/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
0:1/0/custom_data_0 = &"Portal"
1:1/0 = 0
1:1/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
1:1/0/custom_data_0 = &"rmagnet"
2:2/0 = 0
3:2/0 = 0

[sub_resource type="TileSet" id="TileSet_typed"]
physics_layer_0/collision_layer = 1
custom_data_layer_0/name = "Block_type"
custom_data_layer_0/type = 21
sources/0 = SubResource("TileSetAtlasSource_typed")

[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_walls"]
texture = ExtResource("4_walls")
0:0/0 = 0
0:0/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
1:0/0 = 0
1:0/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
2:0/0 = 0
0:1/0 = 0
0:1/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
1:1/0 = 0
1:1/0/physics_layer_0/polygon_0/points = PackedVector2Array(-8, -8, 8, -8, 8, 8, -8, 8)
2:1/0 = 0
0:2/0 = 0
1:2/0 = 0
2:2/0 = 0

[sub_resource type="TileSet" id="TileSet_walls"]
physics_layer_0/collision_layer = 1
sources/0 = SubResource("TileSetAtlasSource_walls")
'''

HEADER = '''[gd_scene format=4]

[ext_resource type="PackedScene" uid="uid://ckudr8chj1kgo" path="res://player.tscn" id="1_player"]
[ext_resource type="Script" uid="uid://clcv07gdpgsxo" path="res://Code/camera_2d.gd" id="2_camera"]
[ext_resource type="Texture2D" uid="uid://c5ei38w7n4a0w" path="res://Art/pixil-frame-0-6.png" id="3_tiles"]
[ext_resource type="Texture2D" uid="uid://damhfmii3gapr" path="res://Art/pixil-frame-0-14.png" id="4_walls"]
[ext_resource type="PackedScene" uid="uid://c54q6fv0b3dt3" path="res://spikes.tscn" id="5_spikes"]
[ext_resource type="FontFile" uid="uid://cqqankfdnlg0n" path="res://Art/PixelifySans-VariableFont_wght.ttf" id="6_font"]
[ext_resource type="PackedScene" uid="uid://b0aly4ak01qy3" path="res://flag.tscn" id="7_flag"]

'''


def to_tscn(grid):
    walls, typed = {}, {}
    player = flag = None
    for y in range(grid.h):
        for x in range(grid.w):
            c = grid.g[y][x]
            if c == '#':
                exposed = any(not (0 <= x + dx < grid.w and 0 <= y + dy < grid.h) or grid.g[y + dy][x + dx] != '#'
                              for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                walls[(x, y)] = (0, 0, 0, 0) if exposed else (0, 1, 0, 0)
            elif c in TYPED:
                ax, ay, alt = TYPED[c]; typed[(x, y)] = (0, ax, ay, alt)
            elif c == 'P': player = center(x, y)
            elif c == 'F': flag = center(x, y)
    out = [HEADER, TILESETS]
    out.append('[node name="Node2D" type="Node2D"]\n')
    out.append(f'[node name="player" parent="." instance=ExtResource("1_player")]\nposition = Vector2({player[0]}, {player[1]})\n')
    out.append(f'[node name="Camera2D" type="Camera2D" parent="player" groups=["Camera"]]\nzoom = Vector2({grid.zoom}, {grid.zoom})\nscript = ExtResource("2_camera")\n')
    out.append(f'[node name="TileMapLayer" type="TileMapLayer" parent="."]\nscale = Vector2(2, 2)\ntile_map_data = PackedByteArray("{pack(typed)}")\ntile_set = SubResource("TileSet_typed")\n')
    out.append(f'[node name="TileMapLayer2" type="TileMapLayer" parent="."]\nscale = Vector2(2, 2)\ntile_map_data = PackedByteArray("{pack(walls)}")\ntile_set = SubResource("TileSet_walls")\n')
    for i, (px, py, rot) in enumerate(spike_positions(grid)):
        s = f'[node name="Spikes{i}" parent="." instance=ExtResource("5_spikes")]\nposition = Vector2({px}, {py})\n'
        if rot: s += f'rotation = {rot}\n'
        out.append(s)
    for i, (lx, ly, text) in enumerate(grid.labels):
        wx, wy = lx * CELL, ly * CELL
        out.append(f'[node name="Label{i}" type="Label" parent="."]\noffset_left = {wx}.0\noffset_top = {wy}.0\n'
                   f'offset_right = {wx + 400}.0\noffset_bottom = {wy + 23}.0\n'
                   f'theme_override_fonts/font = ExtResource("6_font")\ntheme_override_font_sizes/font_size = 20\n'
                   f'theme_override_colors/font_outline_color = Color(0.12, 0.06, 0.3, 1)\ntheme_override_constants/outline_size = 6\n'
                   f'text = "{text}"\n')
    ang = {'r': 0, 'dr': 45, 'd': 90, 'dl': 135, 'l': 180, 'ul': 225, 'u': 270, 'ur': 315}
    for i, (ax, ay, d) in enumerate(grid.arrows):
        cx, cy = center(ax, ay)
        out.append(f'[node name="Guide{i}" type="Polygon2D" parent="."]\nz_index = -1\nposition = Vector2({cx}, {cy})\n'
                   f'rotation = {math.radians(ang[d]):.6f}\ncolor = Color(1, 0.92, 0.35, 0.9)\n'
                   f'polygon = PackedVector2Array(-18, -24, 6, 0, -18, 24, -6, 24, 18, 0, -6, -24)\n')
    for i, (wx, wy) in enumerate(grid.waypoints):
        cx, cy = center(wx, wy)
        out.append(f'[node name="Waypoint{i}" type="Marker2D" parent="."]\nposition = Vector2({cx}, {cy})\n')
    # flag sits on the floor: lower its center so its 64px sprite rests on the tile below
    out.append(f'[node name="Flag" parent="." instance=ExtResource("7_flag")]\nposition = Vector2({flag[0]}, {flag[1] - 16})\n')
    return '\n'.join(out)
