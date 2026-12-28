"""Verify game logic, recorded inputs and UI flows in an isolated profile."""
import argparse
import os
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / 'Game'


def run(args, env):
    print(' '.join(args),flush=True)
    result = subprocess.run(args, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            encoding='utf-8', errors='replace', timeout=360)
    log = result.stdout
    if result.returncode or 'SCRIPT ERROR:' in log or 'ERROR:' in log or ('FAILED ' in log and 'FAILED 0' not in log):
        raise RuntimeError(log[-3000:])
    print(log[-650:],flush=True)
    return log


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument('godot', nargs='?',default='godot',help='Godot 4.8 executable or command')
    cli.add_argument('--games', type=int, default=300)
    cli.add_argument('--export',action='store_true')
    opts = cli.parse_args()
    with TemporaryDirectory(prefix='live-test-') as temp:
        env = dict(os.environ)
        env.update(APPDATA=temp, LOCALAPPDATA=temp, XDG_DATA_HOME=temp, XDG_CACHE_HOME=temp)
        cmd = [opts.godot,'--headless','--path',str(GAME)]
        run(cmd+['--import'],env)
        for script, phrase in [('suite','RULE CHECKS'), ('duel','RECORDINGS 3'), ('fork','BRANCHES OK'),
                              ('review','SHOWS 9'),
                              ('rematch','REMATCH CHECKS'),
                              ('hands','HAND CHECKS'), ('roundtrip','UI CHECKS'), ('spotlight','ENCORE CHECKS')]:
            test = ['--fixed-fps','25','--quit-after','13500','--script',f'res://test/{script}.gd']
            if script=='suite':
                test += ['--',str(opts.games)]
            result = run(cmd+test,env)
            if phrase not in result:
                raise RuntimeError(script+' did not finish')
    if opts.export:
        out = ROOT / 'Win'
        out.mkdir(exist_ok=True)
        run(cmd+['--export-release','Windows Desktop',str(out/'再来一首！.exe')],os.environ.copy())


if __name__=='__main__':
    main()
