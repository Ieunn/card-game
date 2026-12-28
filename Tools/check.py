"""Run the engine, input replay checks and a paired smoke league in an isolated profile."""
import argparse
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/'Game'


def run(args, env, expected=''):
    args=[str(a) for a in args]
    print(' '.join(args),flush=True)
    proc=subprocess.run(args, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                        encoding='utf-8',errors='replace',timeout=900,
                        creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
    log=proc.stdout
    if proc.returncode or 'ERROR:' in log or 'FAILED ' in log or expected not in log:
        position=max(log.find('ERROR:'),0)
        raise RuntimeError(log[position:position+1300]+'\n'+log[-1500:])
    print(log[-440:],flush=True)
    return log


def inventory():
    def read(name): return json.loads((GAME/'data'/f'{name}.json').read_text('utf-8'))
    roles=read('show')['leads'].values()
    images=[d['art'] for d in read('cards').values()]+[v['portrait'] for v in roles]+['stage','cover']
    for key in images:
        if not (GAME / 'assets' / 'art' / f'{key}.webp').is_file():
            raise FileNotFoundError(key)
    for key in read('mix')['clips']:
        if not (GAME / 'assets' / 'sound' / f'{key}.ogg').is_file():
            raise FileNotFoundError(key)
    if read('en').keys()!=read('zh_CN').keys():
        raise ValueError('Translation keys do not match')
    print('MEDIA OK', len(images), 'images',len(read('mix')['clips']),'clips')


def main():
    cli=argparse.ArgumentParser()
    cli.add_argument('godot',nargs='?',default='godot',help='Godot 4.8 executable')
    cli.add_argument('--games',type=int,default=288,help='additional games, rounded up to an even number')
    cli.add_argument('--export',action='store_true')
    opts=cli.parse_args()
    inventory()
    cmd=[opts.godot,'--headless','--path',GAME]
    with TemporaryDirectory(prefix='show-test-') as temp:
        env=dict(os.environ)
        env.update(APPDATA=temp,LOCALAPPDATA=temp,XDG_DATA_HOME=temp,XDG_CACHE_HOME=temp)
        run(cmd+['--import'],env)
        for name,phrase in [('suite','PASS rules'),('proofs','PASS recordings'),('roundtrip','PASS interface')]:
            args=['--fixed-fps','25','--quit-after','32000','--script',f'res://test/{name}.gd']
            run(cmd+args+(['--','release'] if name=='suite' else []),env,phrase)
        if opts.games>0:
            run(cmd+['--script','res://test/edge.gd','--',2],env,'EDGES 48 shows, 0 stuck')
            n=(opts.games+1)//2
            table=Path(temp)/'paired.jsonl'
            run(cmd+['--script','res://test/arena.gd','--',n,14976,'groove','groove','leads',table],env,f'ARENA {2*n} games')
            games=[json.loads(row) for row in table.read_text(encoding='utf8').splitlines()]
            if len(games)!=n*2 or any(g['limit'] or g['w'] not in (0,1) or g['first']!=i%2 for i,g in enumerate(games)):
                raise ValueError('Unfinished pair or effect limit reached')
            print('PASS paired simulations',len(games))
    if opts.export:
        out=ROOT/'Win'
        out.mkdir(exist_ok=True)
        dest=out/'再来一首！.exe'
        run(cmd+['--export-release','Windows Desktop',dest],os.environ.copy())
        if not dest.exists() or dest.stat().st_size<1_000_000:
            raise RuntimeError('Missing Windows build')
        print('WINDOWS',dest,dest.stat().st_size)


if __name__=='__main__':
    main()
