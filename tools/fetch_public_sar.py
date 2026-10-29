#!/usr/bin/env python3
"""Fetch the first-party 3DRIED coherent sample to external storage and verify it.

No account, API token, or third-party mirror is used. The author linked this
public Google Drive subset at https://github.com/zzzc1n/3DRIED .
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import urllib.request

BASE = Path('/Volumes/wangsr/w-band-sar-study/datasets/3dried')
FILES = [
    ('multiple_targets_6/output_rawdata.mat', '1qt5Y5xUGdbtxSxYyu7-eczoOSD9KuOQc', 714245776, '53ddd14c11ab7303a64f00d95c0eff02eccc22129bf68f296dd9a557423ae138'),
    ('Demo_datapreprocessing.m', '1Bhx74RHr252Kgshr-JVeVnbpm7qMyfMi', 2253, '600c71e7c20b2159e0449aa7c4f5642f99c9d484ec40cb652f1e6a5cdbd66da2'),
    ('multiple_targets_6/optical.jpg', '11g6I518wJ_S5ZAv6FrrjaOn-FwSE-FkM', 3067419, 'af67d681e8e00161b9c82e51f66307a8e594cc1e913822eb1b9a1814ca951c09'),
    ('multiple_targets_6/author_3d.jpg', '1tXI8zy76RhBhKwPkUpnDnv1nNg6s9jpL', 55509, '883dc2574a698cc3934fc4ac25321a3c1876c8e55fb72178b4c8469b88841d7b'),
]


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


def obtain(root: Path, name: str, ident: str, size: int, expected_hash: str) -> dict:
    path = root / name
    path.parent.mkdir(parents=True, exist_ok=True)
    url = f'https://drive.usercontent.google.com/download?id={ident}&export=download&authuser=0&confirm=t'
    if not path.exists() or path.stat().st_size != size:
        temporary = path.with_suffix(path.suffix + '.partial')
        print(f'Downloading {name}: {size:,} bytes', flush=True)
        req = urllib.request.Request(url, headers={'User-Agent': '3DRIED-reproducible-research/1.0'})
        with urllib.request.urlopen(req, timeout=120) as response, temporary.open('wb') as target:
            content_type = response.headers.get('Content-Type', '')
            if 'text/html' in content_type:
                raise RuntimeError('Public download returned HTML; verify the author link manually.')
            downloaded = 0
            for block in iter(lambda: response.read(1024 * 1024), b''):
                target.write(block)
                downloaded += len(block)
                if downloaded % (64 * 1024 * 1024) == 0:
                    print(f'  {downloaded:,}/{size:,} bytes', flush=True)
        if temporary.stat().st_size != size:
            raise RuntimeError(f'Size mismatch for {name}; partial file retained.')
        os.replace(temporary, path)
    if name.endswith('.mat'):
        with path.open('rb') as handle:
            if not handle.read(128).startswith(b'MATLAB 7.3 MAT-file'):
                raise RuntimeError('Downloaded file is not the expected MATLAB 7.3 raw data.')
    actual_hash = sha256(path)
    if actual_hash != expected_hash:
        raise RuntimeError(f'SHA-256 mismatch for {name}; file retained for inspection.')
    entry = {'path': str(path.resolve()), 'bytes': size, 'sha256': actual_hash,
             'source_url': f'https://drive.google.com/file/d/{ident}/view', 'download_url': url}
    print(f"Verified {name}: {entry['sha256']}", flush=True)
    return entry


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, default=BASE)
    args = parser.parse_args()
    if args.directory == BASE and not Path('/Volumes/wangsr').is_mount():
        raise SystemExit('External volume /Volumes/wangsr is not mounted.')
    entries = [obtain(args.directory, *spec) for spec in FILES]
    manifest = {'dataset': '3DRIED', 'sample': 'Multiple_Targets (6)',
                'doi': '10.3390/rs13173366', 'author_repository': 'https://github.com/zzzc1n/3DRIED',
                'files': entries}
    destination = args.directory / 'manifest.json'
    destination.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n')
    print(f'Manifest: {destination}')


if __name__ == '__main__':
    main()
