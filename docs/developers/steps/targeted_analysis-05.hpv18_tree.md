# targeted_analysis step 05: HPV18 phylogenetic tree

## Overview

This step builds an HPV18 phylogenetic tree from raw inputs in `refdata/`
and auto-generated derived inputs (outgroups, selected references, samples).

## Implementation

- Pipeline: `pipelines/phylo_tree.nf`
- User config: `config/user.config`
- Step path config: `config/analyses/targeted_analysis.config` (profile `targeted_hpv18_tree`)
- Technical config: `config/pipelines/common.config` + `config/pipelines/phylo_tree.config` + `config/pipelines/phylo_tree.hpv18.config`
- Inputs directory: `derived_data/refdata/hpv18_tree` (derived, wired via technical config)
- Raw inputs directory: `refdata/hpv18_tree`
- Outgroup list: `metadata/hpv18_tree/hpv18_tree_outgroups.txt`

Wrappers:

- `bin/targeted_analysis.steps/05.hpv18_tree.run.sh`

## Inputs

Raw inputs are expected under `refdata/hpv18_tree/`. The pipeline derives
`derived_data/refdata/hpv18_tree/` automatically if files are missing or older
than the raw inputs (no manual preparation commands required).
The selected NCBI accessions are listed in `metadata/hpv18_tree/hpv18_tree_db_selection.txt`.

HPV genomes are circular and database records do not all start at the same
position. The lineage reference and selected NCBI sequences are therefore
rotated to start where the PaVE HPV18 reference starts
(`scripts/phylo_tree/rotate_to_reference_origin.py`). The rotated sequences are
listed in `lineages_ref_rotated.tsv` and `selected_rotated.tsv` in the derived
inputs directory.

Samples enter the tree if they have a recovered HPV18 genome in
`outs/targeted_analysis/02.mapping_vs_pave/reports/genome_recovery.tsv` (at least
80% of the reference positions at depth >= 10, see step 02). Consensus positions
with depth below 10 are masked with N.

Set `--iqtree_seed <number>` to make the IQ-TREE run repeatable.

## Outputs

- Tree outputs and intermediate artifacts under `outs/targeted_analysis/05.hpv18_tree/`
- MultiQC report: `results/reports/targeted_analysis/05_hpv18_tree.report.html`
- Tree preview image: `outs/targeted_analysis/05.hpv18_tree/reports/phylo_tree.svg` (PNG fallback alongside)
- MultiQC summary table: `outs/targeted_analysis/05.hpv18_tree/reports/phylo_tree_summary.multiqc.tsv`
- Publication figure of both trees, drawn separately with `bin/targeted_analysis.figures/phylo_tree_figure.run.sh`: `results/figures/targeted_analysis/phylo_tree.pdf` and `.tiff`
