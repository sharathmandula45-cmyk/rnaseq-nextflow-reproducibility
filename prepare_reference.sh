#!/usr/bin/env bash
# Build a chromosome 22 reference.
#
# Why not the whole genome: a STAR index of GRCh38 needs roughly 32 GB of RAM
# to build and about 30 GB on disk. This machine has 7 GB. Chromosome 22 is
# ~51 Mb (1.6% of the genome) and indexes in a few minutes inside 2 GB, while
# still exercising every step of the pipeline on real human reads.
#
# The cost: only genes on chr22 get counted. That is enough to compare my
# counts against the published ones, which is what this project is for.
#
#   bash prepare_reference.sh
set -euo pipefail
cd "$(dirname "$0")"

REL=${ENSEMBL_RELEASE:-115}
CHR=22
REF=reference
mkdir -p "$REF"

base="https://ftp.ensembl.org/pub/release-${REL}"
fa="$REF/Homo_sapiens.GRCh38.dna.chromosome.${CHR}.fa"
gtf_all="$REF/Homo_sapiens.GRCh38.${REL}.gtf.gz"
gtf="$REF/chr${CHR}.gtf"

if [ ! -s "$fa" ]; then
  echo ">> genome: chromosome $CHR"
  curl -fsSL --retry 3 \
    "${base}/fasta/homo_sapiens/dna/Homo_sapiens.GRCh38.dna.chromosome.${CHR}.fa.gz" \
    -o "$fa.gz"
  gunzip -f "$fa.gz"
fi

if [ ! -s "$gtf_all" ]; then
  echo ">> annotation (full GTF, filtered next)"
  curl -fsSL --retry 3 \
    "${base}/gtf/homo_sapiens/Homo_sapiens.GRCh38.${REL}.gtf.gz" -o "$gtf_all"
fi

if [ ! -s "$gtf" ]; then
  echo ">> filtering GTF to chromosome $CHR"
  # Keep the header lines (#) and any feature whose first column is the
  # chromosome. Ensembl GTFs name it "22", not "chr22".
  zcat "$gtf_all" | awk -v c="$CHR" '$1 ~ /^#/ || $1 == c' > "$gtf"
fi

echo
echo "fasta : $fa  ($(du -h "$fa" | cut -f1))"
echo "gtf   : $gtf ($(du -h "$gtf" | cut -f1), $(grep -vc '^#' "$gtf") features)"
echo "genes : $(awk '$3=="gene"' "$gtf" | wc -l)"
