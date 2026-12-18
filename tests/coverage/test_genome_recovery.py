from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from scripts.coverage import aggregate_covstats, covstats, genome_recovery

LIMITS = (1.0, 0.9, 0.8)  # complete, near_complete, recovered


def write_depth(path: Path, depths_by_strain: dict[str, list[int]]) -> None:
    """Write samtools-depth-like lines: <strain>|<accession>, position, depth."""
    with path.open("w") as handle:
        for strain, depths in depths_by_strain.items():
            for position, depth in enumerate(depths, start=1):
                handle.write(f"{strain}|ACC\t{position}\t{depth}\n")


class RecoveryClassTests(unittest.TestCase):
    def test_a_fraction_exactly_at_a_limit_gets_that_class(self) -> None:
        self.assertEqual(genome_recovery.recovery_class(1.0, *LIMITS), "complete")
        self.assertEqual(genome_recovery.recovery_class(0.9, *LIMITS), "near_complete")
        self.assertEqual(genome_recovery.recovery_class(0.8, *LIMITS), "recovered")

    def test_a_fraction_just_below_a_limit_gets_the_next_class(self) -> None:
        self.assertEqual(genome_recovery.recovery_class(0.9999, *LIMITS), "near_complete")
        self.assertEqual(genome_recovery.recovery_class(0.8999, *LIMITS), "recovered")
        self.assertIsNone(genome_recovery.recovery_class(0.7999, *LIMITS))

    def test_thresholds_must_be_ordered_fractions(self) -> None:
        genome_recovery.check_thresholds(1.0, 0.9, 0.8)
        for bad in ((0.9, 1.0, 0.8), (1.0, 0.9, 0.95), (1.0, 0.9, 0.0), (1.2, 0.9, 0.8)):
            with self.assertRaises(ValueError):
                genome_recovery.check_thresholds(*bad)


class SamplePatternTests(unittest.TestCase):
    def test_only_samples_matching_the_pattern_are_kept(self) -> None:
        rows = [
            {"run_id": "r", "sample": name, "strain": "HPV16", "cov_breadth_10x": "1.0"}
            for name in ("Undetermined", "HPV-019", "H2O", "KHCA-001")
        ]
        kept = genome_recovery.recovered_genomes(rows, *LIMITS, sample_pattern="^KHCA-")
        self.assertEqual([row["sample"] for row in kept], ["KHCA-001"])
        self.assertEqual(len(list(genome_recovery.recovered_genomes(rows, *LIMITS))), 4)


class CoverageToRecoveryTests(unittest.TestCase):
    def test_depth_file_to_recovered_genomes(self) -> None:
        depths = {
            "HPV6REF": [10] * 10,                       # 10/10 positions at depth >= 10
            "HPV18REF": [10] * 9 + [9],                 # 9/10: depth 9 does not count
            "HPV16REF": [10] * 8 + [9, 0],              # 8/10
            "HPV31REF": [10] * 7 + [9, 9, 9],           # 7/10: not recovered
        }
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            (tmp / "run1").mkdir()
            write_depth(tmp / "run1" / "KHCA-001.depth", depths)
            covstats.main(str(tmp / "run1" / "KHCA-001.depth"),
                          str(tmp / "run1" / "KHCA-001.depth.stats"), None, ["E6", "E7"])
            aggregate_covstats.main(str(tmp), str(tmp / "cov_stats.tsv"), 0.0, 0.0)
            genome_recovery.main(str(tmp / "cov_stats.tsv"), str(tmp / "recovery.tsv"), *LIMITS, ".")
            lines = (tmp / "recovery.tsv").read_text().splitlines()

        header = lines[0].split("\t")
        self.assertEqual(header[:3], ["run_id", "sample", "strain"])
        self.assertEqual(header[-1], "recovery_class")
        found = {line.split("\t")[2]: line.split("\t")[-1] for line in lines[1:]}
        self.assertEqual(found, {"HPV6": "complete", "HPV18": "near_complete",
                                 "HPV16": "recovered"})


if __name__ == "__main__":
    unittest.main()
