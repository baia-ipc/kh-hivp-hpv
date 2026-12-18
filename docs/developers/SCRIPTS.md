# Scripts documentation

This document describes each script in `scripts/`, its purpose, where it is
used in the pipeline (if applicable), and the key parameters or environment
inputs that affect behavior. Scripts are grouped in concern-based
subdirectories that mirror the section headers below.

## Centrifuge bucketing and taxonomy processing

### `scripts/taxonomy_assignment/compute_lca.py`
Purpose: Compute the lowest common ancestor (LCA) for each read in Centrifuge
TSV output. This collapses multiple taxonomic hits to a single assignment that
is used by the bucketing pipeline.
Key parameters:
- `<nodesdmp>`: NCBI taxonomy `nodes.dmp` file.
- `<centrifuge_tsv>`: Centrifuge tabular output file.
- `<outfile>`: output TSV with read IDs and LCA tax IDs.

### `scripts/taxonomy_assignment/assign_to_buckets.py`
Purpose: Assign each taxonomic ID in a TSV to a bucket head (taxonomy node).
This is the core step for bucketing reads into curated taxonomic categories.
Key parameters:
- `<nodesdmp>`: NCBI taxonomy `nodes.dmp`.
- `<tsv_file>` / `<column>`: input TSV and 1-based taxid column.
- `<bucket_heads>...`: list of bucket head taxids.
- `<outfile>`: output TSV with appended bucket column.

### `scripts/taxonomy_assignment/bucketize_fastq.py`
Purpose: Split FASTQ reads into per-bucket FASTQ files using the bucket
assignment TSV. Used to create bucket-specific readsets for downstream steps.
Key parameters:
- `<tsv_file>`: assignment table containing read IDs and bucket IDs.
- `<read_id_col>` / `<bucket_id_col>`: 1-based columns for read and bucket IDs.
- `<fastq_file>`: input FASTQ (plain or gzip).
- `<bucket_basename>`: output prefix for `*.{bucket}.fastq.gz` files.
- `--skip`: bucket IDs to exclude from splitting.

### `scripts/taxonomy_assignment/aggregate_bucket_counts.py`
Purpose: Aggregate per-sample bucket assignment counts into run-level tables
used by bucketing reports and MultiQC. Generates absolute and relative count
summaries.
Key parameters:
- `<bucket_ids_table>`: taxonomy bucket ID → name mapping (drives column order).
- `<root>`: bucketing output root containing per-run `bucket_sizes/` tables.
- `<outputdir>`: output directory for aggregate tables.
- `--skip`: bucket IDs to exclude from aggregation (e.g., human).
- `--no-abs` / `--no-rel`: disable one of the tables.
- `--abs-fname` / `--rel-fname`: override output filenames.

### `scripts/taxonomy_assignment/prepare_centrifuge_multiqc_inputs.py`
Purpose: Reformat bucketing count tables into MultiQC-ready TSVs with a Sample
ID column.
Key parameters:
- `--absolute`: input absolute counts TSV.
- `--absolute-out`: output MultiQC TSV.
- `--relative`: input relative counts TSV.
- `--relative-out`: output MultiQC TSV.
- `--relative-wo-human`: input relative counts without human TSV.
- `--relative-wo-human-out`: output MultiQC TSV.

## Bowtie vs PaVE mapping, coverage, and variant calling

### `scripts/top_strains/identify_top_strains.py`
Purpose: Parse `samtools idxstats` output to identify top HPV strains per
sample based on relative abundance and minimum read count. Used in the mapping
pipeline and reporting.
Key parameters:
- `<idxstats_output.txt>`: input from `samtools idxstats`.
- `--threshold`: ratio to top strain required to be considered "top".
- `--mincount`: minimum reads required to be considered.

### `scripts/top_strains/aggregate_top_strains.sh`
Purpose: Aggregate per-sample `.top_strains` files across runs into a single
TSV used by mapping-vs-PaVE reports and MultiQC.
Key parameters:
- `<output_root>`: root containing per-run `.top_strains` files.
- `<output_file>`: aggregated TSV output path.

### `scripts/coverage/covstats.py`
Purpose: Compute per-strain coverage depth and breadth from `samtools depth -aa`.
The output has the mean depth, the breadth at depth >= 1 (`cov_breadth`) and the
breadth at depth >= 10 (`cov_breadth_10x`), as fractions of the reference length.
Optionally computes coverage over features (E6/E7) using feature TSVs.
Key parameters:
- `<depth_file>`: `samtools depth -aa` output.
- `<output_file>`: output TSV with depth stats.
- `<tsvfiles>`: optional directory of feature TSVs (`<strain>REF.tsv`).
- `--features`: comma-separated feature names (default `E6,E7`).

