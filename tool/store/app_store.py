#!/usr/bin/env python3
"""Amud's App Store listing, by the App Store Connect API.

    app_store.py status            what's there (changes nothing)
    app_store.py submit 0.16.0     create or update that version and send it
                                   to review

    app_store.py resubmit 0.16.0   withdraw it from the review queue and submit
                                   it with the build of its own tag

Run by .github/workflows/store.yml, which has the key: ASC_KEY_ID,
ASC_ISSUER_ID and ASC_KEY_P8 (base64 of the .p8 file).
"""
import base64
import hashlib
import os
import pathlib
import re
import subprocess
import sys
import time

import jwt
import requests

API = 'https://api.appstoreconnect.apple.com'
BUNDLE = 'page.amud'
ROOT = pathlib.Path(__file__).resolve().parents[2]
SHOTS = {'APP_IPHONE_67': 'iphone-6.9', 'APP_IPHONE_61': 'iphone-6.3', 'APP_IPAD_PRO_3GEN_129': 'ipad-13'}
EDITABLE = {'PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'INVALID_BINARY'}


def token():
    key = base64.b64decode(os.environ['ASC_KEY_P8']).decode()
    now = int(time.time())
    return jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 900, 'aud': 'appstoreconnect-v1'},
                      key, algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID']})


def call(method, path, body=None, **params):
    url = path if path.startswith('http') else API + path
    for attempt in range(5):
        r = requests.request(method, url, params=params, json=body, headers={'Authorization': f'Bearer {token()}'}, timeout=90)
        if r.status_code < 500 and r.status_code != 429:
            break
        time.sleep(5 * (attempt + 1))
    if not r.ok:
        sys.exit(f'{method} {path}: {r.status_code}\n{r.text}')
    return r.json() if r.content else {}


def data(kind, attributes=None, id=None, **rel):
    d = {'type': kind}
    if id:
        d['id'] = id
    if attributes:
        d['attributes'] = attributes
    if rel:
        d['relationships'] = {k: {'data': {'type': t, 'id': i}} for k, (t, i) in rel.items()}
    return {'data': d}


def app_id():
    return call('GET', '/v1/apps', **{'filter[bundleId]': BUNDLE})['data'][0]['id']


def versions(app):
    return call('GET', f'/v1/apps/{app}/appStoreVersions', **{'filter[platform]': 'IOS', 'limit': 10})['data']


def state(v):
    return v['attributes'].get('appVersionState') or v['attributes'].get('appStoreState')


def save_shots(locale, loc):
    """Copies the listing's screenshots to old-shots/ (the workflow keeps
    them as an artifact): some may be nowhere but at Apple."""
    for s in call('GET', f'/v1/appStoreVersionLocalizations/{loc}/appScreenshotSets')['data']:
        kind = s['attributes']['screenshotDisplayType']
        folder = pathlib.Path('old-shots') / locale / kind
        folder.mkdir(parents=True, exist_ok=True)
        shots = call('GET', f"/v1/appScreenshotSets/{s['id']}/appScreenshots")['data']
        for i, shot in enumerate(shots, 1):
            a = shot['attributes']
            img = a.get('imageAsset')
            if not img:
                sys.exit(f"No image to save for {a['fileName']}")
            url = img['templateUrl'].format(w=img['width'], h=img['height'], f='png')
            r = requests.get(url, timeout=120)
            r.raise_for_status()
            (folder / f"{i:02}-{pathlib.Path(a['fileName']).stem}.png").write_bytes(r.content)
        print('  screenshots', kind, [x['attributes']['fileName'] for x in shots])


