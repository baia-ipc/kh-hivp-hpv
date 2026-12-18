#!/usr/bin/env python3

"""
Aggregate coverage statistics for all samples in a given directory tree.

Usage:
    aggregate_covstats.py [options] <input_dir> <output_file>

Arguments:
    <input_dir>       Root of the tree containing coverage statistics files
                      in files named: <input_dir>/<run_id>/<sample>.depth.stats.
    <output_file>     Output file for aggregated depth statistics.

Options:
    -d, --depth D     Mean coverage depth threshold [default: 5.0]
                      (mean depth value must be greater than or equal to this threshold)
    -b, --breadth B   Coverage breadth threshold [default: 0.50]
                      (breadth value must be greater than or equal to this threshold)
    -V, --version     Show version.
    -h, --help        Show this screen.

Input files have this structure

#strain<tab>avg_cov_depth<tab>cov_breadth<tab>cov_breadth_10x[<tab>...]
e.g.

HPV6REF 0.0     0.0     0.0
HPV18REF        2.0582919689448897      0.7239404352806414      0.0

cov_breadth is the fraction of positions with depth >= 1 and
cov_breadth_10x the fraction with depth >= 10. After these values there
may be other values which are the features average coverage depth and
coverage breadth named as "<FEATURE>_avg_cov_depth" and
"<FEATURE>_cov_breadth". Columns are found by name in the header line.

this scripts collects the info for each strain for which the values
of mean coverage and coverage breadth are at or above the given thresholds

the output file has the following structure

run_id<tab>sample<tab>strain<tab>avg_cov_depth<tab>avg_cov_breadth<tab>cov_breadth_10x[<tab>...]

again, after the values for the genome, the features values may be added
if they are present in the input files

"""

from docopt import docopt
from pathlib import Path
import os
from collections import OrderedDict

def read_stats_file(path, run_id, sample):
    """Yield (key, avg_cov_depth, cov_breadth, cov_breadth_10x, features) per strain.

    Columns are found by name in the header line; features maps
    <FEATURE> to (avg_cov_depth, cov_breadth) as written in the file.
    """
    with open(path, 'r') as f:
        col = {name: i for i, name in enumerate(f.readline().rstrip('\n').split('\t'))}
        for needed in ('avg_cov_depth', 'cov_breadth', 'cov_breadth_10x'):
            if needed not in col:
                raise ValueError(f'Column {needed} not found in {path}')
        featnames = [h[:-len('_avg_cov_depth')] for h in col if h.endswith('_avg_cov_depth')]
        for line in f:
            elems = line.rstrip('\n').split('\t')
            features = {name: (elems[col[f'{name}_avg_cov_depth']], elems[col[f'{name}_cov_breadth']])
                        for name in featnames}
            key = "\t".join((run_id, sample, elems[0].replace('REF', '')))
            yield (key, float(elems[col['avg_cov_depth']]), float(elems[col['cov_breadth']]),
                   float(elems[col['cov_breadth_10x']]), features)


def main(input_dir, output_file, depth_threshold, breadth_threshold):
    featnames = []
    genome_results = OrderedDict()
    features_results = {}
    for run_id in os.listdir(input_dir):
        if not Path(input_dir).joinpath(run_id).is_dir():
            continue
        for file in os.listdir(Path(input_dir).joinpath(run_id)):
            if not file.endswith('.depth.stats'):
                continue
            sample = file.replace('.depth.stats', '')
            for key, depth, breadth, breadth_10x, features in read_stats_file(
                    Path(input_dir).joinpath(run_id).joinpath(file), run_id, sample):
                featnames.extend(n for n in features if n not in featnames)
                if depth >= depth_threshold and breadth >= breadth_threshold:
                    features_results[key] = features
                    genome_results[key] = (depth, breadth, breadth_10x)
    with open(output_file, 'w') as out:
        out.write('run_id\tsample\tstrain\tavg_cov_depth\tavg_cov_breadth\tcov_breadth_10x')
        for featname in featnames:
            out.write(f'\t{featname}_avg_cov_depth\t{featname}_cov_breadth')
        out.write('\n')
        for key, (depth, breadth, breadth_10x) in genome_results.items():
            out.write(f'{key}\t{depth}\t{breadth}\t{breadth_10x}')
            for featname in featnames:
                f_depth, f_breadth = features_results[key].get(featname, ('NA', 'NA'))
                out.write(f'\t{f_depth}\t{f_breadth}')
            out.write('\n')


def parse_args(args):
    input_dir = args['<input_dir>']
    if not Path(input_dir).is_dir():
        raise ValueError(f'Invalid input directory: {input_dir}')
    if not any(Path(input_dir).joinpath(run_id).is_dir() for run_id in os.listdir(input_dir)):
        raise ValueError(f'Input directory does not contain any run subdirectories: {input_dir}')
    if not any(Path(input_dir).joinpath(run_id).joinpath(sample).is_file() and \
            Path(input_dir).joinpath(run_id).joinpath(sample).name.endswith('.depth.stats') \
            for run_id in os.listdir(input_dir) \
            for sample in os.listdir(Path(input_dir).joinpath(run_id))):
        raise ValueError(f'Input directory does not contain any depth statistics files: {input_dir}')
    output_file = args['<output_file>']
    outdir = os.path.dirname(output_file)
    if outdir and not os.path.isdir(outdir):
        os.makedirs(outdir)
    depth_threshold = float(args['--depth'])
    if depth_threshold < 0:
        raise ValueError('Depth threshold must be greater than or equal to 0')
    breadth_threshold = float(args['--breadth'])
    if breadth_threshold < 0:
        raise ValueError('Breadth threshold must be greater than or equal to 0')
    return input_dir, output_file, depth_threshold, breadth_threshold

if __name__ == '__main__':
    args = docopt(__doc__, version='aggregate_covstats 1.1')
    main(*parse_args(args))
