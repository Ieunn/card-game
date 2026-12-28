"""Replay the matches behind the local review. No external data or user saves."""
import argparse
import json
import os
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
REPORT = ROOT / 'Report'
GAMES = ROOT / 'Game'


def jobs(data):
    initial = data['before']['mirror']
    yield 'baseline', REPORT / 'old', 'baseline', [initial[k] for k in ('n', 'first', 'trials')]
    yield 'sets', GAMES, 'review', ['details']
    yield 'fork', GAMES, 'fork', ['details']
    yield 'bots', GAMES, 'identity', [data['bots']['deals'], data['bots']['seed']]
    yield 'branches', GAMES, 'branches', [data['branches'][k] for k in ('n', 'start', 'bot', 'trials')]
    for k, row in data['after'].items():
        count = row['n'] if row['policy'] == 'mirror' else row['n'] // 2
        yield k, GAMES, 'arena', [row['policy'], count, row['trials'], row['first'], row['left'], row['right']]


def without_timing(value):
    if isinstance(value, dict):
        return {k: without_timing(v) for k, v in value.items() if k not in ('high_us','total_us')}
    if isinstance(value,list):
        return [without_timing(i) for i in value]
    return value


def compare(label, reference, actual):
    if reference == actual:
        return
    if isinstance(reference, dict) and isinstance(actual, dict):
        changes = sorted(k for k in reference.keys()|actual.keys() if reference.get(k)!=actual.get(k))
        raise ValueError(f'{label} changed fields {changes}')
    raise ValueError(f'{label} does not match the recorded performance')


def measure(job, data, binary):
    label, project, script, args = job
    with TemporaryDirectory(prefix='ons-study-') as work:
        env = dict(os.environ)
        env.update(APPDATA=work, LOCALAPPDATA=work, XDG_DATA_HOME=work, XDG_CACHE_HOME=work)
        command = [binary,'--headless','--path',str(project),'--script',f'res://test/{script}.gd','--',*map(str,args)]
        result = subprocess.run(command,env=env,cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                                encoding='utf-8',errors='replace',timeout=2400)
    if result.returncode or 'ERROR:' in result.stdout:
        raise RuntimeError(label+'\n'+result.stdout[-2300:])
    rows = [json.loads(line) for line in result.stdout.splitlines() if line.startswith(('{','[{'))]
    if not rows:
        raise RuntimeError(label+' no data')
    if label=='baseline':
        compare(label, data['before'], {r['policy']:r for r in rows})
    elif label=='sets':
        compare(label, data['sets']+data['redos'], rows[-1])
    elif label in data['after']:
        compare(label,data['after'][label],rows[-1])
    else:
        compare(label, without_timing(data[label]), without_timing(rows[-1]))
    print('OK',label, rows[-1]['wins'] if script=='arena' else '', flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('godot',nargs='?',default='godot',help='Godot 4.8 console binary')
    parser.add_argument('--jobs',type=int,default=2,choices=range(1,9))
    parser.add_argument('--only',nargs='+',help='Limit to the named results, e.g. sets fork mirror')
    args = parser.parse_args()
    data = json.loads((REPORT / 'evidence.json').read_text(encoding='utf8'))
    groups = list(jobs(data))
    if args.only:
        unknown = set(args.only) - {g[0] for g in groups}
        if unknown:
            parser.error('Unknown studies '+', '.join(sorted(unknown)))
        groups = [g for g in groups if g[0] in args.only]
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        list(pool.map(lambda item: measure(item,data,args.godot),groups))
    print('Verified',len(groups),'groups')


if __name__=='__main__':
    main()
