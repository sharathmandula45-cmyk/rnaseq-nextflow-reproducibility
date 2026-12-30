#!/usr/bin/env python3
"""Build an nf-core/rnaseq samplesheet from SRA run info + GEO metadata.

Writes the four columns nf-core/rnaseq expects:
    sample,fastq_1,fastq_2,strandedness
fastq_2 is left empty because this study is single-end.

Usage:
    python3 bin/make_samplesheet.py \
        --runinfo runinfo.csv \
        --series data/series_matrix.txt.gz \
        --fastq-dir fastq \
        --groups AD Old --per-group 3 \
        --out samplesheet.csv
"""
import argparse
import csv
import gzip
import sys
from pathlib import Path


def geo_titles(series_matrix):
    """Map GSM accession -> sample title, e.g. GSM4656348 -> 20-1T-AD."""
    opener = gzip.open if str(series_matrix).endswith(".gz") else open
    titles = geo_ids = None
    with opener(series_matrix, "rt", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            if line.startswith("!Sample_title"):
                titles = [f.strip('"') for f in line.rstrip("\n").split("\t")[1:]]
            elif line.startswith("!Sample_geo_accession"):
                geo_ids = [f.strip('"') for f in line.rstrip("\n").split("\t")[1:]]
    if not titles or not geo_ids:
        sys.exit("Could not read titles/accessions from the series matrix")
    if len(titles) != len(geo_ids):
        sys.exit("Title and accession counts differ -- metadata is inconsistent")
    return dict(zip(geo_ids, titles))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runinfo", required=True)
    ap.add_argument("--series", required=True)
    ap.add_argument("--fastq-dir", default="fastq")
    ap.add_argument("--groups", nargs="+", default=["AD", "Old"])
    ap.add_argument("--per-group", type=int, default=3)
    ap.add_argument("--strandedness", default="auto",
                    help="'auto' lets the pipeline infer it with Salmon")
    ap.add_argument("--out", default="samplesheet.csv")
    a = ap.parse_args()

    titles = geo_titles(a.series)
    runs = list(csv.DictReader(open(a.runinfo)))

    picked, counts = [], {g: 0 for g in a.groups}
    for r in runs:
        gsm = r.get("SampleName", "")
        title = titles.get(gsm)
        if not title:
            continue
        group = title.rsplit("-", 1)[-1]          # "20-1T-AD" -> "AD"
        if group in counts and counts[group] < a.per_group:
            counts[group] += 1
            picked.append((title.replace("-", "_"), r["Run"], group))

    missing = [g for g, n in counts.items() if n < a.per_group]
    if missing:
        print(f"WARNING: fewer runs than asked for in: {', '.join(missing)}",
              file=sys.stderr)

    fq = Path(a.fastq_dir)
    with open(a.out, "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["sample", "fastq_1", "fastq_2", "strandedness"])
        for sample, run, _ in picked:
            w.writerow([sample, str(fq / f"{run}.fastq.gz"), "", a.strandedness])

    print(f"Wrote {a.out} with {len(picked)} samples")
    for sample, run, group in picked:
        print(f"  {sample:<14} {run:<12} {group}")
    # The accession list the download script consumes.
    Path("srr_list.txt").write_text("\n".join(r for _, r, _ in picked) + "\n")
    print("Wrote srr_list.txt")


if __name__ == "__main__":
    main()
