#!/usr/bin/env bash
# Render a template by substituting {{VAR}} placeholders.
#   render.sh ../templates/application.yaml.tmpl APP=my-service ENV=dev TEAM=my-team
# Writes to stdout. Unsubstituted {{UPPER_CASE}} placeholders are reported on stderr and
# cause a non-zero exit, so a half-rendered file is never applied by accident.
set -euo pipefail

tmpl=${1:?usage: render.sh <template> KEY=VALUE ...}
shift
out=$(cat "$tmpl")

for pair in "$@"; do
  key=${pair%%=*}
  val=${pair#*=}
  out=${out//\{\{$key\}\}/$val}
done

printf '%s\n' "$out"

if leftovers=$(printf '%s' "$out" | grep -oE '\{\{[A-Z][A-Z0-9_]*\}\}' | sort -u); then
  if [ -n "$leftovers" ]; then
    echo "render.sh: unsubstituted placeholders in $tmpl:" >&2
    printf '%s\n' "$leftovers" >&2
    exit 1
  fi
fi
