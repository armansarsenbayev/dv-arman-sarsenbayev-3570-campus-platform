"""Variant values used by the Kubernetes manifests must match infra/terraform.tfvars."""

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TFVARS = (ROOT / "infra/terraform.tfvars").read_text()


def tfvar(name: str) -> str:
    return re.search(rf"^\s*{name}\s*=\s*\"?([^\"\n#]+?)\"?\s*(#.*)?$", TFVARS, re.M).group(1).strip()


def test_hpa_cpu_target_is_the_variant():
    hpa = (ROOT / "k8s/hpa.yaml").read_text()
    assert f"averageUtilization: {tfvar('hpa_cpu_target')}" in hpa


def test_every_k8s_name_starts_with_the_prefix():
    prefix = tfvar("prefix")
    for f in (ROOT / "k8s").glob("*.yaml"):
        for name in re.findall(r"^  name: (\S+)", f.read_text(), re.M):
            assert name.startswith(prefix), f"{f.name}: {name}"


def test_never_deploy_latest():
    for f in (ROOT / "k8s").glob("*.yaml"):
        assert ":latest" not in f.read_text(), f.name