def status():
    app = app_id()
    for v in versions(app):
        a = v['attributes']
        print('version', a['versionString'], state(v), a.get('releaseType'), a['createdDate'])
    v = versions(app)
    if v:
        print('build of', v[0]['attributes']['versionString'] + ':', attached_build(v[0]['id']))
        for loc in call('GET', f"/v1/appStoreVersions/{v[0]['id']}/appStoreVersionLocalizations")['data']:
            a = loc['attributes']
            print('locale', a['locale'], "| what's new:", bool(a.get('whatsNew')), '| description:', len(a.get('description') or ''))
            print('promotional text:', a.get('promotionalText'))
            print('keywords:', a.get('keywords'))
            print(a.get('whatsNew') or '')
            save_shots(a['locale'], loc['id'])
    pages = call('GET', f'/v1/apps/{app}/appCustomProductPages', limit=50)['data']
    print('custom product pages:', len(pages))
    for p in pages:
        a = p['attributes']
        states = [x['attributes']['state'] for x in call('GET', f"/v1/appCustomProductPages/{p['id']}/appCustomProductPageVersions")['data']]
        print('  page', a['name'], '| visible:', a.get('visible'), '|', states, a.get('url'))
    for s in call('GET', '/v1/reviewSubmissions', **{'filter[app]': app, 'limit': 5})['data']:
        print('review submission', s['attributes'])
    for b in call('GET', '/v1/builds', **{'filter[app]': app, 'sort': '-uploadedDate', 'limit': 5, 'include': 'preReleaseVersion'})['data']:
        a = b['attributes']
        print('build', a['version'], a['processingState'], a['uploadedDate'], 'encryption:', a.get('usesNonExemptEncryption'))


def whats_new(version, locale):
    """The release notes as plain text, their headings and bullets kept; in
    Hebrew for the Hebrew listing, from store/app-store/whats-new/."""
    path = ROOT / f'release-notes/{version}.md'
    if not locale.startswith('en'):
        path = ROOT / f'store/app-store/whats-new/{version}.{locale}.md'
        if not path.exists():
            sys.exit(f'Write {path.relative_to(ROOT)} first: the {locale} listing needs its own words.')
    text = path.read_text()
    text = re.sub(r'^#+\s*(.+)$', lambda m: m[1], text, flags=re.M)
    text = re.sub(r'^- ', '• ', text, flags=re.M)
    return re.sub(r'\*\*|__|`', '', text).strip()[:4000]


def description(locale):
    """The listing's description, from store/app-store/metadata.md (Hebrew:
    metadata.he.md), so it never promises what the version doesn't have."""
    name = 'metadata.md' if locale.startswith('en') else f'metadata.{locale}.md'
    text = (ROOT / 'store/app-store' / name).read_text()
    m = re.search(r'^## Description.*?\n(.*?)(?=^## )', text, re.S | re.M)
    if not m or not 0 < len(m[1].strip()) <= 4000:
        sys.exit(f'No description of up to 4000 characters in {name}')
    return m[1].strip()


def build_number(version):
    """The build made on the version's tag (its commit count, as in apple.yml).
    TestFlight builds carry the same version before a release, so the newest
    build Apple has finished with may be one of those."""
    return subprocess.run(['git', 'rev-list', '--count', f'v{version}'], cwd=ROOT, check=True,
                          capture_output=True, text=True).stdout.strip()


def attached_build(vid):
    b = call('GET', f'/v1/appStoreVersions/{vid}/build').get('data')
    return b and b['attributes']['version']


def wait_for_build(app, version, minutes=60):
    number = build_number(version)
    for _ in range(minutes):
        found = call('GET', '/v1/builds', **{'filter[app]': app, 'filter[preReleaseVersion.version]': version,
                                             'filter[preReleaseVersion.platform]': 'IOS', 'filter[version]': number, 'limit': 1})['data']
        st = found[0]['attributes']['processingState'] if found else 'not uploaded'
        print('build', number, st, flush=True)
        if st == 'VALID':
            return found[0]
        if st in ('INVALID', 'FAILED'):
            sys.exit(f'Apple could not process the build: {st}')
        time.sleep(60)
    sys.exit('The build never became ready.')


