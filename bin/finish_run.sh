#!/usr/bin/env bash
# Wait for the pipeline to finish, then run the concordance comparison.
#
# The pgrep pattern is written run[_]real on purpose: the regex matches the
# pipeline's command line but NOT this script's own command line, which
# contains the brackets literally. Without that trick a waiting loop matches
# itself and never exits.
cd "$(dirname "$0")/.."

while pgrep -f "run[_]real" > /dev/null 2>&1; do sleep 30; done

echo "=================== PIPELINE FINISHED ==================="
tr -d '\000' < real_run.log \
  | grep -aE "Succeeded|Failed|Duration|Pipeline completed|ERROR ~" | tail -8

COUNTS=results_real/star_salmon/salmon.merged.gene_counts.tsv
if [ ! -s "$COUNTS" ]; then
  echo "NO COUNTS PRODUCED -- stopping here"
  exit 1
fi
echo "counts: $(wc -l < "$COUNTS") rows"

echo
echo "=================== CONCORDANCE ==================="
conda run -n analysis python bin/compare_counts.py \
  --mine "$COUNTS" \
  --published data/counts.txt.gz \
  --gtf reference/chr22.gtf \
  --samplesheet samplesheet.csv \
  --out comparison
