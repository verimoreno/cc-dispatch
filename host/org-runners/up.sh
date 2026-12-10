#!/usr/bin/env bash
# Start the wearefractional org-level CI runners on this host (image lm-runner = stock + gh + psql).
# Groups (created in GitHub org settings, repo access set there):
#   lm-foraudits (foraudits only) x2, lm-cleanup (cleanup-laundry only) x2, lm-shared (both) x4
#   => each repo runs at most 6 jobs at once, 8 in total.
# From the laptop:
#   t=$(gh api -X POST orgs/wearefractional/actions/runners/registration-token --jq .token)
#   ssh lm-server-raw "RUNNER_TOKEN=$t bash -s" < host/org-runners/up.sh
set -euo pipefail
: "${RUNNER_TOKEN:?set RUNNER_TOKEN (org registration token)}"

start() { # name group
  docker rm -f "gh-runner-$1" 2>/dev/null || true
  # ponytail: 4 CPU / 6g per runner; 8 x 4 = 32 CPU on 16 threads is fine for bursty CI, lower if the fleet lags.
  docker run -d --name "gh-runner-$1" --restart unless-stopped --cpus 4 --memory 6g \
    -e RUNNER_TOKEN="$RUNNER_TOKEN" --entrypoint bash lm-runner:2.338.2 -c "
      [ -f .runner ] || ./config.sh --unattended --url https://github.com/wearefractional \
        --token \$RUNNER_TOKEN --runnergroup $2 --name lm-$1 --labels build --replace
      exec ./run.sh" >/dev/null
}

for i in 1 2; do start "fa-$i" lm-foraudits; start "cl-$i" lm-cleanup; done
for i in 1 2 3 4; do start "sh-$i" lm-shared; done
docker ps --filter name=gh-runner- --format '{{.Names}}\t{{.Status}}'
