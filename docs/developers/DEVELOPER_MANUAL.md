# Technical documentation

This directory contains technical documentation for the analysis steps in this
repository: what each step does, how it is implemented (pipelines + configs),
and where to find its inputs and outputs. Outputs and non‑MultiQC reports live
under `outs/<analysis>/<step>/`, while MultiQC reports are collected under
`results/reports/<analysis>/`.

This documentation is intended for humans (e.g. lab / bioinformatics users).

To run the analyses, use the step wrapper scripts under `bin/`
(see the repository root `README.md`).

Curated outputs can be copied under `results/` for convenient access to
selected reports or sequences (tracked in git).

Tree selection lists live in `metadata/hpv16_tree/hpv16_tree_db_selection.txt` and
`metadata/hpv18_tree/hpv18_tree_db_selection.txt`; the phylo tree pipeline derives the
selected TSVs under `derived_data/refdata/hpv16_tree/` and
`derived_data/refdata/hpv18_tree/`.
Lineage reference tip lists are generated during tree construction and written to
`derived_data/refdata/hpv16_tree/hpv16_lineage_refs.tsv` and
`derived_data/refdata/hpv18_tree/hpv18_lineage_refs.tsv`.
Outgroup accessions live in `metadata/hpv16_tree/hpv16_tree_outgroups.txt` and
`metadata/hpv18_tree/hpv18_tree_outgroups.txt`, and are extracted from the PAVE FASTA.

## Tests

Run the unit tests from the repository root, with the Python of the pipeline
environment (`pipelines/conda_env/pipeline.env.yml`, which provides docopt and
Biopython; Nextflow builds it under `.conda/` on the first run):

```bash
python -m unittest discover -s tests -t .
```

## Script reference

- Repository script reference: `docs/developers/SCRIPTS.md`

## prelim_analysis

- Step 01 (Bucketing): `docs/developers/steps/prelim_analysis-01.bucketing.md`
- Step 02 (Mapping vs PAVE): `docs/developers/steps/prelim_analysis-02.mapping_vs_pave.md`
- Step 03 (Variant analysis): `docs/developers/steps/prelim_analysis-03.variant_analysis.md`
- Step 04 (VirStrain, optional): `docs/developers/steps/prelim_analysis-04.virstrain.md`

## targeted_analysis

- Step 01 (Bucketing): `docs/developers/steps/targeted_analysis-01.bucketing.md`
- Step 02 (Mapping vs PAVE): `docs/developers/steps/targeted_analysis-02.mapping_vs_pave.md`
- Step 03 (Variant analysis): `docs/developers/steps/targeted_analysis-03.variant_analysis.md`
- Step 04 (HPV16 tree): `docs/developers/steps/targeted_analysis-04.hpv16_tree.md`
- Step 05 (HPV18 tree): `docs/developers/steps/targeted_analysis-05.hpv18_tree.md`
- Step 06 (Recombination screen): `docs/developers/steps/targeted_analysis-06.recombination_screen.md`
- Step 07 (Recombination OpenRDP): `docs/developers/steps/targeted_analysis-07.recombination_openrdp.md`
- Step 08 (Recombination confirmation): `docs/developers/steps/targeted_analysis-08.recombination_confirmation.md`
