#!/bin/bash
# Commit your work first, then run this: rebase on main, check the core, push. Retries if someone else pushed.
cd "$(dirname "$0")/.."
for i in 1 2 3; do
  git pull -q --rebase origin main || { echo "REBASE CONFLICT: fix, git rebase --continue, rerun"; exit 1; }
  tools/import.sh
  tools/play.sh tests/core_deck.gd > /tmp/sync_$$.log 2>&1 || { tail -30 /tmp/sync_$$.log; echo "CORE TEST FAILED: not pushed"; exit 1; }
  git push -q origin HEAD:main && { echo pushed; exit 0; }
done
exit 1
