"""Offline repository wiring checks. Run from the repository root."""
import ast
import json
from pathlib import Path
from xml.etree import ElementTree

base = Path("kubernetes/base")
load = lambda p: json.loads(p.read_text())
resources = [load(base / name) for name in load(base / "kustomization.yaml")["resources"]]
objects = {(r["kind"], r["metadata"]["name"]): r for r in resources}
assert len(objects) == len(resources)
rollout = objects["Rollout", "inventory"]["spec"]["strategy"]["canary"]
route = objects["HTTPRoute", "inventory"]["spec"]["rules"][0]
assert [b["name"] for b in route["backendRefs"]] == [rollout["stableService"], rollout["canaryService"]]
assert [b["weight"] for b in route["backendRefs"]] == [100, 0]
for route in (r for r in resources if r["kind"] == "HTTPRoute"):
    for backend in route["spec"]["rules"][0]["backendRefs"]:
        assert ("Service", backend["name"]) in objects
assert ("AnalysisTemplate", rollout["steps"][2]["analysis"]["templates"][0]["templateName"]) in objects
assert rollout["steps"][0]["setWeight"] == 10
for env in ("local", "eks"):
    overlay = load(Path(f"kubernetes/overlays/{env}/kustomization.yaml"))
    assert {i["name"] for i in overlay["images"]} == {"nexus/inventory", "nexus/order", "nexus/frontend"}
assert (base / "schema.sql").read_bytes() == Path("services/schema.sql").read_bytes()
for p in Path(".").rglob("*.py"):
    ast.parse(p.read_text(), filename=str(p))
ElementTree.parse("docs/architecture.svg")
assert len(load(Path("observability/dashboard.json"))["panels"]) >= 4
print(f"Validated {len(resources)} Kubernetes resources, both overlays, schema copies, Python syntax, dashboard and SVG.")
