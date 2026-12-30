#!/usr/bin/env bash
# Stop conda resolving `python` to graalpy.
#
# Several bioconda packages run a post-link script that calls Python. When
# the solver satisfies the environment's `python` dependency with graalpy
# (conda-forge ships `python-3.10.8-*_graalpy`), those scripts fail with
#   AttributeError: 'float' object has no attribute '__ceil__'
# because graalpy's float does not implement __ceil__.
#
# The fix is to pin the Python ABI to CPython for every environment conda
# builds. Pinning `python_abi=*=*cp*` constrains the implementation without
# locking a version, so each pipeline module still picks the Python it wants.
#
#   bash bin/fix_conda_graalpy.sh
set -euo pipefail

RC="$HOME/.condarc"

if grep -q "python_abi" "$RC" 2>/dev/null; then
  echo "pin already present in $RC"
else
  cat >> "$RC" <<'EOF'
pinned_packages:
  - python_abi=*=*cp*
EOF
  echo "added CPython pin to $RC"
fi

echo "--- .condarc ---"
cat "$RC"

# Drop the half-built environment so Nextflow rebuilds it with the pin.
# Nextflow names each cached environment after a hash of its environment.yml,
# so deleting the directory is enough -- the next run recreates it.
BROKEN="$HOME/.nextflow-conda/env-e07807f8a6a47fdcef9865a2cec53dc9"
if [ -d "$BROKEN" ]; then
  rm -rf "$BROKEN"
  echo "removed broken cached env"
fi

echo
echo "--- verifying the fix on the package that failed ---"
rm -rf /tmp/env_verify
if conda create -y -q --prefix /tmp/env_verify \
     -c conda-forge -c bioconda bioconductor-genomeinfodbdata=1.2.11 \
     > /tmp/env_verify.log 2>&1; then
  echo "PASS: environment built without a python pin on the command line"
  grep -E "^  python " /tmp/env_verify.log | head -2 || true
else
  echo "FAIL: still broken -- see /tmp/env_verify.log"
  grep -iE "graalpy|LinkScriptError" /tmp/env_verify.log | head -5
  exit 1
fi
rm -rf /tmp/env_verify /tmp/env_pin /tmp/env_nopin
