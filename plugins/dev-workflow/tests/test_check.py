"""check.py 的回歸測試：python3 -m unittest discover -s plugins/dev-workflow/tests"""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

CHECK = Path(__file__).resolve().parents[1] / "skills" / "commit-message" / "check.py"
LONG_URL = "https://example.com/" + "a" * 80


def run(msg: str) -> tuple[int, str]:
    p = subprocess.run([sys.executable, "-I", str(CHECK)], input=msg, capture_output=True, text=True, encoding="utf-8")
    return p.returncode, p.stdout


class CheckTest(unittest.TestCase):
    def assertPass(self, msg: str) -> None:
        code, out = run(msg)
        self.assertEqual((code, out), (0, ""), msg)

    def assertFail(self, msg: str, needle: str) -> None:
        code, out = run(msg)
        self.assertEqual(code, 1, msg)
        self.assertIn(needle, out)

    def test_valid_message_prints_nothing(self):
        self.assertPass("feat: add x\n\nbody line\n")

    def test_breaking_with_scope(self):
        self.assertPass("feat(api)!: drop v1\n\nBREAKING CHANGE: use v2\n")

    def test_header_format(self):
        self.assertFail("Feat: add x\n", "第 1 行不是")
        self.assertFail("feat(API): add x\n", "第 1 行不是")
        self.assertFail("", "第 1 行不是")

    def test_header_width_counts_fullwidth_as_two(self):
        self.assertPass("feat: " + "字" * 33 + "\n")  # 6 + 66 = 72
        self.assertFail("feat: " + "字" * 34 + "\n", "74 欄")

    def test_header_trailing_punctuation(self):
        self.assertFail("feat: 加上匯出。\n", "結尾不加標點")

    def test_blank_line_after_header(self):
        self.assertFail("feat: add x\nbody\n", "空一行")

    def test_body_width(self):
        self.assertFail("feat: add x\n\n" + "b" * 73 + "\n", "第 3 行 73 欄")

    def test_ai_attribution_any_case(self):
        for line in (
            "Co-Authored-By: Claude <noreply@anthropic.com>",
            "Co-authored-by: Claude <noreply@anthropic.com>",
            "co-authored-by : Claude <noreply@anthropic.com>",
            "Generated with [Claude Code](https://claude.com/claude-code)",
            "🤖 Generated with [Claude Code](https://claude.com/claude-code)",
        ):
            with self.subTest(line=line):
                self.assertFail(f"feat: add x\n\nbody\n\n{line}\n", "不加 AI 署名")

    def test_git_comments_and_scissors_ignored(self):
        msg = "feat: add x\n\nbody\n# Please enter the commit message\n"
        msg += "# ------------------------ >8 ------------------------\n" + "x" * 100 + "\n"
        self.assertPass(msg)

    def test_generated_headers_skipped(self):
        for header in ("Merge branch 'x'", 'Revert "feat: add x"', "fixup! feat: add x"):
            with self.subTest(header=header):
                self.assertPass(header + "\n")

    def test_file_argument(self):
        with tempfile.TemporaryDirectory() as d:
            msg = Path(d) / "msg.txt"
            msg.write_text("feat: 加上匯出\n", encoding="utf-8")
            p = subprocess.run([sys.executable, "-I", str(CHECK), str(msg)], capture_output=True, text=True)
            self.assertEqual((p.returncode, p.stdout), (0, ""))


if __name__ == "__main__":
    unittest.main()
