#!/usr/bin/env bash
# Run nf-core/rnaseq on real reads from GSE153873 (SRA study SRP270338),
# the same study whose published counts I analysed in my bulk DESeq2 project.
# The point is to regenerate the counts from FASTQ and see whether they agree.
#
#   bash run_real.sh
set -euo pipefail
cd "$(dirname "$0")"

PIPELINE_VERSION=3.28.0

[ -s samplesheet.csv ] || { echo "Missing samplesheet.csv"; exit 1; }
[ -s reference/chr22.gtf ] || { echo "Run prepare_reference.sh first"; exit 1; }

nextflow run nf-core/rnaseq \
  -r "$PIPELINE_VERSION" \
  -profile conda \
  -c conf/laptop.config \
  --input samplesheet.csv \
  --outdir results_real \
  --fasta "$PWD/reference/Homo_sapiens.GRCh38.dna.chromosome.22.fa" \
  --gtf   "$PWD/reference/chr22.gtf" \
  --skip_bbsplit \
  --skip_umi_extract \
  --skip_dupradar \
  --skip_preseq \
  --skip_stringtie \
  -resume

# Notes on the skips: these are QC and transcript-assembly steps that add
# considerable runtime without changing the gene counts this project compares.
# They would stay switched on for a real analysis.
