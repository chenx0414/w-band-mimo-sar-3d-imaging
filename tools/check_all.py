#!/usr/bin/env python3
"""Check repository links and reproducible artifact provenance; standard library only."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import re
import sys
from urllib.parse import unquote, urlsplit
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
failures: list[str] = []


def check(condition: bool, label: str) -> None:
    print(f"{'PASS' if condition else 'FAIL'} {label}")
    if not condition:
        failures.append(label)


def links() -> None:
    missing = []
    documents = [ROOT / 'README.md', ROOT / 'AGENTS.md', *sorted((ROOT / 'docs').rglob('*.md'))]
    for document in documents:
        if not document.is_file():
            continue
        content = re.sub(r'```.*?```', '', document.read_text(), flags=re.S)
        for target in re.findall(r'!?\[[^\]]*\]\(([^)]+)\)', content):
            target = target.strip().split(' "', 1)[0].strip('<>')
            if urlsplit(target).scheme or target.startswith('#'):
                continue
            relative = unquote(target.split('#', 1)[0])
            if relative and not (document.parent / relative).exists():
                missing.append(f'{document.relative_to(ROOT)} -> {relative}')
    check(not missing, 'local Markdown links' + (': ' + '; '.join(missing) if missing else ''))


def artifacts(script: str, directory: str) -> None:
    folder = ROOT / directory
    metric_path = folder / 'metrics.json'
    check(metric_path.is_file(), f'{directory}/metrics.json exists')
    if not metric_path.is_file():
        return
    try:
        metrics = json.loads(metric_path.read_text())
    except (ValueError, OSError) as exc:
        check(False, f'{metric_path}: {exc}')
        return
    script_path = ROOT / script
    expected = hashlib.sha256(script_path.read_bytes()).hexdigest() if script_path.exists() else None
    check(bool(expected) and metrics.get('source_sha256') == expected, f'{directory} matches current MATLAB source SHA-256')
    logs = list(folder.glob('*.txt')) + list(folder.glob('*.log'))
    log_texts = [p.read_text(errors='replace') for p in logs]
    executed = any('执行：MATLAB' in '\n'.join(text.splitlines()[:4]) and script in text for text in log_texts)
    check(executed, f'{directory} contains MATLAB execution record')
    completion = 'PUBLIC_3D_COMPLETE' if directory.endswith('public-data') else 'Completed in'
    completed = any(completion in text and expected in text and not re.search(r'错误使用|出错 |Error using|Error in ', text) for text in log_texts) if expected else False
    check(completed, f'{directory} log confirms successful completion of current source')
    pngs = sorted(folder.glob('*.png'))
    check(bool(pngs), f'{directory} contains generated figures')
    vector_missing = [p.name for p in pngs if not (p.with_suffix('.pdf').exists() or p.with_suffix('.svg').exists())]
    check(not vector_missing, f'{directory} has vector companions' + (': ' + ', '.join(vector_missing) if vector_missing else ''))
    if directory.endswith('cascade'):
        expected_figures = metrics.get('artifacts', {}).get('figures', [])
        expected_tables = ['azimuth_metrics.csv', 'azimuth_cost.csv', 'energy_field.csv',
                           'design_guarantees.csv', 'advanced_baselines.csv', 'advanced_field.csv',
                           'error_coupling.csv', 'distributed_metrics.csv', 'alias_suppression.csv']
        advanced_path = folder / 'advanced_metrics.json'
        try:
            advanced_matches = json.loads(advanced_path.read_text()) == metrics.get('advanced')
        except (ValueError, OSError):
            advanced_matches = False
        check(advanced_matches, f'{directory} standalone advanced metrics match the source-linked run')
    else:
        expected_figures = ['fig01_public_volume', 'fig02_public_3d', 'fig03_public_target_roi',
                            'fig04_public_compression', 'fig05_public_compression_cuts']
        expected_tables = ['compression_metrics.csv', 'compression_depth_cuts.csv']
        check(bool(metrics.get('compression', {}).get('rows')), f'{directory} records measured-data compression')
    missing_outputs = [name + suffix for name in expected_figures for suffix in ('.png', '.pdf')
                       if not (folder / (name + suffix)).is_file()]
    missing_outputs += [name for name in expected_tables if not (folder / name).is_file()]
    check(bool(expected_figures) and not missing_outputs,
          f'{directory} required experiment outputs exist' + (': ' + ', '.join(missing_outputs) if missing_outputs else ''))


def overview() -> None:
    """Check schematic provenance and placement separately from experiment output."""
    folder = ROOT / 'output/overview'
    try:
        metadata = json.loads((folder / 'fig01_overview.json').read_text())
        source = ROOT / 'tools/draw_overview.py'
        source_matches = hashlib.sha256(source.read_bytes()).hexdigest() == metadata['source_sha256']
        outputs = {f'fig01_overview.{ext}' for ext in ('pdf', 'svg', 'png')}
        hashes = metadata['artifacts_sha256']
        outputs_match = outputs == set(hashes) and all(
            hashlib.sha256((folder / name).read_bytes()).hexdigest() == hashes[name] for name in outputs)
        svg = ET.parse(folder / 'fig01_overview.svg')
        vector_only = all(node.tag.split('}')[-1] != 'image' for node in svg.iter())
        live_text = any(node.tag.split('}')[-1] == 'text' and node.text for node in svg.iter())
        paper = (ROOT / 'docs/paper.md').read_text()
        captions = [int(x) for x in re.findall(r'\*\*图 (\d+)｜', paper)]
        introduction = paper.split('## 1. 引言', 1)[1].split('## 2.', 1)[0]
        placed_first = 'fig01_overview.svg' in introduction and '**图 1｜' in introduction
        check(source_matches and outputs_match, 'overview source and artifact SHA-256 match')
        check(vector_only, 'overview SVG contains no raster images')
        check(live_text, 'overview SVG retains editable text')
        check(placed_first and captions == list(range(1, 18)), 'overview is Figure 1 in introduction; captions 1–17 are sequential')
    except (OSError, ValueError, KeyError, ET.ParseError) as exc:
        check(False, f'overview artifacts: {exc}')


def presumming() -> None:
    """Check the independent new-direction records without implying scientific acceptance."""
    runs = [
        ('presumming_unfocused', 'presumming-unfocused', 'PRESUMMING_UNFOCUSED_COMPLETE',
         ['predictions.csv', 'nine_profiles.csv', 'quality.csv', 'costs.csv',
          'unfocused_and_bp.png', 'unfocused_and_bp.pdf']),
        ('presumming_coarse3d', 'presumming-coarse3d', 'PRESUMMING_COARSE3D_COMPLETE',
         ['predictions.csv', 'quality.csv', 'costs.csv', 'projections.png', 'projections.pdf',
          'volume.png', 'volume.pdf', 'point_cuts.png', 'point_cuts.pdf', 'pair_cuts.png', 'pair_cuts.pdf']),
        ('public_coarse3d', 'public-coarse3d', 'PUBLIC_COARSE3D_COMPLETE',
         ['predictions.csv', 'quality.csv', 'costs.csv', 'y_profile.csv',
          'measured_projections.png', 'measured_projections.pdf',
          'measured_volumes.png', 'measured_volumes.pdf', 'measured_cuts.png', 'measured_cuts.pdf',
          'measured_dense_plane.png', 'measured_dense_plane.pdf', 'measured_costs.png', 'measured_costs.pdf']),
        ('public_nadir_sharad', 'public-nadir-sharad', 'PUBLIC_NADIR_SHARAD_COMPLETE',
         ['quality.csv', 'costs.csv', 'comparison.png', 'comparison.pdf',
          'diagnostics.png', 'diagnostics.pdf']),
        ('presumming_fine_audit', 'presumming-fine-audit', 'FINE_AUDIT_COMPLETE',
         ['predictions.csv', 'operator_checks.csv', 'pair_noise.csv',
          'ambiguity.png', 'ambiguity.pdf', 'volume_projections.png', 'volume_projections.pdf',
          'pair_cut.png', 'pair_cut.pdf', 'pair_noise.png', 'pair_noise.pdf']),
        ('public_fine_audit', 'public-fine-audit', 'PUBLIC_FINE_AUDIT_COMPLETE',
         ['predictions.csv', 'operator_checks.csv', 'profiles.csv',
          'comparison.png', 'comparison.pdf', 'coarse.csv', 'predictions.json',
          'synthetic_checks.png', 'synthetic_checks.pdf']),
    ]
    for script, directory, completion, expected in runs:
        folder = ROOT / 'output' / directory
        try:
            metrics = json.loads((folder / 'metrics.json').read_text())
            digest = hashlib.sha256((ROOT / 'src' / (script + '.m')).read_bytes()).hexdigest()
            log = (folder / 'run.log').read_text()
            check(metrics.get('source_sha256') == digest, f'{directory} matches current MATLAB source SHA-256')
            check('执行：MATLAB' in '\n'.join(log.splitlines()[:4])
                  and f'src/{script}.m' in log and digest in log and completion in log
                  and not re.search(r'错误使用|出错 |Error using|Error in ', log),
                  f'{directory} records completed MATLAB computation')
            check(all((folder / name).is_file() for name in expected), f'{directory} required outputs exist')
            if script.endswith('_fine_audit'):
                hashes = {item['name']: item['sha256'] for item in metrics['artifacts']}
                actual = {p.name for p in folder.iterdir() if p.suffix in {'.csv', '.png', '.pdf'} or p.name == 'predictions.json'}
                check(set(expected) == set(hashes) == actual and all(
                    hashlib.sha256((folder / name).read_bytes()).hexdigest() == digest
                    for name, digest in hashes.items()),
                    f'{directory} all tables and figures match the completed run')
                check(log.rstrip().splitlines()[-1].startswith(completion),
                      f'{directory} completion is the final log entry')
                if script == 'public_fine_audit':
                    marker = json.loads((folder / 'COMPLETE.json').read_text())
                    check(marker.get('complete') is True and marker.get('source_sha256') == digest
                          and marker.get('metrics_sha256') == hashlib.sha256(
                              (folder / 'metrics.json').read_bytes()).hexdigest()
                          and not (folder / 'failure.json').exists(),
                          f'{directory} completion matches the current metrics')
        except (OSError, ValueError, KeyError, TypeError, IndexError) as exc:
            check(False, f'{directory} artifacts: {exc}')


def main() -> int:
    required = ['docs/paper.md', 'docs/public-data-source.md', 'src/cascade_imaging.m', 'src/public_sar_3d.m', 'tools/fetch_public_sar.py', 'tools/draw_overview.py']
    for relative in required:
        check((ROOT / relative).is_file(), relative)
    links()
    oversized = []
    raw_data = []
    for folder_name in ('src', 'docs', 'tools', 'output', 'references'):
        for path in (ROOT / folder_name).rglob('*'):
            if not path.is_file() or '__pycache__' in path.parts:
                continue
            if path.stat().st_size > 20 * 1024 * 1024:
                oversized.append(str(path.relative_to(ROOT)))
            if path.suffix.lower() in {'.mat', '.zip', '.h5', '.hdf5', '.bin'}:
                raw_data.append(str(path.relative_to(ROOT)))
    check(not oversized, 'repository files stay below 20 MiB' + (': ' + ', '.join(oversized) if oversized else ''))
    check(not raw_data, 'large raw/cache formats remain external' + (': ' + ', '.join(raw_data) if raw_data else ''))
    for script, directory in [('src/cascade_imaging.m', 'output/cascade'), ('src/public_sar_3d.m', 'output/public-data')]:
        artifacts(script, directory)
    overview()
    presumming()
    print(f'\n{len(failures)} failure(s). Scientific conclusions and figure quality require separate review.')
    return int(bool(failures))


if __name__ == '__main__':
    sys.exit(main())
