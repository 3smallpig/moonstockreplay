"""Exercise the actual MoonCakes archive, not the checkout's module graph."""
from hashlib import sha256
from pathlib import Path
import re
from subprocess import check_output, run
from tempfile import TemporaryDirectory
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
MODULE = '3smallpig/moonstockreplay'


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def field(manifest, key):
    values = re.findall(r'^' + key + r'\s*=\s*"([^"\n]+)"\s*$', manifest, re.M)
    require(len(values) == 1, 'Missing or ambiguous manifest field: ' + key)
    return values[0]


def inspect_archive(archive, version, library):
    tracked = check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\0')
    expected = {name for name in tracked if name and not name.startswith('.')}
    required = {'README.md', 'THIRD_PARTY.md', 'LICENSE', 'CHANGELOG.md', 'moon.mod',
                'examples/moonbit/main.mbt', 'examples/moonbit/moon.pkg', 'cmd/replay/main.mbt'}
    with ZipFile(archive) as bundle:
        names = bundle.namelist()
        require(len(names) == len(set(names)), 'Duplicate archive entries')
        require(required <= set(names), 'Missing distribution files')
        require(set(names) == expected, 'Archive differences: ' + repr(set(names) ^ expected))
        for name in names:
            require(not re.search(r'(?i)(^\.|/\.|\\|:|^/|application|申报书|credential|\.dpapi|\.pem)', name),
                    'Unexpected distribution path: ' + name)
            payload = bundle.read(name)
            require(payload == (ROOT / name).read_bytes(), 'Changed bytes: ' + name)
            print(sha256(payload).hexdigest(), name)
        manifest = bundle.read('moon.mod').decode()
        require(field(manifest, 'name') == MODULE and field(manifest, 'version') == version,
                'Incorrect module or version in archive')
        require(field(manifest, 'license') == 'MIT', 'License mismatch')
        bundle.extractall(library)
    print('ZIP SHA256:', sha256(archive.read_bytes()).hexdigest())


def consume(workspace, version):
    app = workspace / 'app'
    app.mkdir()
    (app / 'moon.mod').write_text('name = "example/consumer"\nversion = "0.1.0"\n'
                                  f'import {{ "{MODULE}@{version}", }}\n', encoding='utf8')
    for name in ['moon.pkg', 'main.mbt']:
        (app / name).write_bytes((workspace / 'library/examples/moonbit' / name).read_bytes())
    run(['moon', 'work', 'init', 'app', 'library'], cwd=workspace, check=True)
    flags = ['--target', 'wasm-gc', '--deny-warn', '--frozen']
    run(['moon', 'check', *flags], cwd=app, check=True)
    result = check_output(['moon', 'run', '.', *flags], cwd=app, text=True).strip()
    require(result == 'immediate=7/12 backfilled=5 owed=0 cost=23', 'Wrong replay: ' + result)
    print('Archive consumer:', result)


if __name__ == '__main__':
    version = field((ROOT / 'moon.mod').read_text(encoding='utf8'), 'version')
    require(re.fullmatch(r'\d+\.\d+\.\d+', version), 'Expected a stable version')
    run(['moon', 'package', '--list', '--frozen'], cwd=ROOT, check=True)
    archive = ROOT / '_build/publish' / f'{MODULE.replace("/", "-")}-{version}.zip'
    with TemporaryDirectory(prefix='stock-consumer-') as folder:
        inspect_archive(archive, version, Path(folder) / 'library')
        consume(Path(folder), version)
