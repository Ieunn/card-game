"""Recreate the paired comparisons shown in the offline playtest with the actual game."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from statistics import mean, median
from tempfile import TemporaryDirectory
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / 'Game'
SCENARIOS = {
    'live': (2304, 34560, 'groove', 'groove', 'leads'),
    'stock': (1152, 34560, 'groove', 'groove', 'base'),
    'curve': (1152, 34560, 'groove', 'groove', 'curve'),
    'speed': (1152, 34560, 'groove', 'efficient', 'base'),
    'point': (576, 34560, 'groove', 'rush_now', 'base'),
    'casual': (576, 34560, 'groove', 'chill', 'base'),
    'expert': (576, 34560, 'ace', 'groove', 'base'),
    'planner': (576, 34560, 'ace', 'planner', 'base'),
    'pro': (288, 34560, 'ace', 'ace', 'base'),
}
SWAP = {k: (576, 72000, 'groove', 'groove', 'lead_'+k)
        for k in ['summer','sun','dj','snow']}
DECKS = json.loads((GAME / 'data/sets.json').read_text('utf-8'))
RULES = json.loads((GAME / 'data/show.json').read_text('utf-8'))
LEADS = RULES['leads']


def engine(godot, args, phrase, timeout=900):
    proc = subprocess.run([godot, '--headless', '--path', str(GAME), *args],
                          cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                          encoding='utf8', errors='replace', timeout=timeout,
                          creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
    if proc.returncode or 'ERROR:' in proc.stdout or phrase not in proc.stdout:
        raise RuntimeError(proc.stdout[:2000] + proc.stdout[-800:])
    return proc.stdout


def simulate(godot, folder, label, scenario, workers):
    count, start, left, right, mode = scenario
    workers = min(max(1, workers), count)
    base, rem = divmod(count, workers)

    def worker(idx):
        output = folder / f'mx{label}_{idx}.jsonl'
        n = base + int(idx < rem)
        first = start + idx * base + min(idx, rem)
        engine(godot, ['--script', 'res://test/arena.gd', '--', str(n), str(first),
                        left, right, mode, str(output)], 'ARENA ' + str(n * 2))
        return output

    with ThreadPoolExecutor(workers) as pool:
        return list(pool.map(worker, range(workers)))


def read_games(paths, scenario):
    count, start = scenario[:2]
    data = [json.loads(line) for p in paths for line in p.read_text('utf-8').splitlines()]
    data.sort(key=lambda x: (x['seed'], x['first']))
    if len(data) != 2 * count:
        raise ValueError('Incomplete set')
    for i, g in enumerate(data):
        if (g['first'], g['seed']) != (i % 2, (start + i // 2) * 17 + 961):
            raise ValueError('Missing or duplicated seed')
        if g['w'] not in (0, 1) or g['limit'] or g['score'][g['w']] < RULES['goal'] or g['score'][1-g['w']] >= RULES['goal']:
            raise ValueError(f'Incomplete game at {g["seed"]}')
        if i % 2 and any(g[k] != data[i-1][k] for k in ('l','r','leads')):
            raise ValueError('Mismatched pair')
    return data


def describe(data, labels, field):
    by_key = {}
    for label in labels:
        entries = [(g, i) for g in data for i, k in enumerate(field(g)) if k == label]
        wins = sum(g['w'] == i for g, i in entries)
        out = {'wins': wins, 'n': len(entries)}
        for key in ('p', 's', 'd', 'skill', 'best', 'reply', 'borrowed', 'draw', 'many'):
            out[key] = round(mean(g[key][i] for g, i in entries), 2)
        by_key[label] = out
    return by_key


def stats(data):
    return {
        'n': len(data),
        'left': sum(g['w'] == 0 for g in data),
        'first': sum(g['w'] == g['first'] for g in data),
        'turns': round(mean(g['turns'] for g in data), 2),
        'plays': sum(sum(g['p']) for g in data),
        'stage': sum(sum(g['s']) for g in data),
        'other': sum(sum(g['borrowed']) for g in data),
        'neutral': sum(sum(g['neutral']) for g in data),
        'refills': sum(g['refills'] for g in data),
        'behind15': sum(g['behind'][g['w']] >= 15 for g in data),
        'behind10': sum(g['behind'][g['w']] >= 10 for g in data),
        'high': sum(max(g['best']) >= 20 for g in data),
        'median_peak': median(max(g['best']) for g in data),
        'median_gap': median(abs(g['score'][0]-g['score'][1]) for g in data),
    }


def swap_leads(load):
    ranked = {}
    outcomes = []
    for left, plan in SWAP.items():
        games = load('swap'+left, plan)
        if any(g['leads'][0]!=left for g in games):
            raise ValueError('Wrong test lead')
        markers = [(g['l'],g['r'],g['leads'][1],g['seed'],g['first']) for g in games]
        if outcomes and markers != ref:
            raise ValueError('Mismatched opening')
        ref=markers
        outcomes.append([g['w'] for g in games])
        detail = {}
        for deck in DECKS:
            subset = [g for g in games if g['l']==deck]
            detail[deck]=[sum(g['w']==0 for g in subset),len(subset)]
        ranked[left]={'wins':sum(g['w']==0 for g in games),'n':len(games),'decks':detail}
    return {'leads':ranked,'positions':len(outcomes[0]),
            'changed':sum(len(set(x))>1 for x in zip(*outcomes))}


def main():
    cli=ArgumentParser()
    cli.add_argument('godot', nargs='?',default='godot')
    cli.add_argument('--jobs',type=int,default=min(6,os.cpu_count() or 1))
    cli.add_argument('--results',type=Path,help='Read completed batches from this directory instead of playing again')
    cli.add_argument('--fork',action='store_true',help='Also enumerate the playable turn in the review')
    cli.add_argument('--output',type=Path,default=ROOT / 'Report/evidence.json')
    args=cli.parse_args()
    if args.results: args.results=args.results.resolve()
    out={'studies': {}, 'plan': SCENARIOS, 'swap_plan': SWAP}
    with TemporaryDirectory(prefix='shows-') as tmp:
        def load(label,cfg):
            paths = (list(args.results.glob(f'mx{label}_*.jsonl')) if args.results
                     else simulate(args.godot,Path(tmp),label,cfg,args.jobs))
            return read_games(paths,cfg)
        for label, cfg in SCENARIOS.items():
            games=load(label,cfg)
            out['studies'][label]=stats(games)
            if label=='live':
                out['decks']=describe(games,DECKS,lambda g:[g['l'],g['r']])
                out['leads']=describe(games,LEADS,lambda g:g['leads'])
                out['duets']={}
                for deck in DECKS:
                    out['duets'][deck]={}
                    for lead in LEADS:
                        group=[g['w']==i for g in games for i in [0,1]
                               if (g['l'], g['r'])[i]==deck and g['leads'][i]==lead]
                        out['duets'][deck][lead]=[sum(group),len(group)]
                out['pairings']={}
                for l in DECKS:
                    out['pairings'][l]={}
                    for r in DECKS:
                        pair=[g for g in games if g['l']==l and g['r']==r]
                        out['pairings'][l][r]=[sum(g['w']==0 for g in pair),len(pair)]
            if label=='stock':
                previous=[g['w'] for g in games]
            if label=='curve':
                out['lost_after_swap']=sum(a==0 and g['w']==1 for a,g in zip(previous,games))
                out['won_after_swap']=sum(a==1 and g['w']==0 for a,g in zip(previous,games))
            print(label, out['studies'][label], flush=True)
        out['swaps']=swap_leads(load)
        print('swap leads',out['swaps'],flush=True)
    args.output.write_bytes((json.dumps(out,indent=2,ensure_ascii=False)+'\n').encode('utf8'))
    if args.fork:
        print(engine(args.godot,['--script','res://test/decision.gd','--',str(ROOT/'Report/turn.json')],'FORK OK'))


if __name__=='__main__':
    main()
