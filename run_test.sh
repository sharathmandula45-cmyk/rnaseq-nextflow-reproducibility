#!/usr/bin/env bash
# Smoke test: run nf-core/rnaseq on the pipeline's own tiny dataset.
# Proves the whole stack works (Nextflow, conda, references, every process)
# before spending hours on real data.
#
#   bash run_test.sh
set -euo pipefail
cd "$(dirname "$0")"

PIPELINE_VERSION=3.28.0   # pinned: -r is how a Nextflow run is made reproducible

nextflow run nf-core/rnaseq \
  -r "$PIPELINE_VERSION" \
  -profile test,conda \
  -c conf/laptop.config \
  --outdir results_test \
  -resume
