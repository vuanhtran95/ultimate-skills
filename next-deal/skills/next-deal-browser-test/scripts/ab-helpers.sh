# Helpers for testing next-deal in a real browser with agent-browser.
# Works in zsh and bash. Source it:
#   export AB_SCRIPTS=~/git/ultimate-skills/next-deal/skills/next-deal-browser-test/scripts
#   source "$AB_SCRIPTS/ab-helpers.sh"
# zsh does not word-split "$S", so always call agent-browser through `ab`.
#
# Env (optional):
#   AB_SESSION  agent-browser session name (default: next-deal-test)
#   AB_SCRIPTS  folder with measure.js and cognito-stub.js (default above)

AB_SESSION="${AB_SESSION:-next-deal-test}"
AB_SCRIPTS="${AB_SCRIPTS:-$HOME/git/ultimate-skills/next-deal/skills/next-deal-browser-test/scripts}"

ab() { agent-browser --session "$AB_SESSION" "$@"; }

# port_owner <port>: print "PID command" of whatever listens on the port, or
# nothing when it is free. Check before starting a server and before stopping one.
port_owner() {
  local pid
  for pid in $(lsof -tiTCP:"$1" -sTCP:LISTEN -n -P 2>/dev/null); do
    echo "$pid $(ps -o command= -p "$pid" | cut -c1-120)"
  done
}

# wait_for_server <url> [log] [seconds=300]: poll until the URL answers with
# any HTTP status below 500. Examples:
#   wait_for_server http://localhost:3001/health "$LOGS/api.log"
#   wait_for_server http://localhost:3000/login "$LOGS/web.log"
wait_for_server() {
  local url="$1" log="$2" limit="${3:-300}" code i
  for i in $(seq 1 $((limit / 3))); do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$url")
    if [ "$code" -ge 200 ] 2>/dev/null && [ "$code" -lt 500 ]; then
      echo "up: $url ($code)"; return 0
    fi
    sleep 3
  done
  echo "not up after ${limit}s: $url${log:+ (see $log)}"
  [ -n "$log" ] && tail -20 "$log"
  return 1
}

# stop_port <port>: stop the server listening on the port. Only for servers
# this run started: check `port_owner` first. Waits until the port is free.
stop_port() {
  local i
  [ -z "$(port_owner "$1")" ] && { echo "nothing on :$1"; return 0; }
  kill $(lsof -tiTCP:"$1" -sTCP:LISTEN -n -P 2>/dev/null)
  for i in 1 2 3 4 5 6 7 8 9 10; do
    lsof -tiTCP:"$1" -sTCP:LISTEN >/dev/null 2>&1 || { echo ":$1 free"; return 0; }
    sleep 1
  done
  echo ":$1 still busy: $(port_owner "$1")"; return 1
}

# alerts: what the page is telling the user right now. Prints alerts
# (role=alert, incl. field errors), toasts, inputs marked aria-invalid with
# their linked error text, fields the browser itself would block (a form
# without noValidate: the native "Please fill in this field." bubble) and the
# focused element.
alerts() {
  ab eval "(() => {
    const txt = e => (e.textContent || '').trim().replace(/\s+/g, ' ').slice(0, 160);
    const vis = e => !!(e.offsetWidth || e.offsetHeight || e.getClientRects().length);
    const name = e => e.name || e.id || e.getAttribute('aria-label') || e.tagName.toLowerCase();
    const a = document.activeElement;
    return {
      alerts: [...document.querySelectorAll('[role=alert]')].filter(vis).map(txt).filter(Boolean),
      toasts: [...document.querySelectorAll('[data-sonner-toast]')].map(txt),
      invalidFields: [...document.querySelectorAll('[aria-invalid=true]')].map(e => ({
        field: name(e),
        describedBy: (e.getAttribute('aria-describedby') || '').split(/\s+/).filter(Boolean)
          .map(id => document.getElementById(id)).filter(Boolean).map(txt),
      })),
      nativeValidation: [...document.forms].filter(f => !f.noValidate)
        .flatMap(f => [...f.elements].filter(e => e.willValidate && !e.checkValidity())
        .map(e => name(e) + ': ' + e.validationMessage)),
      focused: a ? a.tagName.toLowerCase() + (a.id ? '#' + a.id : '') + (a.name ? '[name=' + a.name + ']' : '') : null,
    };
  })()"
}

# measure '<json name -> css selector>': boxes, gaps and styles (see measure.js).
measure() {
  local js; js=$(<"$AB_SCRIPTS/measure.js")
  ab eval "${js%%__TARGETS__*}$1${js#*__TARGETS__}"
}

# cognito_stub '<json target -> response>': install the in-page Cognito stub
# (see cognito-stub.js for the map format). Install it again after every full
# page load.
cognito_stub() {
  local js; js=$(<"$AB_SCRIPTS/cognito-stub.js")
  ab eval "${js%%__STUBS__*}$1${js#*__STUBS__}"
}

# cognito_log: every Cognito call since the stub was installed on this page,
# with what happened to it (stubbed, blocked, or passed to the real pool).
cognito_log() {
  ab eval "window.__cognitoStub ? window.__cognitoStub.log : 'no stub on this page (it was reloaded?)'"
}
