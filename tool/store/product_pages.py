#!/usr/bin/env python3
"""Amud's custom product pages on the App Store.

    product_pages.py status              the pages at Apple and what's on them
    product_pages.py submit PAGE...      make those pages and send them to
                                         review ("all" for every one)
    product_pages.py submit --replace PAGE...
                                         also where a draft has content already

The words come from store/app-store/custom-pages.md, the screenshots from
store/app-store/pages/<page>/<slot>/. Run by .github/workflows/store.yml, with
app_store.py's keys.
"""
import re
import sys

from app_store import ROOT, SHOTS, app_id, call, data, upload_shots

# The heading in custom-pages.md, and the page in pages.json.
PAGES = {
    'ashkenaz': 'Ashkenaz', 'sefard': 'Sefard', 'edot-hamizrach': 'Edot HaMizrach', 'chabad': 'Chabad',
    'omer': 'Sefiras HaOmer', 'bentcher': 'Bentcher', 'zmanim': 'Zmanim & Shabbos',
}
LOCALE = 'en-US'


def words(page):
    text = (ROOT / 'store/app-store/custom-pages.md').read_text()
    m = re.search(rf'^## {re.escape(PAGES[page])}\n(.*?)(?=^## )', text, re.S | re.M)
    keywords = re.search(r'\*\*Keywords:\*\* (.+)', m[1])[1]
    promo = re.search(r'\*\*Promotional text:\*\* (.+)', m[1])[1].strip()
    if len(promo) > 170:
        sys.exit(f'{page}: the promotional text has {len(promo)} characters, over 170')
    return [k.strip() for k in keywords.split(',')], promo


def shots(page):
    folders = {kind: ROOT / 'store/app-store/pages' / page / slot for kind, slot in SHOTS.items()}
    for f in folders.values():
        if not list(f.glob('*.png')):
            sys.exit(f'No screenshots in {f.relative_to(ROOT)}')
    return folders


def at_apple(app):
    return {p['attributes']['name']: p for p in call('GET', f'/v1/apps/{app}/appCustomProductPages', limit=50)['data']}


def versions_of(page_id):
    return call('GET', f'/v1/appCustomProductPages/{page_id}/appCustomProductPageVersions')['data']


def localizations(version):
    return call('GET', f'/v1/appCustomProductPageVersions/{version}/appCustomProductPageLocalizations')['data']


def content(loc):
    """What a page's localization has: text, screenshots by set, keywords."""
    sets = {}
    for s in call('GET', f"/v1/appCustomProductPageLocalizations/{loc['id']}/appScreenshotSets")['data']:
        sets[s['attributes']['screenshotDisplayType']] = [
            x['attributes']['fileName'] for x in call('GET', f"/v1/appScreenshotSets/{s['id']}/appScreenshots")['data']]
    keywords = [k['id'] for k in call('GET', f"/v1/appCustomProductPageLocalizations/{loc['id']}/searchKeywords")['data']]
    return loc['attributes'].get('promotionalText'), {k: v for k, v in sets.items() if v}, keywords


def status():
    app = app_id()
    print('keywords that can be given:', [k['id'] for k in call('GET', f'/v1/apps/{app}/searchKeywords', **{'filter[platform]': 'IOS', 'filter[locale]': LOCALE, 'limit': 200})['data']])
    for name, p in at_apple(app).items():
        for v in versions_of(p['id']):
            print('page', name, v['attributes'])
            for loc in localizations(v['id']):
                promo, sets, keywords = content(loc)
                print('  ', loc['attributes']['locale'], '| text:', promo, '| screenshots:', sets, '| keywords:', keywords)