### `scripts/coverage/depth_stats.py`
Purpose: Compute mean depth and breadth per strain from a depth file. Used
when a simpler depth summary is sufficient.
Key parameters:
- `<depth_file>`: `samtools depth -aa` output.
- `<output_file>`: output TSV with mean depth and breadth.

### `scripts/coverage/aggregate_covstats.py`
Purpose: Aggregate per-sample `*.depth.stats` files into a combined table
filtered by minimum depth/breadth thresholds for reporting and MultiQC.
Columns are read by header name; `cov_breadth_10x` is carried to the output.
Key parameters:
- `<input_dir>`: root containing `run_id/*.depth.stats`.
- `<output_file>`: aggregated output TSV.
- `--depth`: minimum mean depth threshold.
- `--breadth`: minimum breadth threshold.

### `scripts/coverage/genome_recovery.py`
Purpose: Select the recovered genomes from the aggregated `cov_stats.tsv` and
classify them by the fraction of reference positions at depth >= 10
(`cov_breadth_10x`): `complete` (1.0, all positions), `near_complete` (>= 0.9)
and `recovered` (>= 0.8, the minimum for a genome to be kept). Each genome gets
the highest class it reaches.
Key parameters:
- `<cov_stats>`: aggregated table from `aggregate_covstats.py`.
- `<output_file>`: TSV with one line per recovered genome and a `recovery_class` column.
- `--complete`, `--near-complete`, `--recovered`: minimum fractions (defaults 1.0, 0.9, 0.8).
- `--sample-pattern`: regular expression a sample name must match, to leave out controls (the pipeline sets `^KHCA-`).

Example:

```bash
scripts/coverage/genome_recovery.py outs/targeted_analysis/02.mapping_vs_pave/reports/cov_stats.tsv genome_recovery.tsv
```

### `scripts/coverage/aggregate_depth_stats.py`
Purpose: Aggregate simple depth statistics across runs, filtering by mean depth
and breadth thresholds.
Key parameters:
- `<input_dir>`: root containing `run_id/*.depth.stats`.
- `<output_file>`: aggregated output TSV.
- `--depth`: minimum mean depth threshold.
- `--breadth`: minimum breadth threshold.

### `scripts/coverage/covplot.py`
Purpose: Produce coverage plots with gene features annotated from TSV files.
Used for manual QC/visualization of coverage profiles.
Key parameters:
- `<depth_file>`: `samtools depth -aa` output.
- `<strain_name>`: strain to select from depth file.
- `<tsv_file>`: feature TSV (gene name, start, end).
- `<output_file>`: plot output (png/pdf).

### `scripts/coverage/make_all_covplots.sh`
Purpose: Batch-generate coverage plots for all samples listed in a covstats
summary file.
Key parameters:
- `<cov_stats.tsv>`: aggregated coverage stats (run/sample/strain list).
- `<depth_root>`: root containing per-run depth files.
- `<features_tsv_dir>`: directory of feature TSVs.
- `[plots_outdir]`: optional output directory.

### `scripts/coverage/strain_assignment_coverage_report.py`
Purpose: Combine strain assignment and coverage stats with cohort metadata for
reporting and MultiQC.
Key parameters:
- `<strains.tsv>`: aggregated strain calls (run/sample/strain).
- `<cov_stats.tsv>`: aggregated coverage stats.
- `<patients_metadata.tsv>`: cohort metadata table.
- `<genexpert_results.tsv>`: GeneXpert summary table.
- `<output_tsv>`: output report TSV.

### `scripts/coverage/prepare_bowtie_multiqc_inputs.py`
Purpose: Reformat bowtie-vs-PAVE coverage tables into MultiQC-ready TSVs with
sample IDs.
Key parameters:
- `--strains` / `--strains-out`: strains input/output TSVs.
- `--cov-stats` / `--cov-stats-out`: coverage stats input/output TSVs.
- `--cov-stats-filtered` / `--cov-stats-filtered-out`: filtered coverage stats input/output TSVs.
- `--coverage` / `--coverage-out`: strain assignment coverage input/output TSVs.

### `scripts/coverage/prepare_pave_multiqc_inputs.py`
Purpose: Reformat PAVE gene mapping depth tables into MultiQC-ready TSVs with
sample IDs.
Key parameters:
- `--strains` / `--strains-out`: strains input/output TSVs.
- `--depth-unfiltered` / `--depth-unfiltered-out`: unfiltered depth stats input/output TSVs.
- `--depth-filtered` / `--depth-filtered-out`: filtered depth stats input/output TSVs.

### `scripts/variants/report_E6_E7_variants.sh`
Purpose: Extract E6/E7 variants from per-sample BCFs using BED intervals. Used
by the bowtie-vs-PaVE pipeline to build variants tables.
Key parameters:
- `<outputdir>`: root containing `run_id/*.bcf.gz` files.
- `<bed_dir>`: directory with `pave_hsa.E6.bed` and `pave_hsa.E7.bed`.

