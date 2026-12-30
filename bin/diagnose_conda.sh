#!/usr/bin/env bash
# Why the SummarizedExperiment conda environment failed.
#
# Symptom: the post-link script of bioconductor-genomeinfodbdata dies with
#   AttributeError: 'float' object has no attribute '__ceil__'
# Suspected cause: the solver satisfied this environment's Python dependency
# with graalpy (a GraalVM Python) instead of CPython, and graalpy's float
# does not implement __ceil__.
#
# This script tests that theory by building the same package two ways.

set -u
echo "### A: no python pin (reproduce the failure) ###"
rm -rf /tmp/env_nopin
conda create -y -q --prefix /tmp/env_nopin \
  -c conda-forge -c bioconda bioconductor-genomeinfodbdata=1.2.11 \
  > /tmp/env_nopin.log 2>&1
echo "exit=$?"
grep -iE "graalpy|post-link|AttributeError|LinkScriptError" /tmp/env_nopin.log | head -5

echo
echo "### B: pinned to CPython ###"
rm -rf /tmp/env_pin
conda create -y -q --prefix /tmp/env_pin \
  -c conda-forge -c bioconda "python=3.12" bioconductor-genomeinfodbdata=1.2.11 \
  > /tmp/env_pin.log 2>&1
echo "exit=$?"
grep -iE "graalpy|post-link|AttributeError|LinkScriptError" /tmp/env_pin.log | head -5
ls /tmp/env_pin/bin/python* 2>/dev/null | head -3
