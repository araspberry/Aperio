#!/bin/zsh
# Checks a reading-plan file before you upload it.
#   Tools/check-plans.sh PlanCatalog/catalog.json            # check the plans
#   Tools/check-plans.sh PlanCatalog/catalog.json --photos   # also open every photo link
set -e
file=${1:?Give the plan file to check, e.g. PlanCatalog/catalog.json}
cd "$(dirname "$0")/.."
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
export PLAN_CATALOG="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
[[ "$2" == "--photos" ]] && export PLAN_CHECK_PHOTOS=1
python3 -I Tools/tidy-plans.py "$PLAN_CATALOG"
scratch=(); [[ -n "$SPM_SCRATCH" ]] && scratch=(--scratch-path "$SPM_SCRATCH")
if swift test "${scratch[@]}" --filter RemotePlansTests/testCheckAPlanFile 2>&1 | tee /tmp/aperio-plan-check.log | grep -E "✅|⚠️|error:|Plan “" ; then :; fi
grep -q "with 0 failures" /tmp/aperio-plan-check.log && echo "Ready to upload." || { echo "Fix the problems above, then check again."; exit 1; }