### `scripts/variants/report_E6_E7_variant_effects.sh`
Purpose: Use bcftools csq to annotate E6/E7 variants and emit a TSV with
consequences via `csq_to_tsv.py`.
Key parameters:
- `<outputdir>`: root containing per-run BCFs.
- `<bed_dir>`: directory with E6/E7 BED files.
- `<gff3_dir>`: directory of PaVE GFF3s.
- `<ref_fasta>`: reference FASTA used for csq annotations.

### `scripts/variants/csq_to_tsv.py`
Purpose: Convert bcftools csq output (read from stdin) to TSV rows with
run/sample/gene fields, one row per consequence.
Key parameters:
- `--run`: run ID label to include in the TSV.
- `--sample`: sample ID label to include.
- `--gene`: gene label (E6/E7).
- `--tag`: INFO tag containing csq annotations (default `BCSQ`).
- `--no-header`: suppress header emission (used for multi-file concatenation).

### `scripts/variants/prepare_variant_multiqc_inputs.py`
Purpose: Reformat E6/E7 variant tables into MultiQC-ready TSVs with stable
sample IDs and decoded metadata fields.
Key parameters:
- `--variants` / `--variants-out`: E6/E7 variants input/output TSVs.
- `--variant-effects` / `--variant-effects-out`: variant effects input/output TSVs.
- `--lineage-compare` / `--lineage-compare-out`: optional lineage comparison input/output TSVs.

### `scripts/variants/prepare_database_multiqc_tables.py`
Purpose: Reformat database comparison tables into MultiQC-ready TSVs with
stable row IDs and pass-through summary tables.
Key parameters:
- `--database-snps` / `--database-snps-out`: database SNPs input/output TSVs.
- `--database-lineage-comparison` / `--database-lineage-comparison-out`: lineage comparison input/output TSVs.
- `--database-sample-comparison` / `--database-sample-comparison-out`: sample comparison input/output TSVs.
- `--samples-vs-database` / `--samples-vs-database-out`: samples vs database input/output TSVs.
- `--samples-vs-database-sets` / `--samples-vs-database-sets-out`: SNP set comparison input/output TSVs.
- `--samples-vs-lineage-sets` / `--samples-vs-lineage-sets-out`: lineage SNP set comparison input/output TSVs.
- `--hpv16-e6e7-summary` / `--hpv16-e6e7-summary-out`: HPV16 E6/E7 summary input/output TSVs.

### `scripts/variants/reorder_multiqc_sections.py`
Purpose: Reorder selected sections in a generated MultiQC HTML report so
specified modules/nav entries are moved to the bottom (used to place General
Stats, Bcftools, and Samtools at the end of variant-analysis reports).
Key parameters:
- `--report`: MultiQC HTML report path to rewrite in place.
- `--section-id`: repeatable section `div` IDs to move (e.g. `general_stats`).
- `--nav-anchor`: repeatable navigation anchors (without `#`) to move to the
  bottom of the sidebar navigation.

## PaVE reference feature derivation

### `scripts/pave/gff3_to_features_tsv.py`
Purpose: Convert a single PaVE GFF3 file into a TSV of gene/regulatory
features for coverage stats and plotting.
Key parameters:
- `<gff3_file>`: PaVE GFF3 file.
- `--verbose` / `--quiet`: logging control.

### `scripts/pave/gff3_to_features_tsv.run_all.sh`
Purpose: Batch-run `gff3_to_features_tsv.py` over a directory of GFF3s.
Key parameters:
- `<gff_dir>`: directory of PaVE GFF3 files.
- `<out_dir>`: output directory for TSVs.

### `scripts/pave/gff3_to_bed.py`
Purpose: Convert a PaVE GFF3 into a BED file (gene/regulatory regions). These
BEDs are used to filter E6/E7 variants and lineage SNP calling.
Key parameters:
- `<gff3_file>`: PaVE GFF3 file.
- `--verbose` / `--quiet`: logging control.

### `scripts/pave/gff3_to_bed.run_all.sh`
Purpose: Batch-run `gff3_to_bed.py` over a directory of GFF3s and generate
combined `pave_hsa.bed` plus E6/E7 subsets.
Key parameters:
- `<gff_dir>`: directory of PaVE GFF3 files.
- `<out_dir>`: output directory for BEDs (also receives combined BEDs).

### `scripts/pave/gff3_to_csq_gff.py`
Purpose: Build a bcftools-csq-friendly GFF3 (gene/mRNA/CDS) from PaVE GFFs.
Used by `report_E6_E7_variant_effects.sh` to compute variant consequences.
Key parameters:
- `gff_dir`: directory of PaVE GFF/GFF3 files.
- `-o/--output`: output GFF3 path.
- `--fasta`: reference FASTA for seqid normalization.

