"""Every Swift file of the iOS app must be compiled by an Xcode Sources phase."""
from pathlib import Path
import importlib.util
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("check_ios_sources", ROOT / "scripts/check_ios_sources.py")
check_ios_sources = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(check_ios_sources)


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
