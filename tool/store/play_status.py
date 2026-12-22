#!/usr/bin/env python3
"""Lists what each Google Play track has. Reads only: the edit it opens is
thrown away. PLAY_JSON is the service account's key."""
import json
import os

import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account

creds = service_account.Credentials.from_service_account_info(
    json.loads(os.environ['PLAY_JSON']), scopes=['https://www.googleapis.com/auth/androidpublisher'])
creds.refresh(Request())
base = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/page.amud/edits'
h = {'Authorization': f'Bearer {creds.token}'}
r = requests.post(base, headers=h, json={}, timeout=60)
r.raise_for_status()
edit = r.json()['id']
try:
    r = requests.get(f'{base}/{edit}/tracks', headers=h, timeout=60)
    r.raise_for_status()
    for t in r.json().get('tracks', []):
        for rel in t.get('releases', []) or [{}]:
            print(t['track'], rel.get('status'), rel.get('name'), rel.get('versionCodes'))
finally:
    requests.delete(f'{base}/{edit}', headers=h, timeout=60)