### `scripts/pave/make_features_plot.py`
Purpose: Render a feature TSV as a gene map plot (visualization/QC).
Key parameters:
- `<tsv_file>`: features TSV (gene, start, end).
- `<output_file>`: plot output (png/pdf).
- `--verbose` / `--quiet`: logging control.

### `scripts/pave/make_features_plot.run_all.sh`
Purpose: Batch-generate feature plots for every TSV in a directory.
Key parameters:
- `<tsv_dir>`: directory of feature TSVs.
- `<out_dir>`: output directory for plots.

### `scripts/pave/make_tabix_dir.sh`
Purpose: Create bgzip+tabix indexes for a directory of GFF files.
Key parameters:
- `<gffdir>`: directory with GFF files.
- `<tabixdir>`: output directory for bgzip+tabix files.

## VirStrain aggregation

### `scripts/virstrain/aggregate_virstrain_results.py`
Purpose: Summarize VirStrain `VirStrain_report.txt` outputs across runs and
samples into a single TSV. Used by the VirStrain report pipeline.
Key parameters:
- `<results_dir>`: root containing `run/sample/VirStrain_report.txt`.
- `--maxstrains`: cap on number of strains listed before flagging.

### `scripts/virstrain/prepare_virstrain_multiqc_inputs.py`
Purpose: Reformat VirStrain strain tables into MultiQC-ready TSVs with sample IDs.
Key parameters:
- `--strains`: input strains TSV.
- `--out`: output MultiQC TSV.

## Phylogenetic tree preparation

### `scripts/phylo_tree/select_ncbi_genomes.sh`
Purpose: Select and rename NCBI Virus genomes for phylogenetic trees.
Optionally emits a full accession+country table for review.
Key parameters:
- `--init-selection`: create a starter selection TSV and exit.
- `<ncbi_tsv>` / `<ncbi_fasta>`: NCBI Virus metadata + FASTA.
- `<selected_tsv>` / `<selected_fasta>`: selection TSV and extracted FASTA.
- `<selected_renamed_fasta>`: FASTA with country/lineage prefixes.
Environment overrides:
- `ACC_COL`, `SELECTION_COLS`
- `RENAME_TSV`, `RENAME_ACC_COL`, `RENAME_PREFIX_COL`
- `ACC_COUNTRY_TSV`, `ACC_COUNTRY_COLS`
- `SKIP_ID`

### `scripts/phylo_tree/extract_lineages_fasta.sh`
Purpose: Extract lineage reference sequences from an NCBI FASTA.
Key parameters:
- `<lineages_tsv>`: lineage metadata TSV (accession column).
- `<ncbi_fasta>`: NCBI FASTA.
- `<output_fasta>`: extracted FASTA.
- `[accession_col]`: accession column in the TSV (default 6).

### `scripts/phylo_tree/build_lineage_refs_tsv.py`
Purpose: Build lineage reference tip TSV used by lineage assignment helpers.
This script is called by `pipelines/phylo_tree.nf` and writes the derived
`hpv16_lineage_refs.tsv` / `hpv18_lineage_refs.tsv` into
`derived_data/refdata/<hpv_tree>/`.
Key parameters:
- `--lineages-tsv`: input lineage table.
- `--output`: output lineage refs TSV.
- `--lineage-col`: 1-based lineage column in the lineage TSV (default 4).
- `--accession-col`: 1-based accession column in the lineage TSV (default 6).

### `scripts/phylo_tree/rename_lineages.py`
Purpose: Rename FASTA headers using metadata TSV columns (e.g., prefix with
country or lineage). Used by the HPV16/18 selection scripts.
Key parameters:
- `<metadata_tsv>`: TSV with accession and prefix columns.
- `<accession>` / `<prefix>`: 1-based column indices for accession/prefix.
- `<input_fasta>` / `<output_fasta>`: input and renamed FASTA.

### `scripts/phylo_tree/fix_msa_formatting.py`
Purpose: Simplify FASTA headers in alignments to be compatible with
`virstrain_build` by truncating after the first `|` or `,`.
Key parameters:
- `<msa>`: input FASTA alignment.

### `scripts/phylo_tree/assign_lineages.py`
Purpose: Assign lineage labels to tree tips based on distance to reference tips
in a tree. Used to annotate tree outputs.
Key parameters:
- `treefile`: input Newick tree.
- `--refs-file`: TSV of lineage -> reference tip ID (or `LINEAGE_REFS` env).
- `--outgroups-file`: list of outgroup tips (or `OUTGROUPS_FILE` env).

