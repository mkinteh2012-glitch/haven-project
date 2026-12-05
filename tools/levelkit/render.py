import re,base64,struct,sys,math
def parse(path):
    src=open(path,encoding='utf8').read()
    world={}  # (col,row)->ch
    for m in re.finditer(r'\[node name="(\w+)" type="TileMapLayer"[^\]]*\]\n(.*?)(?=\n\[|\Z)',src,re.S):
        body=m.group(2); d=re.search(r'PackedByteArray\("([^"]*)"\)',body)
        if not d: continue
        rot=float(re.search(r'rotation = ([-\d.]+)',body).group(1)) if 'rotation' in body else 0.0
        sc=re.search(r'scale = Vector2\(([-\d.]+), ([-\d.]+)\)',body); s=float(sc.group(1)) if sc else 1
        pos=re.search(r'position = Vector2\(([-\d.]+), ([-\d.]+)\)',body); ox,oy=(float(pos.group(1)),float(pos.group(2))) if pos else (0,0)
        typed='custom_data' in src and m.group(1)=='TileMapLayer'
        b=base64.b64decode(d.group(1))
        for i in range(2,len(b),12):
            x,y,sid,ax,ay,alt=struct.unpack('<hhHHHH',b[i:i+12])
            lx,ly=(x*16+8)*s,(y*16+8)*s
            c,sn=math.cos(rot),math.sin(rot)
            wx,wy=ox+lx*c-ly*sn, oy+lx*sn+ly*c
            ch='#'
            if typed:
                ch={(0,0):'x',(1,0):'s',(2,0):'B',(0,1):'O',(1,1):'R'}.get((ax,ay),'?')
                if ch=='O':
                    dx,dy=0,-1
                    if alt&16384: dx,dy=dy,dx
                    if alt&4096: dx=-dx
                    if alt&8192: dy=-dy
                    ch={(0,-1):'8',(0,1):'2',(-1,0):'4',(1,0):'6'}[(dx,dy)]
            world[(math.floor(wx/32),math.floor(wy/32))]=ch
    nodes=re.findall(r'\[node name="(\w+)"[^\]]*?(?:instance=ExtResource\("([^"]+)"\))?\]\n((?:[^\[\n].*\n)*)',src)
    ext={i:p for p,i in re.findall(r'path="([^"]+)" id="([^"]+)"',src)}
    marks=[]
    for name,inst,body in nodes:
        pos=re.search(r'^position = Vector2\(([-\d.e]+), ([-\d.e]+)\)',body,re.M)
        if not inst or not pos: continue
        p=ext.get(inst,'')
        wx,wy=float(pos.group(1)),float(pos.group(2))
        k={'spikes':'^','flag':'F','player':'P'}
        for key,ch in k.items():
            if key in p: marks.append((ch,name,wx,wy))
    return world,marks
if __name__=='__main__':
    for path in sys.argv[1:]:
        w,marks=parse(path)
        xs=[k[0] for k in w]; ys=[k[1] for k in w]
        for ch,name,wx,wy in marks:
            cx,cy=math.floor(wx/32),math.floor(wy/32)
            if min(xs)-3<=cx<=max(xs)+3 and min(ys)-3<=cy<=max(ys)+3: w[(cx,cy)]=ch
        xs=[k[0] for k in w]; ys=[k[1] for k in w]
        print('=====',path,'cols',min(xs),max(xs),'rows',min(ys),max(ys))
        print([(c,n,round(x),round(y)) for c,n,x,y in marks if c!='^'])
        print('     '+''.join(str(abs(x)%10) for x in range(min(xs),max(xs)+1)))
        for y in range(min(ys),max(ys)+1):
            print(f'{y:4d} '+''.join(w.get((x,y),'.') for x in range(min(xs),max(xs)+1)))
