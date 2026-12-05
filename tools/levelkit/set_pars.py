"""Set par times in Code/GameManager.gd from bot logs (run par_runs.py first: ~20 seeded runs per level).
Each solved run's time = flight time + 1.2s aiming per launch (the longest an aim lasts).
par = the bot's PR (fastest run) + 5s, rounded to the nearest 5.
Usage: python tools/levelkit/set_pars.py <dir with bot .log files>"""
import re, sys, glob, os
runs = {}   # path -> [(tested, launches, flight)]
total = {}
for f in glob.glob(os.path.join(sys.argv[1], '*.log')):
    for line in open(f, encoding='utf8', errors='ignore'):
        m0 = re.match(r'RESULT (\S+)', line)
        if m0:
            total[m0.group(1)] = total.get(m0.group(1), 0) + 1
        m = re.match(r'RESULT (\S+) SOLVED launches=(\d+) .*flight_secs=([\d.]+)', line)
        if m:
            l, fl = int(m.group(2)), float(m.group(3))
            runs.setdefault(m.group(1), []).append((fl + 1.2 * l, l, fl))
logs = {p: min(v)[1:] for p, v in runs.items()}   # PR = fastest solved run
FIXED = {'res://Levels/Core.tscn': 60}   # hand-set pars the bot runs don't override
p = 'Code/GameManager.gd'
s = open(p, encoding='utf8').read()
for path, (launches, flight) in logs.items():
    if path in FIXED:
        continue
    tested = flight + 1.2 * launches
    par = max(5, int(5 * round((tested + 5) / 5)))
    s, n = re.subn(r'(\["%s", "[^"]*", )\d+(\])' % re.escape(path), r'\g<1>%d\2' % par, s)
    times = sorted(t for t, _, _ in runs[path])
    print(f'{path:32s} solved {len(times)}/{total.get(path, 0)}  PR={tested:5.1f}s ({launches} launches)  median={times[len(times)//2]:5.1f}s  par={par}s' + ('' if n else '  (not in list)'))
open(p, 'w', encoding='utf8', newline='\n').write(s)
