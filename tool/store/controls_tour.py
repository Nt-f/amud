#!/usr/bin/env python3
"""controls_tour.py DEVICE OUTDIR [NAMES...]

Opens Amud's screens on a booted simulator, taps through their menus, sheets
and dialogs (tour/*.yaml, run by Maestro) and saves screenshots, to see the
iOS controls as they really are: no test on another system draws UIKit's.
Needs a build made with
  flutter build ios --simulator --debug --dart-define=AMUD_STORE_SCENES=true
installed on DEVICE, and maestro on the PATH. A label that isn't found is
passed over, so look at every picture. It fails when the app threw anything.

Maestro takes over a minute to start, so one run of it does every screen. A
flow can't run simctl itself: tour/open.js asks the little server here to.
"""
import glob, os, shutil, subprocess, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

device, out = sys.argv[1], os.path.abspath(sys.argv[2])
here = os.path.dirname(os.path.abspath(__file__))
flows = sorted(glob.glob(os.path.join(here, 'tour', '*.yaml')))
if sys.argv[3:]:
    # extra/ is only run by name.
    flows = [f for f in sorted(flows + glob.glob(os.path.join(here, 'tour', 'extra', '*.yaml'))) if os.path.basename(f)[:-5] in sys.argv[3:]]


def simctl(*args):
    return subprocess.run(['xcrun', 'simctl', *args], capture_output=True, text=True)


def find_prefs():
    found = simctl('get_app_container', device, 'page.amud', 'group.page.amud').stdout.strip()
    if not found:
        sys.exit('Amud is not installed on ' + device)
    return found + '/Library/Preferences/group.page.amud'


prefs = find_prefs()


class Server(BaseHTTPRequestHandler):
    def do_GET(self):
        global prefs
        url = urlparse(self.path)
        body = 'ok'
        if url.path == '/open':
            simctl('terminate', device, 'page.amud')
            # The route widgets leave for the app, read at launch: unlike
            # openurl, it opens without iOS's "Open in Amud?" prompt.
            simctl('spawn', device, 'defaults', 'write', prefs, 'amudPendingRoute', '-string', parse_qs(url.query)['url'][0])
            simctl('launch', device, 'page.amud')
        elif url.path == '/fresh':
            # As a new user has it: no data, no permission asked for yet.
            # AMUD_APP is the Runner.app to install.
            simctl('uninstall', device, 'page.amud')
            simctl('install', device, os.environ['AMUD_APP'])
            prefs = find_prefs()
        elif url.path == '/pause':
            time.sleep(3)
        elif url.path == '/taken':
            # The app removes the route when it takes it.
            waiting = simctl('spawn', device, 'defaults', 'read', prefs, 'amudPendingRoute').returncode == 0
            time.sleep(2)
            body = 'no' if waiting else 'yes'
        self.send_response(200)
        self.end_headers()
        self.wfile.write(body.encode())

    def log_message(self, *args):
        pass


threading.Thread(target=ThreadingHTTPServer(('127.0.0.1', 8765), Server).serve_forever, daemon=True).start()
os.makedirs(out, exist_ok=True)
raw = os.path.join(out, 'maestro')
started = time.time()
# What the app prints: an exception on the way shows here and not always in a
# picture, and the first is the one to look at.
applog = os.path.join(out, 'app.log')
log = subprocess.Popen(['xcrun', 'simctl', 'spawn', device, 'log', 'stream', '--style', 'compact', '--level', 'debug',
                        '--predicate', 'process == "Runner" AND (eventMessage CONTAINS "flutter" OR subsystem CONTAINS "flutter")'],
                       stdout=open(applog, 'w'), stderr=subprocess.STDOUT)
code = subprocess.run(['maestro', '--device', device, 'test', '--test-output-dir', raw, *flows]).returncode
print(f'{len(flows)} screens in {time.time() - started:.0f} s, maestro exit {code}')
log.terminate()
log.wait()
thrown = [l for l in open(applog, errors='replace') if 'EXCEPTION CAUGHT' in l or 'Unhandled Exception' in l]
for line in thrown[:20]:
    print('THROWN', line.strip()[:300])

# Maestro files each flow's pictures in folders of its own.
wanted = {os.path.basename(f)[:-5] for f in flows}
found = set()
for png in glob.glob(os.path.join(raw, '**', '*.png'), recursive=True):
    name = os.path.basename(png)
    flow = next((w for w in wanted if name.startswith(w)), None)
    if flow:
        shutil.copy(png, os.path.join(out, name))
        found.add(flow)
missing = sorted(wanted - found)
if missing:
    sys.exit('No pictures of: ' + ', '.join(missing))
if thrown:
    sys.exit(f'{len(thrown)} exceptions in the app: see app.log')
sys.exit(code)