def upload_shots(loc, parent='appStoreVersionLocalization', folders=None):
    """Replaces a listing's screenshots with the ones in store/app-store/ (or
    in [folders], by display type); [parent] is what [loc] is."""
    have = {s['attributes']['screenshotDisplayType']: s['id']
            for s in call('GET', f'/v1/{parent}s/{loc}/appScreenshotSets')['data']}
    for kind, folder in SHOTS.items():
        where = folders[kind] if folders else ROOT / 'store/app-store' / folder
        files = sorted(where.glob('*.png'))
        assert files, where
        sid = have.get(kind) or call('POST', '/v1/appScreenshotSets', data(
            'appScreenshotSets', {'screenshotDisplayType': kind},
            **{parent: (f'{parent}s', loc)}))['data']['id']
        # A set holds ten, so the old ones go first. They stay in the repo's
        # history, and on the version now in the store.
        for old in call('GET', f'/v1/appScreenshotSets/{sid}/appScreenshots')['data']:
            call('DELETE', f"/v1/appScreenshots/{old['id']}")
        ids = []
        for f in files[:10]:
            raw = f.read_bytes()
            shot = call('POST', '/v1/appScreenshots', data(
                'appScreenshots', {'fileName': f.name, 'fileSize': len(raw)}, appScreenshotSet=('appScreenshotSets', sid)))['data']
            for op in shot['attributes']['uploadOperations']:
                part = raw[op['offset']:op['offset'] + op['length']]
                requests.request(op['method'], op['url'], data=part, timeout=180,
                                 headers={h['name']: h['value'] for h in op['requestHeaders']}).raise_for_status()
            call('PATCH', f"/v1/appScreenshots/{shot['id']}", data(
                'appScreenshots', {'uploaded': True, 'sourceFileChecksum': hashlib.md5(raw).hexdigest()}, id=shot['id']))
            ids.append(shot['id'])
        for i in ids:
            for _ in range(60):
                st = call('GET', f'/v1/appScreenshots/{i}')['data']['attributes']['assetDeliveryState']
                if st['state'] in ('COMPLETE', 'FAILED'):
                    break
                time.sleep(5)
            if st['state'] != 'COMPLETE':
                sys.exit(f'Screenshot not accepted ({kind}): {st}')
        call('PATCH', f'/v1/appScreenshotSets/{sid}/relationships/appScreenshots',
             {'data': [{'type': 'appScreenshots', 'id': i} for i in ids]})
        print('screenshots', kind, len(ids), flush=True)


def resubmit(version):
    """Withdraws a version that waits for review with the wrong build, and
    submits it again with its own."""
    app = app_id()
    mine = next((v for v in versions(app) if v['attributes']['versionString'] == version), None)
    if not mine or state(mine) != 'WAITING_FOR_REVIEW':
        sys.exit(f'{version} is not waiting for review: {mine and state(mine)}')
    had, number = attached_build(mine['id']), build_number(version)
    print('attached build', had, '| the release is', number, flush=True)
    if had == number:
        return print('Nothing to change.')
    wait_for_build(app, version)  # before giving up the place in the queue
    for s in call('GET', '/v1/reviewSubmissions', **{'filter[app]': app, 'filter[platform]': 'IOS', 'filter[state]': 'WAITING_FOR_REVIEW'})['data']:
        items = call('GET', f"/v1/reviewSubmissions/{s['id']}/items", include='appStoreVersion')['data']
        if any((i.get('relationships', {}).get('appStoreVersion', {}).get('data') or {}).get('id') == mine['id'] for i in items):
            call('PATCH', f"/v1/reviewSubmissions/{s['id']}", data('reviewSubmissions', {'canceled': True}, id=s['id']))
            print('withdrawn', s['id'], flush=True)
    for _ in range(40):
        now = state(next(v for v in versions(app) if v['id'] == mine['id']))
        if now in EDITABLE:
            return submit(version)
        print('version:', now, flush=True)
        time.sleep(15)
    sys.exit('The version never became editable; run submit when it does.')


