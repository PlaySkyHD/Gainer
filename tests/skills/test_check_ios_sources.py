"""Every Swift file of the iOS app must be compiled by an Xcode Sources phase."""

import tempfile
import unittest
from pathlib import Path

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
check_ios_sources = load_script("check_ios_sources", ROOT / "scripts/check_ios_sources.py")


PROJECT = """
A1 /* Known.swift in Sources */ = {isa = PBXBuildFile; fileRef = B1; };
A2 /* New.swift in Sources */ = {isa = PBXBuildFile; fileRef = B2; };
C1 /* Sources */ = {
    isa = PBXSourcesBuildPhase;
    files = (
        A1 /* Known.swift in Sources */,
    );
};
"""


class CheckIosSourcesTests(unittest.TestCase):
    def test_repository_project_lists_every_swift_file(self):
        self.assertEqual(check_ios_sources.main(), 0)

    def test_reports_file_missing_from_sources_phase_and_ignores_pods(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "Runner").mkdir()
            (root / "Pods").mkdir()
            (root / "Runner/Known.swift").write_text("")
            (root / "Runner/New.swift").write_text("")
            (root / "Pods/Vendor.swift").write_text("")
            project = PROJECT

            missing = check_ios_sources.missing_sources(root, project)

        self.assertEqual([path.name for path in missing], ["New.swift"])


if __name__ == "__main__":
    unittest.main()
