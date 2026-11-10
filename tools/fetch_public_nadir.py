#!/usr/bin/env python3
"""Fetch and verify the small first-party SHARAD EDR sample used in this study."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import urllib.request

DEFAULT = Path('/Volumes/wangsr/w-band-sar-study/datasets/nadir-search/sharad')


def digest(path: Path) -> str:
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, default=DEFAULT)
    args = parser.parse_args()
    if args.directory == DEFAULT and not Path('/Volumes/wangsr').is_mount():
        raise SystemExit('External volume /Volumes/wangsr is not mounted.')
    manifest = json.loads(Path(__file__).with_name('sharad-sample.json').read_text())
    args.directory.mkdir(parents=True, exist_ok=True)
    for entry in manifest['files']:
        target = args.directory / Path(entry['path']).name
        if not target.exists():
            temporary = target.with_suffix(target.suffix + '.partial')
            url = manifest['source'] + entry['path']
            print(f'Downloading {url}', flush=True)
            with urllib.request.urlopen(url, timeout=60) as response, temporary.open('wb') as f:
                for chunk in iter(lambda: response.read(1024 * 1024), b''):
                    f.write(chunk)
            if temporary.stat().st_size != entry['bytes'] or digest(temporary) != entry['sha256']:
                raise RuntimeError(f'Unexpected download: {temporary}; retained for inspection.')
            temporary.replace(target)
        if target.stat().st_size != entry['bytes'] or digest(target) != entry['sha256']:
            raise RuntimeError(f'Existing file differs from the verified sample: {target}')
        print(f'Verified {target.name}: {entry["sha256"]}')


if __name__ == '__main__':
    main()