### `scripts/phylo_tree/prepare_samples.sh`
Purpose: Build consensus sequences for samples (for tree inputs) using
BCF outputs from the mapping step and the PAVE reference FASTA.
Key parameters (environment overrides):
- `HPV_TYPE`: HPV type label (e.g., HPV16 or HPV18).
- `REF_NAME`, `REF_PATTERN`: reference ID/pattern to extract from PAVE.
- `OUT_DIR`: required output directory for consensus FASTAs (written under `OUT_DIR/samples_consensus/`).
- `PAVE_FASTA`: path to PAVE FASTA.
- `BCF_DIR` / `BCF_RUN_ID`: where to find per-sample BCFs.
- `SAMPLES` / `SAMPLES_FILE` / `SAMPLES_TSV`: which samples to process.
- `STRAINS_TSV` / `STRAINS_MATCH`: strains table used to infer samples when `SAMPLES` is empty.

### `scripts/phylo_tree/extract_country_sequences.py`
Purpose: Extract sequences from a selected FASTA for a specific country, used
for target-country SNP comparisons.
Key parameters:
- `--selected-fasta`: FASTA with selected accessions.
- `--selected-metadata`: TSV with accession + country columns.
- `--country`: country name to filter.
- `--label-prefix`: optional prefix added to output IDs.
- `--output`: output FASTA path.

### `scripts/phylo_tree/build_tree_selection_tsv.py`
Purpose: Build a selected NCBI metadata TSV from an accession list and the NCBI TSV.
Key parameters:
- `--ncbi-tsv`: NCBI metadata TSV.
- `--selection-list`: accession list (one per line).
- `--columns`: comma-separated 1-based column indices to export.
- `--output`: output TSV path.

### `scripts/phylo_tree/render_tree_svg.py`
Purpose: Render an IQ-TREE Newick tree to offline SVG/PNG for MultiQC.
Key parameters:
- `--treefile`: Newick tree file.
- `--svg`: output SVG path.
- `--png`: optional output PNG path.
- `--layout`: `circular` (default) or `rectangular`.
- `--width` / `--height`: figure size controls.
- `--label-fontsize`: optional fixed font size (otherwise auto-scaled).
- `--max-label-chars`: truncate tip labels for readability (default `14`; `0` disables truncation).
- `--no-ladderize`: disable ladderization.
- `--use-branch-lengths`: render using branch lengths (default is topology-only depth to avoid skew from distant outgroups).

### `scripts/phylo_tree/compute_tree_stats.py`
Purpose: Summarize alignment and IQ-TREE statistics for MultiQC.
Key parameters:
- `--selected`, `--outgroups`, `--lineages`, `--samples`: input FASTAs.
- `--aligned`, `--trimmed`: alignment FASTAs.
- `--iqtree`: IQ-TREE report file.
- `--treefile`: Newick tree file.
- `--output`: TSV output path.

### `scripts/phylo_tree/lineage_assignment_table.py`
Purpose: Assign each study genome to the sublineage of its nearest sublineage
reference (patristic distance on the tree) and report the evidence: nearest and
next-nearest reference, p-distance to the nearest reference on the untrimmed
alignment, number of positions compared, and support of the node joining the
genome to that reference.
Key parameters:
- `<treefile>`: maximum-likelihood tree (Newick).
- `<alignment>`: untrimmed whole-genome alignment (FASTA).
- `<refs_tsv>`: sublineage name to reference tip label (e.g. `hpv16_lineage_refs.tsv`).
- `<samples_fasta>`: FASTA with the study genomes.
- `--outgroups`: list of outgroup tips used to root the tree.
- `--output`: output TSV (default: standard output).

### `scripts/phylo_tree/rotate_to_reference_origin.py`
Purpose: Rotate circular genomes so that they all start where the type
reference starts. Database records of HPV genomes do not all begin at the same
position, and an aligner cannot wrap a sequence. Called by
`pipelines/phylo_tree.nf` on the renamed lineage reference and selected NCBI
FASTA files; the rotated files are also the background set of the
recombination analysis. No base is added, removed or changed.
Key parameters:
- `--reference`: FASTA containing the type reference (e.g. the PaVE FASTA).
- `--reference-name`: header prefix of the reference record (e.g. `HPV16REF`).
- `--input` / `--output`: unaligned input FASTA and rotated output FASTA.
- `--report`: optional TSV listing the rotated sequences and the number of
  bases moved to the front.

### `scripts/phylo_tree/render_publication_tree.py`
Purpose: Draw the publication figure of one or more rooted trees as stacked
panels (PDF and TIFF). Outgroups are not drawn, sublineages get shaded bands
with labels, study genomes are red and genomes from the highlighted country
blue, and nodes are labelled with ultrafast bootstrap support. Support labels
are placed so that they do not touch branches, tip labels or each other
(`scripts/phylo_tree/label_placement.py`); a label that only fits away from
its node is tied to it with a thin line. Band colours are defined per panel
title in `PALETTES`. Not part of the pipeline run; see
`bin/targeted_analysis.figures/phylo_tree_figure.run.sh`.
Needs matplotlib, biopython and pillow.
Key parameters:
- `--panel LETTER TITLE TREEFILE METADATA_TSV`: one panel (repeatable); uses
  `phylo_tree.rooted.treefile` and `phylo_tree.metadata.tsv` of a tree step.
