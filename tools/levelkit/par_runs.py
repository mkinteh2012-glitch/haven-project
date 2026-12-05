"""Run the bot many times per level with different seeds (for par times).
Usage: python tools/levelkit/par_runs.py <log_dir> [runs=20] [parallel=6] [timeout_s=300] [Level names...]
Logs go to <log_dir>/<Level>_s<seed>.log; existing logs are kept, so it can be resumed.
Then: python tools/levelkit/set_pars.py <log_dir>"""
import os, re, sys, subprocess, concurrent.futures as cf
GODOT = r'C:/Users/akint/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BIG = {'Tutorial': 6000, 'MagnetMaze': 7000, 'Level2': 7000, 'Level5': 7000, 'Core': 8000}

def levels():
    src = open(os.path.join(ROOT, 'Code', 'GameManager.gd'), encoding='utf8').read()
    return re.findall(r'\["(res://[^"]+\.tscn)", "[^"]*", \d+\]', src)

def run(job):
    path, seed, out, timeout = job
    name = os.path.splitext(os.path.basename(path))[0]
    cmd = [GODOT, '--headless', '--fixed-fps', '60', '--path', ROOT, '--script',
           os.path.join(ROOT, 'tools', 'levelkit', 'bot.gd'), '--', path, str(BIG.get(name, 4000)), str(seed)]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        lines = [l for l in r.stdout.splitlines() if l.startswith('RESULT')]
        txt = lines[0] if lines else 'RESULT %s ERROR no result' % path
    except subprocess.TimeoutExpired:
        txt = 'RESULT %s TIMEOUT' % path
    open(out, 'w', encoding='utf8').write(txt + '\n')
    return name, seed, txt

if __name__ == '__main__':
    a = [x for x in sys.argv[1:]]
    outdir = a[0]; runs = int(a[1]) if len(a) > 1 else 20
    par = int(a[2]) if len(a) > 2 else 6; tmo = int(a[3]) if len(a) > 3 else 300
    only = set(a[4:])
    os.makedirs(outdir, exist_ok=True)
    jobs = []
    for seed in range(1, runs + 1):            # round-robin so every level gets early samples
        for path in levels():
            name = os.path.splitext(os.path.basename(path))[0]
            if only and name not in only:
                continue
            out = os.path.join(outdir, f'{name}_s{seed}.log')
            if not os.path.exists(out):
                jobs.append((path, seed, out, tmo))
    print(len(jobs), 'runs queued', flush=True)
    with cf.ThreadPoolExecutor(par) as ex:
        for name, seed, txt in ex.map(run, jobs):
            print(f'{name} s{seed}: {txt[len("RESULT "):][:110]}', flush=True)
