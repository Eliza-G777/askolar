#!/usr/bin/env python3
"""Keeps (and puts back) the uploaded files. A database backup holds only their names (files.csv).

    python tools/ops/files.py download <backup folder>                      only reads
    python tools/ops/files.py upload <backup folder> --project <reference of the NEW project>

Needs SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in the environment (Supabase -> Project Settings -> API Keys).
That key opens everything: it is only sent to that project, never printed or written to a file.
"""
import argparse, base64, csv, json, os, re, shutil, urllib.error, urllib.request
from pathlib import Path
from urllib.parse import quote

from dblib import Stop, live_project, run_script

RESERVED = {'CON', 'PRN', 'AUX', 'NUL', *(f'COM{i}' for i in range(1, 10)), *(f'LPT{i}' for i in range(1, 10))}


def settings():
    url = os.environ.get('SUPABASE_URL', '').strip().rstrip('/')
    found = re.fullmatch(r'https://([a-z0-9]{20})\.supabase\.co', url)
    if not found and not re.fullmatch(r'http://(127\.0\.0\.1|localhost)(:\d+)?', url):
        raise Stop('Set SUPABASE_URL to the project address, like https://abcdefghijklmnopqrst.supabase.co')
    key = os.environ.get('SUPABASE_SERVICE_ROLE_KEY', '').strip()
    try:
        role = json.loads(base64.urlsafe_b64decode(key.split('.')[1] + '=='))['role']
    except (IndexError, ValueError, KeyError):
        role = ''
    if not key or key.startswith('sb_publishable_') or role == 'anon':
        raise Stop('Set SUPABASE_SERVICE_ROLE_KEY to the SECRET (service_role) key; the public key cannot read private files.')
    return url, (found.group(1) if found else ''), key


def request(url, key, bucket, name, **more):
    headers = {'apikey': key, **more.pop('headers', {})}
    if not key.startswith('sb_'):   # the newer keys go in apikey only
        headers['Authorization'] = f'Bearer {key}'
    address = f'{url}/storage/v1/object/{quote(bucket)}/{quote(name)}'
    return urllib.request.urlopen(urllib.request.Request(address, headers=headers, **more), timeout=600)


def local_name(bucket, name, taken):
    """Where one file is kept under files/: never outside it, and a name Windows accepts."""
    parts = []
    for part in [bucket, *name.split('/')]:
        part = re.sub(r'[<>:"\\|?*\x00-\x1f]', '_', part).rstrip('. ') or '_'
        parts.append('_' + part if part.split('.')[0].upper() in RESERVED else part)
    path, number = 'files/' + '/'.join(parts), 1
    while path.lower() in taken:
        number += 1
        path = 'files/' + '/'.join(parts[:-1] + [f'{number}~{parts[-1]}'])
    taken.add(path.lower())
    return path


def download(folder, url, key):
    listing = folder / 'files.csv'
    if not listing.is_file():
        raise Stop(f'{listing} is not there. Make a backup with tools/ops/backup.py first.')
    with listing.open(encoding='utf-8', newline='') as f:
        wanted = list(csv.DictReader(f))
    taken, kept, failed = set(), [], 0
    for number, row in enumerate(wanted, 1):
        local = local_name(row['bucket_id'], row['name'], taken)
        target = folder / local
        if not (target.is_file() and str(target.stat().st_size) == row['size']):     # running again only fetches the rest
            target.parent.mkdir(parents=True, exist_ok=True)
            part = target.with_name(target.name + '.part')
            try:
                with request(url, key, row['bucket_id'], row['name']) as got, part.open('wb') as out:
                    shutil.copyfileobj(got, out)
            except OSError as e:
                failed += 1
                print(f'  NOT downloaded: {row["bucket_id"]}/{row["name"]} ({e})')
                part.unlink(missing_ok=True)
                continue
            part.replace(target)
        kept.append({'bucket_id': row['bucket_id'], 'name': row['name'], 'type': row['type'], 'local': local})
        if number % 50 == 0:
            print(f'  {number} of {len(wanted)}')
    with (folder / 'files-index.csv').open('w', encoding='utf-8', newline='') as f:
        writer = csv.DictWriter(f, ['bucket_id', 'name', 'type', 'local'])
        writer.writeheader()
        writer.writerows(kept)
    print(f'{len(kept)} of {len(wanted)} files are in {folder / "files"}')
    if failed:
        raise Stop(f'{failed} files could not be downloaded (listed above). Run the same command again.')


def upload(folder, url, key):
    index = folder / 'files-index.csv'
    if not index.is_file():
        raise Stop(f'{index} is not there. Run the download first.')
    with index.open(encoding='utf-8', newline='') as f:
        files = list(csv.DictReader(f))
    sent, there, failed = 0, 0, 0
    for row in files:
        path = folder / row['local']
        headers = {'Content-Type': row['type'] or 'application/octet-stream', 'Content-Length': str(path.stat().st_size),
                   'x-upsert': 'false'}
        try:
            with path.open('rb') as body, request(url, key, row['bucket_id'], row['name'], data=body, method='POST',
                                                  headers=headers):
                sent += 1
        except urllib.error.HTTPError as e:
            if b'Duplicate' in e.read() or e.code == 409:
                there += 1
            else:
                failed += 1
                print(f'  NOT uploaded: {row["bucket_id"]}/{row["name"]} ({e.code})')
        except OSError as e:
            failed += 1
            print(f'  NOT uploaded: {row["bucket_id"]}/{row["name"]} ({e})')
    print(f'{sent} files uploaded, {there} were already there.')
    if failed:
        raise Stop(f'{failed} files could not be uploaded (listed above). Run the same command again.')


def main():
    ap = argparse.ArgumentParser(description='Download or upload the files people stored.')
    ap.add_argument('what', choices=['download', 'upload'])
    ap.add_argument('folder', type=Path, help='a folder made by backup.py')
    ap.add_argument('--project', help='for upload: reference of the NEW project, to confirm it')
    args = ap.parse_args()
    url, ref, key = settings()
    if args.what == 'download':
        return download(args.folder, url, key)
    what = live_project(ref) if ref else None
    if what:
        raise Stop(f'This is {what}. This script never writes to a live project.')
    if ref and args.project != ref:
        raise Stop('Nothing was uploaded. Add --project followed by the reference of your NEW project; it has to match SUPABASE_URL.')
    upload(args.folder, url, key)


if __name__ == '__main__':
    run_script(main)