- `--merge-lineages LETTER:LINEAGES`: one band per lineage instead of per
  sublineage in that panel (e.g. `A:B,D` gives bands `B1-4` and `D1-4`).
- `--align-bands LETTER`: in that panel all bands start where the first band
  starts; otherwise each band starts at the crown node of its lineage.
- `--min-support` / `--min-alrt`: label only nodes with ultrafast bootstrap and
  SH-aLRT of at least these values (default 50 for both); this also hides the
  SH-aLRT 0 values of near-zero-length branches.
- `--support-labels`: `pair` (default) prints SH-aLRT/UFBoot, `ufboot` prints
  the ultrafast bootstrap only.
- `--strong-support` / `--strong-alrt`: a clade counts as reliable with
  ultrafast bootstrap of at least 95 and SH-aLRT of at least 80 (defaults); its
  label is bold black, other labels are grey.
- `--out-pdf` / `--out-tiff`: output files; `--dpi` sets the TIFF resolution
  (default 600).
- `--sample-prefix`, `--highlight-country`, `--width-mm`, `--row-mm`,
  `--tip-font-size`: labelling and size controls.

## Lineage SNP calling and comparisons

### `scripts/variants/lineage_snps_from_fasta.py`
Purpose: Call SNPs for lineage FASTA sequences relative to a reference, limited
to E6/E7 BED regions. Produces lineage-defining SNPs used for comparisons and
reports.
Key parameters:
- `--lineages`: FASTA of lineage sequences.
- `--ref`: reference FASTA (full PaVE).
- `--ref-name`: reference sequence name inside the FASTA.
- `--bed-dir`: directory with `pave_hsa.E6/E7.bed`.
- `--header`: include header row in output.

### `scripts/variants/compare_lineage_snps.py`
Purpose: Compare sample E6/E7 variants to lineage SNPs and report matching
lineages per variant.
Key parameters:
- `--variants`: sample variants TSV.
- `--lineage-snps`: lineage SNPs TSV.
- `--output`: output comparison TSV.

### `scripts/variants/compare_query_snps_to_lineages.py`
Purpose: Compare query SNPs (e.g., target-country subset) against lineage SNPs.
Key parameters:
- `--query-snps`: query SNPs TSV.
- `--lineage-snps`: lineage SNPs TSV.
- `--output`: output comparison TSV.

### `scripts/variants/compare_query_snps_to_samples.py`
Purpose: Map query SNPs to sample IDs that share the same variants.
Key parameters:
- `--query-snps`: query SNPs TSV.
- `--variants`: sample variants TSV.
- `--output`: output TSV listing sample matches per query SNP.

### `scripts/variants/compare_samples_to_query_snps.py`
Purpose: For each sample variant, list which query SNP sets contain it.
Key parameters:
- `--variants`: sample variants TSV.
- `--query-snps`: query SNPs TSV.
- `--output`: output TSV.
- `--allow-strains`: strain prefixes to include (default HPV16/18).

### `scripts/variants/compare_sample_snp_sets_to_lineages.py`
Purpose: Compare each sample's SNP set to each lineage SNP set, computing
shared/unique counts and Jaccard similarity.
Key parameters:
- `--variants`: sample variants TSV.
- `--lineage-snps`: lineage SNPs TSV.
- `--output`: output TSV with shared/unique counts.
- `--allow-strains`: strain prefixes to include.

### `scripts/variants/compare_sample_snp_sets_to_database.py`
Purpose: Compare each sample's SNP set to each database SNP set, computing
shared/unique counts and Jaccard similarity.
Key parameters:
- `--variants`: sample variants TSV.
- `--database-snps`: database SNPs TSV.
- `--output`: output TSV.
- `--allow-strains`: strain prefixes to include.

### `scripts/variants/summarize_hpv16_e6e7_variants_database.py`
Purpose: Summarize HPV16 E6/E7 variants across samples, database accessions,
lineages, and a reference, emitting compact per-ID variant lists.
Key parameters:
- `--sample-effects`: sample E6/E7 variant effects TSV.
- `--database-snps`: database SNPs TSV.
- `--lineage-snps`: lineage SNPs TSV.
- `--sample-list`: metadata TSV with sample IDs.
- `--database-fasta`: database HPV16 FASTA.
- `--lineage-fasta`: HPV16 lineage FASTA.
- `--ref-fasta`: reference FASTA.
- `--bed-dir`: directory with E6/E7 BED files.
- `--output`: output TSV path.

