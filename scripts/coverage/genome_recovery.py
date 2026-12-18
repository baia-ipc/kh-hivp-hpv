#!/usr/bin/env python3

"""
Select the recovered genomes and classify how complete each one is.

A genome is recovered when at least a given fraction of the reference
positions is covered at depth >= 10 (column cov_breadth_10x written by
covstats.py). Recovered genomes are classified by that fraction:

    complete        fraction >= 1.0   (every position, default)
    near_complete   fraction >= 0.9
    recovered       fraction >= 0.8   (the minimum for a genome to be kept)

Each genome gets the highest class it reaches. Comparisons are
"greater than or equal to". Only samples whose name matches --sample-pattern
are considered, which leaves out controls and reads without a barcode.

Usage: genome_recovery.py [options] <cov_stats> <output_file>

Arguments:
    cov_stats       aggregated coverage table (cov_stats.tsv) written by
                    aggregate_covstats.py, with the columns run_id, sample,
                    strain and cov_breadth_10x
    output_file     output TSV, one line per recovered genome

Options:
    -h --help           show this help message and exit
    --version           show version and exit
    --complete F        minimum fraction for class complete [default: 1.0]
    --near-complete F   minimum fraction for class near_complete [default: 0.9]
    --recovered F       minimum fraction for a recovered genome [default: 0.8]
    --sample-pattern R  regular expression the sample name must match
                        (searched anywhere in the name) [default: .]

The output has the columns run_id, sample, strain, avg_cov_depth,
avg_cov_breadth, cov_breadth_10x and recovery_class.
"""

import csv
import docopt
import re

CLASSES = ('complete', 'near_complete', 'recovered')
OUTPUT_COLUMNS = ['run_id', 'sample', 'strain', 'avg_cov_depth',
                  'avg_cov_breadth', 'cov_breadth_10x', 'recovery_class']


def check_thresholds(complete, near_complete, recovered):
    """The thresholds are fractions with 0 < recovered <= near_complete <= complete <= 1."""
    if not 0 < recovered <= near_complete <= complete <= 1:
        raise ValueError('Thresholds must satisfy '
                         '0 < recovered <= near-complete <= complete <= 1, got '
                         f'recovered={recovered}, near-complete={near_complete}, '
                         f'complete={complete}')


def recovery_class(breadth_10x, complete, near_complete, recovered):
    """Return 'complete', 'near_complete', 'recovered' or None."""
    for name, minimum in zip(CLASSES, (complete, near_complete, recovered)):
        if breadth_10x >= minimum:
            return name
    return None


def recovered_genomes(rows, complete, near_complete, recovered, sample_pattern='.'):
    """Yield the rows (dicts) of the recovered genomes with a recovery_class.

    Rows of samples whose name does not match sample_pattern are skipped.
    """
    wanted = re.compile(sample_pattern)
    for row in rows:
        if not wanted.search(row['sample']):
            continue
        name = recovery_class(float(row['cov_breadth_10x']),
                              complete, near_complete, recovered)
        if name:
            yield {**row, 'recovery_class': name}


def main(cov_stats, output_file, complete, near_complete, recovered, sample_pattern):
    check_thresholds(complete, near_complete, recovered)
    with open(cov_stats, newline='') as f_in, open(output_file, 'w', newline='') as f_out:
        reader = csv.DictReader(f_in, delimiter='\t')
        for needed in ('run_id', 'sample', 'strain', 'cov_breadth_10x'):
            if needed not in (reader.fieldnames or []):
                raise ValueError(f'Column {needed} not found in {cov_stats}')
        writer = csv.DictWriter(f_out, fieldnames=OUTPUT_COLUMNS, delimiter='\t',
                                extrasaction='ignore', lineterminator='\n')
        writer.writeheader()
        for row in recovered_genomes(reader, complete, near_complete, recovered, sample_pattern):
            writer.writerow(row)


if __name__ == '__main__':
    args = docopt.docopt(__doc__, version='0.1')
    main(args['<cov_stats>'], args['<output_file>'], float(args['--complete']),
         float(args['--near-complete']), float(args['--recovered']),
         args['--sample-pattern'])