def make(app, page, replace):
    """The page as a draft with its words and screenshots; its version's id."""
    keywords, promo = words(page)
    folders = shots(page)
    known = {k['id'] for k in call('GET', f'/v1/apps/{app}/searchKeywords', **{'filter[platform]': 'IOS', 'filter[locale]': LOCALE, 'limit': 200})['data']}
    by_text = {k.lower(): k for k in known}
    missing = [k for k in keywords if k not in by_text]
    if missing:
        sys.exit(f'{page}: not in the live keyword field: {missing} (it has {sorted(known)})')
    name = PAGES[page]
    p = at_apple(app).get(name)
    if not p:
        # Apple takes a page with its first version and language in one request.
        p = call('POST', '/v1/appCustomProductPages', {
            'data': {'type': 'appCustomProductPages', 'attributes': {'name': name}, 'relationships': {
                'app': {'data': {'type': 'apps', 'id': app}},
                'appCustomProductPageVersions': {'data': [{'type': 'appCustomProductPageVersions', 'id': '${version}'}]}}},
            'included': [
                {'type': 'appCustomProductPageVersions', 'id': '${version}', 'relationships': {
                    'appCustomProductPageLocalizations': {'data': [{'type': 'appCustomProductPageLocalizations', 'id': '${en}'}]}}},
                {'type': 'appCustomProductPageLocalizations', 'id': '${en}', 'attributes': {'locale': LOCALE, 'promotionalText': promo}}],
        })['data']
        fresh = True
    else:
        fresh = False
    drafts = [v for v in versions_of(p['id']) if v['attributes']['state'] in ('PREPARE_FOR_SUBMISSION', 'REJECTED')]
    if not drafts:
        busy = [v['attributes']['state'] for v in versions_of(p['id'])]
        if any(s in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'READY_FOR_REVIEW', 'ACCEPTED') for s in busy):
            print(page, 'is with Apple already:', busy)
            return None
        drafts = [call('POST', '/v1/appCustomProductPageVersions', data(
            'appCustomProductPageVersions', appCustomProductPage=('appCustomProductPages', p['id'])))['data']]
        fresh = True
    version = drafts[0]['id']
    loc = next((x for x in localizations(version) if x['attributes']['locale'] == LOCALE), None)
    if loc and not fresh:
        old = content(loc)
        if any(old):
            print(page, 'draft had:', old)
            if not replace and old[0] != promo:
                sys.exit(f'{page}: the draft at Apple has content; look at it, then use --replace')
    if not loc:
        loc = call('POST', '/v1/appCustomProductPageLocalizations', data(
            'appCustomProductPageLocalizations', {'locale': LOCALE, 'promotionalText': promo},
            appCustomProductPageVersion=('appCustomProductPageVersions', version)))['data']
    call('PATCH', f"/v1/appCustomProductPageLocalizations/{loc['id']}", data(
        'appCustomProductPageLocalizations', {'promotionalText': promo}, id=loc['id']))
    upload_shots(loc['id'], 'appCustomProductPageLocalization', folders)
    have = {k['id'] for k in call('GET', f"/v1/appCustomProductPageLocalizations/{loc['id']}/searchKeywords")['data']}
    add = [by_text[k] for k in keywords if by_text[k] not in have]
    if add:
        call('POST', f"/v1/appCustomProductPageLocalizations/{loc['id']}/relationships/searchKeywords",
             {'data': [{'type': 'appKeywords', 'id': k} for k in add]})
    print('ready:', page, keywords, flush=True)
    return version


def submit(pages, replace):
    for page in pages:  # all of it is there before anything is made
        words(page), shots(page)
    app = app_id()
    made = [v for v in (make(app, page, replace) for page in pages) if v]
    if not made:
        return
    open_ = call('GET', '/v1/reviewSubmissions', **{'filter[app]': app, 'filter[platform]': 'IOS', 'filter[state]': 'READY_FOR_REVIEW'})['data']
    sub = open_[0] if open_ else call('POST', '/v1/reviewSubmissions', data('reviewSubmissions', {'platform': 'IOS'}, app=('apps', app)))['data']
    for version in made:
        call('POST', '/v1/reviewSubmissionItems', data('reviewSubmissionItems', None,
             reviewSubmission=('reviewSubmissions', sub['id']), appCustomProductPageVersion=('appCustomProductPageVersions', version)))
    done = call('PATCH', f"/v1/reviewSubmissions/{sub['id']}", data('reviewSubmissions', {'submitted': True}, id=sub['id']))
    print('submitted:', len(made), 'pages', done['data']['attributes'])


if __name__ == '__main__':
    args = sys.argv[1:]
    replace = '--replace' in args
    args = [a for a in args if a != '--replace']
    if args == ['status']:
        status()
    elif len(args) > 1 and args[0] == 'submit' and all(a in PAGES or a == 'all' for a in args[1:]):
        submit(list(PAGES) if 'all' in args else args[1:], replace)
    else:
        sys.exit(__doc__)