## Recombination analysis

### `scripts/recombination/prepare_recombination_inputs.py`
Purpose: Build per-HPV-type recombination input groups from the sample metadata
table, add same-type tree-selected background references, collapse exact
duplicates, and emit manifest/exclusion audit tables.
Key parameters:
- `--sequences-tsv`: metadata table containing FASTA paths.
- `--output-groups-tsv`: per-type group manifest for Nextflow fan-out.
- `--output-manifest`: included records table.
- `--output-duplicate-map`: exact-duplicate collapse audit table.
- `--output-excluded`: excluded rows table.
- `--repo-root`: base path for resolving relative FASTA paths.
- `--groups-root`: published stage-local directory used to materialize group
  FASTAs/manifests.
- `--skip-controls` + `--exclude-pattern`: filter technical artifacts.
- `--exclude-samples-tsv`: optional explicit sample exclusion list.
- `--hpv-types`: optional HPV type allowlist.
- `--hpv16-background-fasta` / `--hpv18-background-fasta`: same-type tree-selected references.

### `scripts/recombination/run_hyphy_gard.sh`
Purpose: Execute HyPhy GARD with compatibility fallbacks for CLI variants and
produce a deterministic JSON artifact used by downstream parsing.
Key parameters:
- `<alignment.fasta>`: aligned nucleotide FASTA.
- `<gard.json>`: expected output JSON path.
- `<gard.log>`: command log path.
- `<model>`: GARD substitution model spec.
- `<rate_classes>`: number of rate classes.
- `<max_breakpoints>`: breakpoint search cap.

### `scripts/recombination/parse_gard_json.py`
Purpose: Parse raw GARD JSON output into normalized breakpoint tables and
summary JSON/warnings.
Key parameters:
- `--input-json`: raw GARD JSON file.
- `--analysis-group`: HPV type/group identifier.
- `--hpv-type`: HPV type label carried into parsed outputs.
- `--output-breakpoints-tsv`: normalized breakpoint table.
- `--output-summary-json`: high-level parse summary.
- `--output-warnings-tsv`: warnings table.

### `scripts/recombination/run_openrdp.py`
Purpose: Execute OpenRDP on an aligned FASTA and parse the resulting CSV
event table into candidate rows with p-values, methods, and breakpoint fields.
Key parameters:
- `--alignment`: aligned FASTA input.
- `--manifest-tsv`: sequence manifest with sample/background roles.
- `--methods`: OpenRDP methods to execute.
- `--pvalue-threshold`: corrected p-value threshold for retained candidates.
- `--min-segment-length`: minimum recombinant segment length.

### `scripts/recombination/run_3seq.py`
Purpose: Execute 3SEQ on an aligned FASTA and parse the triplet scan output into
candidate rows with corrected p-values and breakpoint intervals.
Key parameters:
- `--alignment`: aligned FASTA input.
- `--manifest-tsv`: sequence manifest with sample/background roles.
- `--pvalue-threshold`: corrected p-value threshold for eligible sample candidates.
- `--min-segment-length`: minimum mosaic segment length, in alignment columns.
- `--sanitize-ambiguity-bases`: replace ambiguity codes with `N` before the scan.
- `--timeout-seconds`: wall-clock limit for the scan.

### `scripts/recombination/run_geneconv.py`
Purpose: Execute GENECONV on an aligned FASTA and parse the fragment list into
candidate rows with corrected p-values and fragment coordinates.
Key parameters:
- `--alignment`: aligned FASTA input.
- `--manifest-tsv`: sequence manifest with sample/background roles.
- `--pvalue-threshold`: corrected p-value threshold for eligible sample candidates.
- `--min-segment-length`: minimum fragment length, in alignment columns.
- `--sanitize-ambiguity-bases`: replace ambiguity codes with `N` before the scan.
- `--timeout-seconds`: wall-clock limit for the scan.

### `scripts/recombination/confirm_breakpoint_trees.py`
Purpose: Build breakpoint-window IQ-TREE phylogenies for OpenRDP candidates and
test whether parent affinity switches across the inferred breakpoint.
Key parameters:
- `--alignment`: aligned FASTA input.
- `--candidates-tsv`: OpenRDP candidate table.
- `--gard-summary-json`: parsed GARD summary containing breakpoint intervals.
- `--iqtree-bin`: IQ-TREE executable.
- `--bootstrap-threshold`: minimum LCA support required on both sides.

### `scripts/recombination/validate_recombination_reads.py`
Purpose: Check candidate recombinant samples against mapped reads by querying
informative parent-discriminating sites in the step-02 BAMs.
Key parameters:
- `--alignment`: aligned FASTA input.
- `--manifest-tsv`: sequence manifest.
- `--candidates-tsv`: OpenRDP candidate table.
- `--mapping-outdir`: directory containing step-02 BAMs.
- `--reference-fasta`: reference FASTA used by the BAMs.
- `--reference-chrom`: chromosome name for the relevant HPV type.
- `--min-depth`: minimum per-site depth.
- `--min-major-af`: minimum major-allele fraction at informative sites.

