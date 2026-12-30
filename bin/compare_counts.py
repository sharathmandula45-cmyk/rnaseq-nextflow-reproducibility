#!/usr/bin/env python3
"""Compare the counts I generated against the counts the authors published.

This is the point of the whole project: a pipeline that runs is not the same
as a pipeline that is right. The published GEO matrix (GSE153873, STAR counts)
is the reference; my nf-core/rnaseq run on the same raw reads is the test.

Agreement will not be perfect and should not be, because:
  - I used the first 2M reads per sample, the authors used all ~15M
  - I aligned to chromosome 22 only, they used the whole genome
  - different aligner/annotation versions assign some reads differently
What matters is whether the per-gene relationship is tight and unbiased.

Usage:
    python3 bin/compare_counts.py \
        --mine results_real/star_salmon/salmon.merged.gene_counts.tsv \
        --published ../bulk_rnaseq_ad/data/counts.txt.gz \
        --gtf reference/chr22.gtf \
        --samplesheet samplesheet.csv \
        --out comparison
"""
import argparse
import gzip
import re
from pathlib import Path

import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from scipy.stats import pearsonr, spearmanr


def chr22_gene_names(gtf):
    """Gene symbols annotated on chr22, from the GTF used for the run."""
    names = set()
    with open(gtf) as fh:
        for line in fh:
            if line.startswith("#"):
                continue
            f = line.split("\t")
            if len(f) > 2 and f[2] == "gene":
                m = re.search(r'gene_name "([^"]+)"', f[8])
                if m:
                    names.add(m.group(1))
    return names


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mine", required=True)
    ap.add_argument("--published", required=True)
    ap.add_argument("--gtf", required=True)
    ap.add_argument("--samplesheet", required=True)
    ap.add_argument("--out", default="comparison")
    a = ap.parse_args()

    out = Path(a.out)
    out.mkdir(exist_ok=True)

    mine = pd.read_csv(a.mine, sep="\t")
    # nf-core writes gene_id and gene_name columns ahead of the samples.
    idcols = [c for c in ("gene_id", "gene_name") if c in mine.columns]
    key = "gene_name" if "gene_name" in mine.columns else "gene_id"
    mine = mine.set_index(key).drop(columns=[c for c in idcols if c != key],
                                    errors="ignore")
    mine = mine.groupby(level=0).sum()

    opener = gzip.open if a.published.endswith(".gz") else open
    with opener(a.published, "rt") as fh:
        pub = pd.read_csv(fh, sep="\t", index_col=0)

    # Sample names: mine are like 20_1T_AD, the published are 20-1T-AD.
    sheet = pd.read_csv(a.samplesheet)
    pairs = []
    for s in sheet["sample"]:
        published_name = s.replace("_", "-")
        if s in mine.columns and published_name in pub.columns:
            pairs.append((s, published_name))
    if not pairs:
        raise SystemExit("No sample names matched between the two matrices")

    genes = chr22_gene_names(a.gtf)
    shared = sorted(genes & set(mine.index) & set(pub.index))
    print(f"chr22 genes in annotation : {len(genes)}")
    print(f"shared with both matrices : {len(shared)}")
    print(f"samples compared          : {len(pairs)}\n")

    rows = []
    n = len(pairs)
    ncol = min(3, n)
    nrow = int(np.ceil(n / ncol))
    fig, axes = plt.subplots(nrow, ncol, figsize=(4.2 * ncol, 4.0 * nrow),
                             squeeze=False)

    for ax, (mine_s, pub_s) in zip(axes.ravel(), pairs):
        x = pub.loc[shared, pub_s].astype(float)
        y = mine.loc[shared, mine_s].astype(float)
        # Counts-per-million puts the two on the same scale despite very
        # different library sizes (2M reads vs ~15M).
        xc = x / x.sum() * 1e6
        yc = y / y.sum() * 1e6
        keep = (xc > 1) & (yc > 1)        # drop genes absent from both
        lx, ly = np.log2(xc[keep]), np.log2(yc[keep])

        r = pearsonr(lx, ly)[0]
        rho = spearmanr(xc[keep], yc[keep])[0]
        rows.append({"sample": mine_s, "genes": int(keep.sum()),
                     "pearson_log2CPM": round(r, 4),
                     "spearman_CPM": round(rho, 4)})

        ax.scatter(lx, ly, s=6, alpha=0.3, color="#2166AC", edgecolors="none")
        lim = [min(lx.min(), ly.min()), max(lx.max(), ly.max())]
        ax.plot(lim, lim, color="#B2182B", lw=1, ls="--")
        ax.set_title(f"{mine_s}\nr = {r:.3f}, rho = {rho:.3f}", fontsize=10)
        ax.set_xlabel("published log2 CPM")
        ax.set_ylabel("my pipeline log2 CPM")

    for ax in axes.ravel()[n:]:
        ax.axis("off")
    fig.suptitle("My nf-core/rnaseq counts vs the published GEO counts "
                 "(chr22 genes)", y=1.0)
    fig.tight_layout()
    fig.savefig(out / "counts_concordance.png", dpi=150, bbox_inches="tight")

    df = pd.DataFrame(rows)
    df.to_csv(out / "concordance.csv", index=False)
    print(df.to_string(index=False))
    print(f"\nmean Pearson (log2 CPM): {df['pearson_log2CPM'].mean():.4f}")
    print(f"wrote {out}/counts_concordance.png and {out}/concordance.csv")


if __name__ == "__main__":
    main()
