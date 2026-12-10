"""Protect native compiler throughput; this is not a new C/D comparator claim."""
import argparse
import json
from pathlib import Path

import benchmark_sh27_production as production
from sh28_sh27_baseline import validate
from verify_sh28_native_performance import run_protected_pair, snapshot_corpus, summary

ROOT = Path(__file__).resolve().parents[2]
MIB = 1024 * 1024


def verify(compiler, baseline, output):
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'compiler_sha256': production.sha256(compiler),
              'baseline': validate(baseline), 'workloads': {}, 'pairs_per_workload': 31,
              'scope': 'unchanged SH-27 production corpus, native compile/runtime retention; no cross-language comparison'}
    try:
        corpus = snapshot_corpus(ROOT/'benchmarks/sh27/CORPUS.json', output/'corpus.json')
        report['corpus_sha256'] = production.sha256(output/'corpus.json')
        limits = corpus['measurement']
        report['measurement_contract'] = limits
        workloads = [(spec['id'], production.generate_language(output/'input'/spec['id'], 'openc', spec)) for spec in corpus['workloads']]
        workloads.append((corpus['runtime_workload']['id'], production.runtime_input('openc', corpus['runtime_workload'])))
        for name, inputs in workloads:
            record = {'source_tree': inputs['tree'], 'pairs': []}
            report['workloads'][name] = record
            for pair in range(31):
                order = ['baseline', 'candidate'] if pair % 2 == 0 else ['candidate', 'baseline']
                row = run_protected_pair(baseline=baseline, compiler=compiler, inputs=inputs,
                    sample_root=output/'samples'/name/str(pair+1), order=order,
                    max_private_bytes=limits['max_private_mib_per_compiler']*MIB,
                    max_working_set_bytes=limits['max_working_set_mib_per_compiler']*MIB)
                record['pairs'].append({'pair': pair+1, 'order': order, **row})
                (output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
            record['summary'] = summary(record['pairs'])
            print(name, record['summary'], flush=True)
        report['unchanged'] = production.sha256(compiler) == report['compiler_sha256']
        report['status'] = 'PASS' if report['unchanged'] and all(row['summary']['passed'] for row in report['workloads'].values()) else 'FAIL'
    finally:
        (output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--compiler', type=Path, required=True)
    parser.add_argument('--baseline', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = verify(args.compiler.resolve(strict=True), args.baseline.resolve(strict=True), args.output.resolve())
    raise SystemExit(0 if result['status'] == 'PASS' else 1)
