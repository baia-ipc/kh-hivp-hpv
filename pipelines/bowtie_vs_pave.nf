#!/usr/bin/env nextflow
nextflow.enable.dsl=2

import java.nio.file.Paths

def normalizeSampleId(String filename) {
    def base = filename
    base = base.replaceFirst(/\.fastq(\.gz)?$/, '')
    base = base.replaceFirst(/\.R1\..*$/, '')
    base = base.replaceFirst(/_R1_.*$/, '')
    base = base.replaceFirst(/_S\d+_.*/, '')
    return base
}

def projectRoot = (workflow.projectDir instanceof java.nio.file.Path \
    ? workflow.projectDir \
    : Paths.get(workflow.projectDir.toString())) \
    .resolve('..').normalize().toString()

params.scripts_dir = params.scripts_dir ?: "${projectRoot}/scripts"
params.multiqc_config = params.multiqc_config ?: "${projectRoot}/pipelines/multiqc/bowtie_vs_pave.multiqc.yml"
params.patients_metadata = params.patients_metadata ?: "${projectRoot}/metadata/cohort/patients_metadata.tsv"
params.genexpert_results = params.genexpert_results ?: "${projectRoot}/metadata/cohort/genexpert_results.tsv"
params.genome_complete_min = params.genome_complete_min ?: 1.0
params.genome_near_complete_min = params.genome_near_complete_min ?: 0.9
params.genome_recovered_min = params.genome_recovered_min ?: 0.8
params.study_sample_pattern = params.study_sample_pattern ?: "."
params.analysis_name = params.analysis_name ?: null
params.step_name = params.step_name ?: "02.mapping_vs_pave"
params.input_step_name = params.input_step_name ?: "01.bucketing"
def outdirParam = params.containsKey('outdir') ? params.outdir : null
def reportsDirParam = params.containsKey('reports_dir') ? params.reports_dir : null
def multiqcOutdirParam = params.containsKey('multiqc_outdir') ? params.multiqc_outdir : null
def multiqcReportNameParam = params.containsKey('multiqc_report_name') ? params.multiqc_report_name : null
def readsDirParam = params.containsKey('reads_dir') ? params.reads_dir : null

if (!outdirParam && params.analysis_name && params.step_name) {
    outdirParam = "${projectRoot}/outs/${params.analysis_name}/${params.step_name}"
}
if (!reportsDirParam && outdirParam) {
    reportsDirParam = "${outdirParam}/reports"
}
if (!multiqcReportNameParam) {
    multiqcReportNameParam = params.step_name \
        ? params.step_name.replace('.', '_') + ".report.html" \
        : "multiqc_report.html"
}
if ((!multiqcOutdirParam || multiqcOutdirParam.contains('unknown_analysis')) && params.analysis_name) {
    multiqcOutdirParam = "${projectRoot}/results/reports/${params.analysis_name}"
} else if (!multiqcOutdirParam) {
    multiqcOutdirParam = reportsDirParam
}
if (!readsDirParam && params.analysis_name && params.input_step_name) {
    readsDirParam = "${projectRoot}/outs/${params.analysis_name}/${params.input_step_name}"
}

params.outdir = outdirParam
params.reports_dir = reportsDirParam
params.multiqc_outdir = multiqcOutdirParam
params.multiqc_report_name = multiqcReportNameParam
params.reads_dir = readsDirParam
// Avoid "Access to undefined parameter" warnings; these are optional filters/inputs.
if (!params.containsKey('read1'))      params.read1 = null
if (!params.containsKey('read2'))      params.read2 = null
if (!params.containsKey('run_id'))     params.run_id = null
if (!params.containsKey('sample_id'))  params.sample_id = null

def bucketTid = params.bucket_tid
if (!bucketTid) {
    error "params.bucket_tid is required"
}
params.bucket_tid = bucketTid

def requiredParams = [
    'bowtie_index_dir',
    'outdir',
    'reports_dir',
    'bucket_tid',
    'pave_ref_fasta',
    'pave_gff3_dir',
    'features_tsv_dir',
    'scripts_dir',
    'patients_metadata',
    'genexpert_results'
]

requiredParams.each { key ->
    if (!params[key]) {
        error "params.${key} is required"
    }
}

def checkPath(String path, String label, boolean mustBeDir = false) {
    def target = new File(path)
    if (mustBeDir) {
        if (!target.isDirectory()) {
            error "${label} is not a directory: ${path}"
        }
    } else if (!target.exists()) {
        error "${label} not found: ${path}"
    }
}

checkPath(params.pave_ref_fasta as String, 'PAVE reference fasta')
checkPath(params.pave_gff3_dir as String, 'PAVE GFF3 directory', true)
checkPath(params.scripts_dir as String, 'Scripts directory', true)
checkPath(params.patients_metadata as String, 'Patients metadata')
checkPath(params.genexpert_results as String, 'GeneXpert results')

