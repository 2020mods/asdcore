#!/usr/bin/env python3
"""Verify source/distribution integrity and run available offline regression tests."""
import ast
import json
from pathlib import Path
import re
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parent


def run(*args):
    subprocess.run(args, cwd=ROOT, check=True)


def main():
    for file in ROOT.glob('*.py'):
        ast.parse(file.read_text(), filename=str(file))
    print('PASS: Python syntax', flush=True)
    for file in ROOT.glob('*.mjs'):
        run('node', '--check', str(file))
    docs = list(ROOT.rglob('*.md'))
    docs = [p for p in docs if not any(x in {'.git', 'node_modules', '.cache'} for x in p.relative_to(ROOT).parts)]
    if docs != [ROOT / 'README.md']:
        raise ValueError('README.md must be the only project Markdown document')
    readme = (ROOT / 'README.md').read_text()
    for target in re.findall(r'\]\(([^)]+)\)', readme):
        if '://' not in target and not target.startswith('#'):
            if not (ROOT / target.split('#')[0]).exists():
                raise ValueError(f'Broken local documentation link: {target}')
    entries = json.loads((ROOT / 'source-layout.json').read_text())['scripts']
    for entry in entries:
        if f"`{entry['source']}`" not in readme:
            raise ValueError(f'Undocumented script: {entry["source"]}')
    project = json.loads((ROOT / 'default.project.json').read_text())
    mapped = {}
    def visit(node, destination):
        if node.get('$ignoreUnknownInstances') is not True:
            raise ValueError(f'Unmanaged Studio children could be deleted: {destination}')
        if '$path' in node:
            mapped[destination] = node['$path']
        for name, child in node.items():
            if not name.startswith('$'):
                if not isinstance(child, dict):
                    raise ValueError(f'Invalid Rojo node: {name}')
                visit(child, f'{destination}.{name}' if destination else name)
    visit(project['tree'], '')
    expected = {entry['destination']: entry['source'] for entry in entries if not entry['placeholder']}
    if mapped != expected:
        raise ValueError('Rojo mapping differs from source-layout.json')
    print('PASS: Rojo mapping matches manifest and preserves unmanaged children', flush=True)
    print('PASS: single Markdown specification, local links and source coverage', flush=True)
    run('python3', 'build_distribution.py')
    with zipfile.ZipFile(ROOT / 'core-gameplay-update.zip') as archive:
        if [n for n in archive.namelist() if n.endswith('.md')] != ['README.md']:
            raise ValueError('Distribution must contain only the consolidated Markdown specification')
        for name in archive.namelist():
            if archive.read(name) != (ROOT / name).read_bytes():
                raise ValueError(f'Stale archive entry: {name}')
    print('PASS: archive payloads match working files', flush=True)
    run('node', 'core-regression.mjs')
    run('node', 'helmet-camera-regression.mjs')
    run('node', 'dump-regression.mjs')
    run('node', 'architecture-regression.mjs')
    run('node', 'session-regression.mjs')
    run('python3', 'check_language.py')
    run('git', 'diff', '--check')
    print('PASS: repository offline verification; Studio/type checking not performed', flush=True)


if __name__ == '__main__':
    main()
