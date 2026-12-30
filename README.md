# Reproducing a published RNA-seq dataset from raw reads with nf-core/rnaseq

Most reanalyses start from the count matrix an author uploaded and trust it.
This project does not. It takes the **raw FASTQ reads** behind
[GSE153873](https://www.ncbi.nlm.nih.gov/geo/query/acc.cgi?acc=GSE153873)
(SRA study `SRP270338`, Alzheimer's temporal lobe), runs them through
**nf-core/rnaseq v3.28.0** on a laptop, and asks a single question:

> **Do the counts I generate agree with the counts the authors published?**

It is the companion to
[alzheimers-bulk-rnaseq](https://github.com/sharathmandula45-cmyk/alzheimers-bulk-rnaseq),
where I ran DESeq2 on the authors' published matrix for this same study. That
project assumed the counts were right. This one checks.

> **Status:** infrastructure, pipeline configuration and the full run recipe
> are complete and reproducible. The concordance numbers from the six-sample
> run are added in a follow-up commit once the run finishes.

## Stack

| | |
|---|---|
| Workflow manager | Nextflow 26.10 |
| Pipeline | nf-core/rnaseq 3.28.0 (pinned with `-r`) |
| Software provisioning | conda (Miniforge) |
| Platform | Ubuntu 26.04 on WSL2, 12 cores, **7 GB RAM** |
| Samples | 6 (3 Alzheimer's, 3 aged control), single-end 74 bp |

## Running it

```bash
bash setup_wsl.sh                 # Java 21, Nextflow, Miniforge -- all into $HOME, no sudo
bash run_test.sh                  # pipeline's own test data: proves the stack works

python3 bin/make_samplesheet.py \
    --runinfo runinfo.csv --series data/series_matrix.txt.gz \
    --groups AD Old --per-group 3 --out samplesheet.csv
bash download_fastq.sh 2000000    # 2M reads per sample, streamed from ENA
bash prepare_reference.sh         # chromosome 22 genome + annotation
bash bin/check_fastq.sh           # verify every archive decompresses whole
bash run_real.sh                  # the real run

python3 bin/compare_counts.py \
    --mine results_real/star_salmon/salmon.merged.gene_counts.tsv \
    --published ../bulk_rnaseq_ad/data/counts.txt.gz \
    --gtf reference/chr22.gtf --samplesheet samplesheet.csv
```

## Fitting a cluster pipeline onto a laptop

nf-core pipelines are written for HPC. A STAR index of the full human genome
requests **72 GB of RAM**; this machine has 7 GB. Two changes make it run:

**1. Cap every resource request** (`conf/laptop.config`). Nextflow's
`resourceLimits` hands a task the ceiling instead of refusing to schedule it:

```groovy
process {
    resourceLimits = [ cpus: 10, memory: 6.GB, time: 24.h ]
}
```

This is the same mechanism you would use to match a real cluster queue, not a
laptop-only hack.

**2. Use chromosome 22 as the reference.** chr22 is ~51 Mb, 1.6% of the
genome, and indexes in minutes inside 2 GB — while still exercising every
stage of the pipeline on real human reads. The cost is that only the 1,747
genes on chr22 are counted, which is enough to compare against the published
matrix.

## Deliberate shortcuts, stated rather than hidden

- **2M reads per sample**, not the full ~15M, and they are the **first** 2M
  rather than a random sample. Reads sit in flowcell order, so this is a
  corner of the flowcell. Fine for benchmarking a pipeline; not fine for
  estimating expression.
- **Chromosome 22 only**, so no genome-wide statement can be made.
- **conda instead of containers.** Docker Desktop needs interactive first-run
  setup on Windows. conda is officially supported by nf-core and pins the same
  tool versions; containers remain the better choice where they are available.
- Several QC steps are skipped in `run_real.sh` (`--skip_dupradar`,
  `--skip_preseq`, `--skip_stringtie`) because they add runtime without
  changing gene counts. They would stay on in a real analysis.

## Problems hit along the way

Worth recording, because these are what the work actually consists of:

1. **No sudo on the WSL box.** Java, Nextflow and conda all went into `$HOME`
   rather than fighting for root. `setup_wsl.sh` does this unattended.
2. **`~/.bashrc` is not read by scripts.** Ubuntu's `.bashrc` returns early
   for non-interactive shells, so `PATH` exports placed there are invisible to
   `bash -lc`. Moved to `~/.nextflow_env`, sourced from `~/.profile`.
3. **Nextflow's strict config parser.** `def` variable declarations cannot be
   mixed with config blocks, so timestamped report filenames had to go.
4. **A silent failure that still produced output.** The ENA API always returns
   `run_accession` as column 1, so reading the URL from column 1 yielded the
   accession instead. The download pipeline then wrote six valid, **empty**
   20-byte gzip files and reported "Done". File size alone would not have
   caught it; `bin/check_fastq.sh` decompresses each archive end to end and
   counts records instead.

## Layout

| Path | Purpose |
|---|---|
| `setup_wsl.sh` | Installs Java, Nextflow, Miniforge into `$HOME` |
| `conf/laptop.config` | Resource caps, conda cache, run reports |
| `bin/make_samplesheet.py` | SRA run info + GEO metadata → nf-core samplesheet |
| `download_fastq.sh` | Streams the first N reads per run from ENA |
| `prepare_reference.sh` | chr22 genome and filtered annotation |
| `bin/check_fastq.sh` | Integrity check on every downloaded archive |
| `run_test.sh` / `run_real.sh` | The two pipeline runs |
| `bin/compare_counts.py` | My counts vs the published counts |

## Related

- [alzheimers-bulk-rnaseq](https://github.com/sharathmandula45-cmyk/alzheimers-bulk-rnaseq) — DESeq2 differential expression on this study's published counts
- [Single-cell capstone](https://github.com/sharathmandula45-cmyk/biot6900/tree/main/capstone%20project) — the same disease across 12 brain cell types in 84 donors
