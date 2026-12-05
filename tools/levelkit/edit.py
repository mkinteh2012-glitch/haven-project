"""Edit tiles of an existing scene in world-cell coordinates, respecting each layer's transform."""
import re, base64, struct, math


class Scene:
    def __init__(self, path):
        self.path = path
        self.src = open(path, encoding='utf8').read()
        self.layers = {}
        for m in re.finditer(r'\[node name="(\w+)" type="TileMapLayer"[^\]]*\]\n((?:[^\[\n].*\n)*)', self.src):
            name, body = m.group(1), m.group(2)
            rot = float(re.search(r'^rotation = ([-\d.]+)', body, re.M).group(1)) if re.search(r'^rotation', body, re.M) else 0.0
            sc = re.search(r'^scale = Vector2\(([-\d.]+), ([-\d.]+)\)', body, re.M)
            s = float(sc.group(1)) if sc else 1.0
            pos = re.search(r'^position = Vector2\(([-\d.]+), ([-\d.]+)\)', body, re.M)
            o = (float(pos.group(1)), float(pos.group(2))) if pos else (0.0, 0.0)
            data = re.search(r'PackedByteArray\("([^"]*)"\)', body).group(1)
            b = base64.b64decode(data)
            cells = {}
            for i in range(2, len(b), 12):
                x, y, sid, ax, ay, alt = struct.unpack('<hhHHHH', b[i:i + 12])
                cells[(x, y)] = (sid, ax, ay, alt)
            self.layers[name] = dict(rot=rot, s=s, o=o, cells=cells, data=data)

    def _local(self, layer, cx, cy):
        L = self.layers[layer]
        wx, wy = cx * 32 + 16 - L['o'][0], cy * 32 + 16 - L['o'][1]
        c, s = math.cos(-L['rot']), math.sin(-L['rot'])
        lx, ly = (wx * c - wy * s) / L['s'], (wx * s + wy * c) / L['s']
        return math.floor(lx / 16), math.floor(ly / 16)

    def set(self, layer, cx, cy, tile):
        """tile = (source, ax, ay, alt) or None to erase."""
        k = self._local(layer, cx, cy)
        if tile is None:
            self.layers[layer]['cells'].pop(k, None)
        else:
            self.layers[layer]['cells'][k] = tile

    def wall_rect(self, x0, y0, x1, y1, tile=(0, 0, 0, 0), layer='TileMapLayer2'):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(layer, x, y, tile)

    def clear(self, cx, cy):
        for name in self.layers:
            self.set(name, cx, cy, None)

    def set_node_position(self, node_name, x, y):
        pat = re.compile(r'(\[node name="%s"[^\]]*\]\n(?:[^\[\n].*\n)*?)position = Vector2\([^)]*\)' % node_name)
        self.src, n = pat.subn(lambda m: m.group(1) + f'position = Vector2({x}, {y})', self.src, count=1)
        assert n == 1, node_name

    def append(self, text):
        self.src = self.src.rstrip('\n') + '\n\n' + text.strip('\n') + '\n'

    def save(self):
        for name, L in self.layers.items():
            b = bytearray(b'\x00\x00')
            for (x, y), (sid, ax, ay, alt) in sorted(L['cells'].items(), key=lambda k: (k[0][1], k[0][0])):
                b += struct.pack('<hhHHHH', x, y, sid, ax, ay, alt)
            new = base64.b64encode(bytes(b)).decode()
            assert self.src.count(L['data']) == 1
            self.src = self.src.replace(L['data'], new)
            L['data'] = new
        open(self.path, 'w', encoding='utf8', newline='\n').write(self.src)


def spike_nodes(cells, ch, res_id, prefix):
    """cells: list of (cx,cy) in one straight run; ch in ^ v < >. Returns tscn text, spikes ~46px apart."""
    rot = {'^': None, 'v': '3.1415927', '>': '1.5707964', '<': '4.712389'}[ch]
    off = {'^': (0, 4), 'v': (0, -4), '>': (-4, 0), '<': (4, 0)}[ch]
    (sx, sy), (ex, ey) = [(c[0] * 32 + 16, c[1] * 32 + 16) for c in (cells[0], cells[-1])]
    n = max(1, round(max(abs(ex - sx), abs(ey - sy)) / 46) + 1)
    out = []
    for i in range(n):
        t = 0 if n == 1 else i / (n - 1)
        x, y = round(sx + (ex - sx) * t + off[0]), round(sy + (ey - sy) * t + off[1])
        s = f'[node name="{prefix}{i}" parent="." instance=ExtResource("{res_id}")]\nposition = Vector2({x}, {y})\n'
        if rot: s += f'rotation = {rot}\n'
        out.append(s)
    return '\n'.join(out)
