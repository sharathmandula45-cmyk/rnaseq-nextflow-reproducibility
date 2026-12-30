#!/usr/bin/env bash
# Copy the small, worth-keeping outputs out of the WSL run directory and into
# the Windows project folder that holds the git repo.
#
# The pipeline writes tens of GB (BAMs, indices, work/). Almost none of it
# belongs in version control. What is worth keeping is the evidence that the
# run happened and what it produced: the count matrix, MultiQC's summary, and
# Nextflow's own execution report.
#
#   bash bin/sync_results.sh <destination-directory>
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${1:?usage: sync_results.sh <destination-directory>}"

copy () {           # copy if it exists, say so either way
  if [ -e "$SRC/$1" ]; then
    mkdir -p "$DEST/$(dirname "$1")"
    cp -r "$SRC/$1" "$DEST/$1"
    echo "  + $1"
  else
    echo "  - $1 (not produced)"
  fi
}

echo "syncing from $SRC"
copy results_real/star_salmon/salmon.merged.gene_counts.tsv
copy results_real/star_salmon/salmon.merged.gene_tpm.tsv
copy results_real/multiqc/star_salmon/multiqc_report.html
copy reports/report.html
copy reports/timeline.html
copy comparison
copy samplesheet.csv
copy srr_list.txt

# A plain-text record of exactly which pipeline and tool versions ran.
copy results_real/pipeline_info/software_versions.yml
copy results_real/pipeline_info/nf_core_pipeline_software_mqc_versions.yml

echo "done -> $DEST"