### `scripts/recombination/summarize_recombination_screen.py`
Purpose: Merge preparation and optional GARD screening outputs into stage-06
overview tables, warnings, markdown summary, duplicate-map export, and the
published `recombination_screen_groups.tsv` handoff for stage 07.
Key parameters:
- `--groups-tsv`: preparation manifest from `prepare_recombination_inputs.py`.
- `--input-summary-json`: aggregate preparation summary.
- `--duplicate-map-tsv`: aggregate duplicate-collapse audit table.
- `--excluded-samples-tsv`: excluded-input audit table.
- `--gard-breakpoints` / `--gard-summaries` / `--gard-warnings`: per-type GARD outputs, empty when GARD did not run.
- `--gard-enabled`: report GARD results; without it the summary states that GARD was not run.
- `--step-outdir`: published stage-06 outdir used to construct stable handoff paths.
- `--similarity-plot-enabled`: include expected similarity-plot outputs in the handoff.

### `scripts/recombination/summarize_recombination_openrdp.py`
Purpose: Merge per-type OpenRDP outputs into stage-07 overview tables, warning
tables, markdown summary, and the published `recombination_openrdp_groups.tsv`
handoff for stage 08.
Key parameters:
- `--screen-groups-tsv`: published stage-06 handoff manifest.
- `--openrdp-candidates` / `--openrdp-summaries` / `--openrdp-logs` / `--openrdp-csvs`: per-type OpenRDP outputs.
- `--step-outdir`: published stage-07 outdir used to construct stable handoff paths.

### `scripts/recombination/summarize_recombination_3seq.py`
Purpose: Merge per-type 3SEQ outputs into stage-07 overview tables, candidate
tables, method-status tables, markdown summary, and the published
`recombination_3seq_groups.tsv` handoff.
Key parameters:
- `--screen-groups-tsv`: published stage-06 handoff manifest.
- `--candidates` / `--summaries` / `--logs` / `--recs`: per-type 3SEQ outputs.
- `--step-outdir`: published stage-07 outdir used to construct stable handoff paths.

### `scripts/recombination/summarize_recombination_geneconv.py`
Purpose: Merge per-type GENECONV outputs into stage-07 overview tables, candidate
tables, method-status tables, markdown summary, and the published
`recombination_geneconv_groups.tsv` handoff.
Key parameters:
- `--screen-groups-tsv`: published stage-06 handoff manifest.
- `--candidates` / `--summaries` / `--logs` / `--frags`: per-type GENECONV outputs.
- `--step-outdir`: published stage-07 outdir used to construct stable handoff paths.

### `scripts/recombination/summarize_recombination.py`
Purpose: Aggregate per-type GARD, OpenRDP, IQ-TREE, and read-validation artifacts
into user-facing event tables, markdown summaries, warning tables, and the
MultiQC-ready type/sample/breakpoint outputs.
Key parameters:
- `--manifest-tsv`: included sequence manifest.
- `--duplicate-map-tsv`: exact-duplicate audit table.
- `--gard-breakpoints-tsv`: parsed breakpoint positions.
- `--gard-summary-json`: GARD parse summary.
- `--openrdp-candidates-tsv`: parsed OpenRDP candidate events.
- `--tree-confirmation-tsv`: breakpoint-window IQ-TREE confirmations.
- `--read-validation-tsv`: mapped-read validation table.
- `--samples-vs-lineage-sets-tsv` / `--samples-vs-database-tsv`: upstream nearest-lineage/database context.
- `--output-*`: machine-readable, markdown, warning, and MultiQC outputs.

### `scripts/recombination/aggregate_recombination_reports.py`
Purpose: Merge per-type recombination summaries into the final step-level tables
and markdown report consumed by MultiQC and downstream reporting.
Key parameters:
- `--type-overview`: per-type overview tables.
- `--candidate-samples`: per-type candidate sample tables.
- `--breakpoint-support`: per-type breakpoint tables.
- `--duplicate-map`: per-type duplicate-map tables.
- `--summary-md`: per-type markdown summaries.
- `--events-tsv` / `--warnings-tsv`: per-type event and warning tables.

### `scripts/recombination/plot_alignment_similarity.py`
Purpose: Compute pairwise sequence identity from aligned FASTA and render a
heatmap plot for exploratory interpretation support.
Key parameters:
- `--alignment`: aligned FASTA input.
- `--output-tsv`: pairwise identity table.
- `--output-png`: heatmap image output.
- `--output-warnings`: warning table.
