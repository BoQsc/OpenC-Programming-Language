"""Generate Core-parity inputs from the shared SH-37 library acceptance cases."""
import argparse
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/'compiler/selfhost'))
from verify_sh37_libraries import CASES, PREFIX, ENVIRONMENT_CHILD


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    stale = []
    authored = [(name, PREFIX+'\ni32 main() {\n'+body+'\nreturn 0;\n}\n')
                for name, body, stdin, expected in CASES if name not in {'invalid-input', 'environment'}]
    authored.append(('environment_child', ENVIRONMENT_CHILD))
    for name, source in authored:
        if name in {'invalid-input', 'environment'}:
            continue
        path = ROOT/'tests/sh28_core_differential'/('sh37_'+name+'.p')
        content = source.encode('utf-8')
        if not path.exists() or path.read_bytes() != content:
            stale.append(str(path.relative_to(ROOT)))
            if not args.check:
                path.write_bytes(content)
    if args.check and stale:
        print('Stale SH-37 inputs: '+', '.join(stale), file=sys.stderr)
        return 1
    print('SH-37 shared Core cases: '+('CHECK PASS' if args.check else 'GENERATED'))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