def submit(version):
    app = app_id()
    all_versions = versions(app)
    mine = next((v for v in all_versions if v['attributes']['versionString'] == version), None)
    if mine and state(mine) not in EDITABLE:
        sys.exit(f'{version} is {state(mine)}; nothing to submit.')
    blocking = [v for v in all_versions if v is not mine and state(v) not in EDITABLE | {'READY_FOR_SALE', 'READY_FOR_DISTRIBUTION', 'REPLACED_WITH_NEW_VERSION', 'REMOVED_FROM_SALE', 'DEVELOPER_REMOVED_FROM_SALE'}]
    if blocking:
        sys.exit('Another version is with Apple: ' + ', '.join(f"{v['attributes']['versionString']} {state(v)}" for v in blocking))
    live = next((v for v in all_versions if v['attributes'].get('versionString') != version), None)
    if live:
        for loc in call('GET', f"/v1/appStoreVersions/{live['id']}/appStoreVersionLocalizations")['data']:
            whats_new(version, loc['attributes']['locale'])  # stops here if one isn't written
            description(loc['attributes']['locale'])
            save_shots(loc['attributes']['locale'], loc['id'])
    build = wait_for_build(app, version)
    if not mine:
        draft = next((v for v in all_versions if state(v) in EDITABLE), None)
        if draft:  # App Store Connect allows one draft: it becomes this version
            mine = call('PATCH', f"/v1/appStoreVersions/{draft['id']}", data('appStoreVersions', {'versionString': version}, id=draft['id']))['data']
        else:
            mine = call('POST', '/v1/appStoreVersions', data('appStoreVersions', {
                'platform': 'IOS', 'versionString': version, 'releaseType': 'AFTER_APPROVAL'}, app=('apps', app)))['data']
    vid = mine['id']
    call('PATCH', f'/v1/appStoreVersions/{vid}/relationships/build', {'data': {'type': 'builds', 'id': build['id']}})
    first = not any(state(v) in ('READY_FOR_SALE', 'READY_FOR_DISTRIBUTION') for v in all_versions)
    for loc in call('GET', f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations')['data']:
        name = loc['attributes']['locale']
        if not first:  # Apple takes no "what's new" for an app's first version
            call('PATCH', f"/v1/appStoreVersionLocalizations/{loc['id']}",
                 data('appStoreVersionLocalizations', {'whatsNew': whats_new(version, name)}, id=loc['id']))
        # Kept in the run's log: it may have been edited at Apple only.
        print(f'--- description before ({name})\n{loc["attributes"].get("description")}\n---')
        call('PATCH', f"/v1/appStoreVersionLocalizations/{loc['id']}",
             data('appStoreVersionLocalizations', {'description': description(name)}, id=loc['id']))
        print('locale', name, flush=True)
        if name.startswith('en'):
            upload_shots(loc['id'])
    open_ = call('GET', '/v1/reviewSubmissions', **{'filter[app]': app, 'filter[platform]': 'IOS', 'filter[state]': 'READY_FOR_REVIEW'})['data']
    sub = open_[0] if open_ else call('POST', '/v1/reviewSubmissions', data('reviewSubmissions', {'platform': 'IOS'}, app=('apps', app)))['data']
    items = call('GET', f"/v1/reviewSubmissions/{sub['id']}/items", include='appStoreVersion')['data']
    if not any((i.get('relationships', {}).get('appStoreVersion', {}).get('data') or {}).get('id') == vid for i in items):
        call('POST', '/v1/reviewSubmissionItems', data('reviewSubmissionItems', None,
             reviewSubmission=('reviewSubmissions', sub['id']), appStoreVersion=('appStoreVersions', vid)))
    done = call('PATCH', f"/v1/reviewSubmissions/{sub['id']}", data('reviewSubmissions', {'submitted': True}, id=sub['id']))
    print('submitted:', done['data']['attributes'], 'with build', attached_build(vid))


if __name__ == '__main__':
    if sys.argv[1:] == ['status']:
        status()
    elif len(sys.argv) == 3 and sys.argv[1] == 'submit':
        submit(sys.argv[2])
    elif len(sys.argv) == 3 and sys.argv[1] == 'resubmit':
        resubmit(sys.argv[2])
    else:
        sys.exit(__doc__)
