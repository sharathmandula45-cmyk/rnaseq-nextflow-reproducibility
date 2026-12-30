#!/usr/bin/env bash
# Verify every downloaded FASTQ: valid gzip, read count, read length.
# A truncated gzip still has a plausible file size, so size alone proves
# nothing -- the archive has to be decompressed end to end.
cd "$(dirname "$0")/.."

fail=0
for f in fastq/*.fastq.gz; do
  [ -e "$f" ] || { echo "no fastq files found"; exit 1; }
  name=$(basename "$f")

  if gzip -t "$f" 2>/dev/null; then
    gz="OK"
  else
    gz="TRUNCATED"
    fail=1
  fi

  lines=$(zcat "$f" 2>/dev/null | wc -l)
  reads=$((lines / 4))
  rl=$(zcat "$f" 2>/dev/null | sed -n 2p | tr -d '\n' | wc -c)
  whole=$([ $((lines % 4)) -eq 0 ] && echo yes || echo "NO - partial record")

  printf '%-28s gzip=%-10s reads=%-9s readlen=%-4s complete=%s\n' \
         "$name" "$gz" "$reads" "$rl" "$whole"
done

exit $fail