def indexMarker = new File("${params.bowtie_index_dir}/pave_hsa.1.bt2")
def indexReady = indexMarker.exists() ? Channel.value(true) : null

def featuresDir = new File(params.features_tsv_dir as String)
if (featuresDir.exists() && !featuresDir.isDirectory()) {
    error "Features TSV path is not a directory: ${params.features_tsv_dir}"
}
def featuresReady = (featuresDir.isDirectory() && featuresDir.listFiles()?.any { it.name.endsWith('.tsv') }) \
    ? Channel.value(true) \
    : null

process GENERATE_FEATURES_TSV {
    tag "features_tsv"
    publishDir { "${params.features_tsv_dir}" }, mode: 'copy', pattern: '*.tsv'

    input:
    val(dummy)

    output:
    path "*.tsv", emit: files

    script:
    """
    "${params.scripts_dir}/pave/gff3_to_features_tsv.run_all.sh" "${params.pave_gff3_dir}" .
    """
}

process CREATE_INDEX {
    tag "pave_hsa"
    publishDir { "${params.bowtie_index_dir}" }, mode: 'copy', pattern: 'pave_hsa*'

    output:
    path "pave_hsa*", emit: files

    script:
    """
    ln -sf "${params.pave_ref_fasta}" pave_hsa.fas
    bowtie2-build pave_hsa.fas pave_hsa
    """
}

process MAP_SAMPLE {
    tag "${run_id}:${sample_id}"
    conda params.conda_env
    publishDir { "${params.outdir}/${run_id}" }, mode: 'copy'

    input:
    tuple val(run_id), val(sample_id), path(read1), path(read2), val(index_ready), val(features_ready)

    output:
    tuple val(run_id), val(sample_id), path("${sample_id}.*"), emit: mapped

    script:
    """
    set -euo pipefail
    prefix="${sample_id}"

    bowtie2 --all -x "${params.bowtie_index_dir}/pave_hsa" -1 "${read1}" -2 "${read2}" -S "\${prefix}.sam" -p ${task.cpus}
    samtools view -S -b "\${prefix}.sam" > "\${prefix}.u.bam"
    samtools sort "\${prefix}.u.bam" -o "\${prefix}.bam" -@ ${task.cpus}
    samtools index "\${prefix}.bam"
    samtools idxstats "\${prefix}.bam" > "\${prefix}.idxstats"

    "${params.scripts_dir}/top_strains/identify_top_strains.py" "\${prefix}.idxstats" > "\${prefix}.top_strains"

    samtools depth -aa "\${prefix}.bam" > "\${prefix}.depth"
    "${params.scripts_dir}/coverage/covstats.py" "\${prefix}.depth" "\${prefix}.depth.stats" "${params.features_tsv_dir}"

    samtools faidx "${params.bowtie_index_dir}/pave_hsa.fas"
    bcftools mpileup -Ou -f "${params.bowtie_index_dir}/pave_hsa.fas" "\${prefix}.bam" -d 500 | \\
      bcftools call -mv -Ob -o "\${prefix}.bcf.gz" --ploidy 1
    bcftools index "\${prefix}.bcf.gz"
    bcftools stats "\${prefix}.bcf.gz" > "\${prefix}.bcf.vchk"
    plot-vcfstats -p "\${prefix}" "\${prefix}.bcf.vchk"
    """
}

process AGGREGATE_STRAINS {
    tag "aggregate_strains"
    publishDir { "${params.reports_dir}" }, mode: 'copy'

    input:
    val(done)

    output:
    path "strains.tsv", emit: strains

    script:
    """
    "${params.scripts_dir}/top_strains/aggregate_top_strains.sh" "${params.outdir}" "strains.tsv"
    """
}

process AGGREGATE_COVSTATS {
    tag "aggregate_covstats"
    publishDir { "${params.reports_dir}" }, mode: 'copy'

    input:
    val(done)

    output:
    path "cov_stats.tsv", emit: covstats
    path "cov_stats.filtered.tsv", emit: covstats_filtered

    script:
    """
    "${params.scripts_dir}/coverage/aggregate_covstats.py" "${params.outdir}" "cov_stats.tsv" -b 0 -d 0
    "${params.scripts_dir}/coverage/aggregate_covstats.py" "${params.outdir}" "cov_stats.filtered.tsv" -b 0.30 -d 0
    """
}

process GENOME_RECOVERY {
    tag "genome_recovery"
    conda params.conda_env
    publishDir { "${params.reports_dir}" }, mode: 'copy'

    input:
    path covstats

    output:
    path "genome_recovery.tsv", emit: recovery

    script:
    """
    "${params.scripts_dir}/coverage/genome_recovery.py" \\
      --complete "${params.genome_complete_min}" \\
      --near-complete "${params.genome_near_complete_min}" \\
      --recovered "${params.genome_recovered_min}" \\
      --sample-pattern "${params.study_sample_pattern}" \\
      "${covstats}" "genome_recovery.tsv"
    """
}

