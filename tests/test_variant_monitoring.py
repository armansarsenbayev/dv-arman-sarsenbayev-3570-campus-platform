"""Alert thresholds in the Prometheus rules and the dashboard must match the variant."""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TFVARS = (ROOT / "infra/terraform.tfvars").read_text()
RULES = (ROOT / "k8s/monitoring/prometheus.yaml").read_text()
DASHBOARD = json.loads((ROOT / "k8s/monitoring/dashboards/tutoring-platform.json").read_text())


def tfvar(name: str) -> str:
    return re.search(rf"^\s*{name}\s*=\s*\"?([^\"\n#]+?)\"?\s*(#.*)?$", TFVARS, re.M).group(1).strip()


def rule_expr(alert: str) -> str:
    m = re.search(rf"- alert: {alert}\n\s+expr: \|?\n?(.*?)\n\s+(for|labels):", RULES, re.S)
    assert m, f"alert {alert} missing"
    return m.group(1)


def test_error_rate_alert_uses_the_variant():
    assert rule_expr("HighErrorRate").strip().endswith(f"> {tfvar('alert_error_rate_pct')}")


def test_p95_alert_uses_the_variant():
    expr = rule_expr("HighLatencyP95")
    assert "histogram_quantile(0.95" in expr
    assert expr.strip().endswith(f"> {tfvar('alert_p95_ms')}")


def test_at_least_three_alerts():
    assert len(re.findall(r"- alert: ", RULES)) >= 3
    assert "PostgresDown" in RULES


def test_dashboard_thresholds_match():
    titles = {p["title"]: p for p in DASHBOARD["panels"]}
    err = next(p for t, p in titles.items() if t.startswith("5xx error rate"))
    lat = next(p for t, p in titles.items() if t.startswith("Latency p50 / p95"))
    steps = lambda p: [s["value"] for s in p["fieldConfig"]["defaults"]["thresholds"]["steps"]]  # noqa: E731
    assert int(tfvar("alert_error_rate_pct")) in steps(err)
    assert int(tfvar("alert_p95_ms")) in steps(lat)
