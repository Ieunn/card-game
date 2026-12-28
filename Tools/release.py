"""Build a portable archive from the exported game and its JSON tables."""
from argparse import ArgumentParser
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import shutil

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / 'Game'
WIN = ROOT / 'Win'
NAME = '再来一首'
PROGRAM = NAME + '！.exe'


def common():
    for path in ('改牌.md', '开始前.txt'):
        yield ROOT / path
    yield from sorted((ROOT / 'Legal').glob('*.txt'))
    report = ROOT / '试玩复盘.html'
    if report.is_file():
        yield report


def pack(name, files):
    dest = ROOT / f'{NAME}-{name}.zip'
    with ZipFile(dest, 'w', compression=ZIP_DEFLATED, compresslevel=6) as z:
        for source, target in files:
            if source.is_file():
                z.write(source, str(NAME + '/' + target.as_posix()))
    with ZipFile(dest, 'r') as z:
        error = z.testzip()
        if error is not None:
            raise ValueError('Unreadable file: '+error)
        print(dest.name, len(z.namelist()), 'files,', dest.stat().st_size, 'bytes')


def windows():
    if not (WIN / PROGRAM).exists():
        raise FileNotFoundError('Export the Windows Desktop preset first')
    yield WIN / PROGRAM, Path(PROGRAM)
    config = sorted(p for p in (GAME / 'data').glob('*.json') if p.stem != 'feature')
    for src in [*config, *common()]:
        rel = src.relative_to(GAME if GAME in src.parents else ROOT)
        dest = WIN / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        # Release copies are built from source. Personal tables in Win/data
        # survive rebuilding the ZIP.
        if not dest.exists() or rel.parts[0] != 'data':
            shutil.copyfile(src, dest)
        yield src, rel


def source():
    documents = list(common()) + [ROOT / 'README.md']
    for file in documents:
        yield file, file.relative_to(ROOT)
    for file in sorted(GAME.rglob('*')):
        rel = file.relative_to(ROOT)
        if not file.is_file() or any(p in ('.godot','bin','obj','__pycache__') for p in rel.parts):
            continue
        if file.name.startswith('pilot.') or file.name.endswith(('.tmp','.bak')):
            continue
        yield file, rel
    for stem in ['Tools/release.py','Tools/pack.cjs','Tools/check.py','Tools/measure.py','Art/原画记录.md','Art/唱片原画.md','Art/atlas.json']:
        file = ROOT / stem
        if not file.exists():
            raise FileNotFoundError(file)
        yield file, file.relative_to(ROOT)
    for file in sorted((ROOT / 'Art').glob('*.png')):
        yield file, file.relative_to(ROOT)
    evidence = ROOT / 'Report'
    if evidence.exists():
        for file in sorted(evidence.rglob('*')):
            if file.is_file() and not any(p in ('.godot', '__pycache__') for p in file.relative_to(evidence).parts):
                yield file, file.relative_to(ROOT)


if __name__ == '__main__':
    cli = ArgumentParser()
    cli.add_argument('target', choices=['source','windows','all'], default='all', nargs='?')
    target = cli.parse_args().target
    if target in ('all','windows'):
        pack('Windows', windows())
    if target in ('all','source'):
        pack('Godot源码',source())
