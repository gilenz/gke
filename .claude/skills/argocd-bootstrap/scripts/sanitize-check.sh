#!/usr/bin/env bash
# Gate: fail if output carries another organization's identifiers, a leftover
# placeholder, or anything that looks like a credential.
#   sanitize-check.sh <dir-or-file> [...]
# Exit 0 = clean. Non-zero = blocker, not a warning.
set -uo pipefail

targets=("$@")
[ ${#targets[@]} -eq 0 ] && targets=(".")

# Identifiers that must never appear in generated output or in this skill.
# Extend when onboarding a new source organization.
ORG_PATTERNS='agmatix|growerstechinc|agpulse|jumpcloud|nglz|kubernetes-nglz-tf'
APP_PATTERNS='\brmp\b|audit-trail|agintell|\baxiom\b|canopy|sample-product|xrf-nir|preview-expiry|base-chart|\bbayer\b'
ID_PATTERNS='637423199064|969601941136|800144286249|173713078254|494081594981|350267310412|5229130'
MISC_PATTERNS='argocd-updates|\.agmatix\.com'

# Credential-shaped strings.
SECRET_PATTERNS='BEGIN [A-Z ]*PRIVATE KEY|gh[pousr]_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}'

# Unrendered placeholders. Argo CD notification templates legitimately contain
# {{.app...}}, so only UPPER_CASE placeholders count.
PLACEHOLDER='\{\{[A-Z][A-Z0-9_]*\}\}'

fail=0
scan() {
  local label=$1 pattern=$2 extra=${3:-}
  local hits
  # shellcheck disable=SC2086
  hits=$(grep -rInE $extra --exclude-dir=.git --exclude='sanitize-check.sh' \
          -e "$pattern" -- "${targets[@]}" 2>/dev/null)
  if [ -n "$hits" ]; then
    echo "FAIL: $label"
    printf '%s\n' "$hits" | sed 's/^/  /'
    fail=1
  else
    echo "ok:   $label"
  fi
}

scan "source-organization names" "$ORG_PATTERNS" "-i"
scan "source application names"  "$APP_PATTERNS" "-i"
scan "account / app IDs"         "$ID_PATTERNS"
scan "other source identifiers"  "$MISC_PATTERNS" "-i"
scan "credential-shaped strings" "$SECRET_PATTERNS"

# Placeholders are expected inside templates/ - only rendered output must be clean.
case " ${targets[*]} " in
  *templates*|*" . "*) ;;
  *) scan "unrendered placeholders" "$PLACEHOLDER" ;;
esac

echo
[ "$fail" -eq 0 ] && echo "sanitize-check: PASS" || echo "sanitize-check: FAIL - do not ship"
exit "$fail"
