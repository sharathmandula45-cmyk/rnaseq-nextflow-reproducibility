#!/usr/bin/env bash
# Fetch FASTQ reads for the chosen SRA runs, keeping only the first N reads
# of each so the whole project fits on a laptop.
#
# Reads come from ENA, which serves gzipped FASTQ over plain HTTPS. The NCBI
# route needs sra-tools and an .sra -> .fastq conversion step; ENA skips both.
#
# Subsampling note: this keeps the FIRST N reads, not a random N. Reads in a
# FASTQ are in flowcell order, so the first N are a corner of the flowcell
# rather than a random draw -- fine for benchmarking a pipeline, not fine for
# estimating expression. It is recorded here because it is the kind of
# shortcut that must be stated rather than hidden.
#
#   bash download_fastq.sh [reads_per_sample]
set -euo pipefail
cd "$(dirname "$0")"

READS=${1:-2000000}          # reads per sample
LIST=srr_list.txt
OUT=fastq
mkdir -p "$OUT"

[ -s "$LIST" ] || { echo "No $LIST -- run bin/make_samplesheet.py first"; exit 1; }

api="https://www.ebi.ac.uk/ena/portal/api/filereport"

while read -r srr; do
  [ -n "$srr" ] || continue
  dest="$OUT/$srr.fastq.gz"
  if [ -s "$dest" ]; then echo "have  $dest"; continue; fi

  # ENA always returns run_accession as column 1, so the requested field is
  # column 2. Semicolons separate mate files; single-end has just the one.
  url=$(curl -fsSL "$api?accession=$srr&result=read_run&fields=fastq_ftp&format=tsv" \
        | tail -n +2 | cut -f2 | tr ';' '\n' | head -1)
  [ -n "$url" ] || { echo "no ENA record for $srr" >&2; continue; }
  url="https://${url#ftp://}"

  echo "fetch $srr  (first $READS reads)"
  # head closes the pipe once it has enough, which kills curl early -- so we
  # never download the full ~1 GB file.
  curl -fsSL "$url" 2>/dev/null | zcat 2>/dev/null \
    | head -n $((READS * 4)) | gzip > "$dest.part" || true

  if [ -s "$dest.part" ]; then
    mv "$dest.part" "$dest"
    echo "  -> $(du -h "$dest" | cut -f1)"
  else
    rm -f "$dest.part"; echo "  !! failed for $srr" >&2
  fi
done < "$LIST"

echo "Done. $(ls -1 "$OUT"/*.fastq.gz 2>/dev/null | wc -l) files in $OUT/"