process AGGREGATE_STRAIN_COVERAGE_REPORT {
    tag "strain_coverage_report"
    publishDir { "${params.reports_dir}" }, mode: 'copy'

    input:
    path strains
    path covstats

    output:
    path "strain_assignment_coverage.tsv"

    script:
    """
    "${params.scripts_dir}/coverage/strain_assignment_coverage_report.py" \\
      "${strains}" \\
      "${covstats}" \\
      "${params.patients_metadata}" \\
      "${params.genexpert_results}" \\
      "strain_assignment_coverage.tsv"
    """
}

process MULTIQC {
    tag "multiqc"
    conda params.conda_env
    publishDir { "${params.multiqc_outdir}" }, mode: 'copy'

    input:
    path(multiqc_config)
    path(done)

    output:
    path("${params.multiqc_report_name}")

    script:
    """
    cp "${params.reports_dir}/strains.tsv" .
    cp "${params.reports_dir}/cov_stats.tsv" .
    cp "${params.reports_dir}/cov_stats.filtered.tsv" .
    cp "${params.reports_dir}/strain_assignment_coverage.tsv" .

    python "${params.scripts_dir}/coverage/prepare_bowtie_multiqc_inputs.py" \\
      --strains "strains.tsv" --strains-out "strains.multiqc.tsv" \\
      --cov-stats "cov_stats.tsv" --cov-stats-out "cov_stats.multiqc.tsv" \\
      --cov-stats-filtered "cov_stats.filtered.tsv" --cov-stats-filtered-out "cov_stats.filtered.multiqc.tsv" \\
      --coverage "strain_assignment_coverage.tsv" --coverage-out "strain_assignment_coverage.multiqc.tsv"

    multiqc --force \\
      --filename "${params.multiqc_report_name}" \\
      --config "${multiqc_config}" \\
      --outdir . \\
      . "${params.outdir}" "${params.reports_dir}"
    """
}

workflow {
    def multiqc_config_path = new File(params.multiqc_config)
    if (!multiqc_config_path.exists()) {
        error "MultiQC config not found: ${params.multiqc_config}"
    }

    if (!indexReady) {
        indexReady = CREATE_INDEX().files.collect().map { true }
    }
    if (!featuresReady) {
        featuresReady = GENERATE_FEATURES_TSV(Channel.value(true)).files.collect().map { true }
    }

    def samples
    if (params.read1 && params.read2) {
        def read1 = file(params.read1 as String)
        def read2 = file(params.read2 as String)
        if (!read1.exists()) {
            error "read1 not found: ${params.read1}"
        }
        if (!read2.exists()) {
            error "read2 not found: ${params.read2}"
        }
        def runId = params.run_id ?: "run"
        def sampleId = params.sample_id ?: normalizeSampleId(read1.getName())
        samples = Channel.of(tuple(runId, sampleId, read1, read2))
    } else if (params.reads_dir) {
        def readsDir = new File(params.reads_dir as String)
        if (!readsDir.isDirectory()) {
            error "reads_dir not found: ${params.reads_dir}"
        }
        samples = Channel.fromPath("${params.reads_dir}/*/buckets/*.R1.${bucketTid}.fastq.gz")
            .map { r1 ->
                def r2 = file(r1.toString().replace('.R1.', '.R2.'))
                if (!r2.exists()) {
                    error "missing R2 for ${r1}"
                }
                def runId = r1.getParent().getParent().getFileName().toString()
                def sampleId = normalizeSampleId(r1.getFileName().toString())
                tuple(runId, sampleId, r1, r2)
            }
        if (params.run_id) {
            samples = samples.filter { runId, sampleId, r1, r2 -> runId == params.run_id }
        }
        if (params.sample_id) {
            samples = samples.filter { runId, sampleId, r1, r2 -> sampleId == params.sample_id }
        }
        samples = samples.ifEmpty { error "no matching reads found under ${params.reads_dir}" }
    } else {
        error "set either params.read1/read2 or params.reads_dir"
    }

    def samplesWithDeps = samples.combine(indexReady).combine(featuresReady)
    def mapped = MAP_SAMPLE(samplesWithDeps)
    def mappedDone = mapped.collect()
    def strains = AGGREGATE_STRAINS(mappedDone)
    def covstats = AGGREGATE_COVSTATS(mappedDone)
    def strain_report = AGGREGATE_STRAIN_COVERAGE_REPORT(strains.strains, covstats.covstats)
    def recovery = GENOME_RECOVERY(covstats.covstats)
    def reports_done = strains.mix(covstats).mix(strain_report).mix(recovery).collect()
    def multiqc_config_file = file(params.multiqc_config)
    MULTIQC(multiqc_config_file, reports_done)
}
