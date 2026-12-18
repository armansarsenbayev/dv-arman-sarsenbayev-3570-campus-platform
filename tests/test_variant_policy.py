"""Policy drift check: every copy of the password policy must match the variant.

The variant lives in infra/terraform.tfvars (password_min_length = 14,
password_require_symbol = true). Copies exist in the app defaults, .env.example,
the Kubernetes ConfigMap, the PostgreSQL bootstrap (passwordcheck) and CI.
This test scans every tracked file, so a new copy is checked automatically.
"""

import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TFVARS = (ROOT / "infra/terraform.tfvars").read_text()
SKIP_SUFFIXES = {".md", ".pdf", ".png", ".json"}


def tfvar(name: str) -> str:
    m = re.search(rf"^\s*{name}\s*=\s*\"?([^\"\n#]+?)\"?\s*(#.*)?$", TFVARS, re.M)
    assert m, f"{name} missing in infra/terraform.tfvars"
    return m.group(1).strip()


MIN_LEN = int(tfvar("password_min_length"))
REQUIRE_SYMBOL = tfvar("password_require_symbol") == "true"


IGNORED_DIRS = {".git", ".venv", ".terraform", "__pycache__", ".pytest_cache", ".ruff_cache", "tests"}


def tracked_files() -> list[Path]:
    if shutil.which("git") and (ROOT / ".git").exists():
        # fixed command without user input
        cmd = ["git", "ls-files"]
        out = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, check=True).stdout  # noqa: S603, S607
        files = [ROOT / f for f in out.splitlines()]
    else:  # e.g. a slim test container without git: scan the working tree
        files = [f for f in ROOT.rglob("*") if not IGNORED_DIRS & set(f.relative_to(ROOT).parts)]
    return [f for f in files if f.is_file() and f.suffix not in SKIP_SUFFIXES and "tests" not in f.parts]


def copies(pattern: str) -> list[tuple[str, str]]:
    found = []
    for f in tracked_files():
        for m in re.finditer(pattern, f.read_text(errors="ignore")):
            found.append((str(f.relative_to(ROOT)), m.group(1)))
    return found


def test_variant_values():
    assert MIN_LEN == 14
    assert REQUIRE_SYMBOL is True


def test_every_min_length_copy_matches():
    found = copies(r"PASSWORD_MIN_LENGTH\W{1,4}(\d+)") + copies(r"min_password_length\W{1,4}(\d+)")
    assert len(found) >= 2, f"expected copies in app/config.py and .env.example, found {found}"
    wrong = [(f, v) for f, v in found if int(v) != MIN_LEN]
    assert not wrong, f"password min length drifted from {MIN_LEN}: {wrong}"


def test_every_require_symbol_copy_matches():
    found = copies(r"PASSWORD_REQUIRE_SYMBOL\W{1,4}(\w+)")
    assert len(found) >= 2, f"expected copies in app/config.py and .env.example, found {found}"
    expected = {"yes", "true", "1"} if REQUIRE_SYMBOL else {"no", "false", "0"}
    wrong = [(f, v) for f, v in found if v.lower() not in expected]
    assert not wrong, f"password symbol rule drifted from {REQUIRE_SYMBOL}: {wrong}"
