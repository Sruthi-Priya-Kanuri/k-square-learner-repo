#!/usr/bin/env bash
# Day 7 setup check. Run it in Cloud Shell:  bash ~/fde/scripts/day-07-ready.sh
# It installs nothing and changes nothing: it only checks. Safe to run again.
set -euo pipefail

DAY="$(cd "$(dirname "$0")/.." && pwd)/days/day-07"

echo "1/3 Checking the Day 7 files..."
for f in build-prompt.txt task.md handler-card.md feedback-log.md decision.md report-template.md \
  prototype-v1/{index.html,style.css,index.tsx,App.tsx,data/claims.ts,dist/app.js} \
  prototype-v1/components/{ClaimsInbox,AiSummary,Decision}.tsx prototype-v1/lib/{react.production.min.js,react-dom.production.min.js}; do
  [ -f "$DAY/$f" ] || { echo "Day 7 file missing: $f. Do Step 2 of the setup guide again, then run this again."; exit 1; }
done

echo "2/3 Counting the claims in the brief..."
CLAIMS="$(grep -c '"claim_id"' "$DAY/build-prompt.txt" || true)"
[ "$CLAIMS" = "10" ] || { echo "Something is wrong: expected 10 claims, got $CLAIMS."; exit 1; }

echo "3/3 Opening the prototype the way a browser does..."
python3 - "$DAY/prototype-v1" <<'PY'
import functools, http.server, sys, threading, urllib.request
class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args): pass
# Port 0 means "any free port", so this works even if 8080 is already in use
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=sys.argv[1]))
threading.Thread(target=server.serve_forever, daemon=True).start()
page = urllib.request.urlopen(f"http://127.0.0.1:{server.server_port}/").read().decode()
assert 'id="root"' in page
PY
echo "Day 7 ready: the brief has 10 claims and the prototype opens."
