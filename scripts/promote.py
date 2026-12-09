import json
import sys
from pathlib import Path

service, repository, digest = sys.argv[1:]
path = Path("kubernetes/overlays/eks/kustomization.yaml")
overlay = json.loads(path.read_text())
image = next(item for item in overlay["images"] if item["name"] == f"nexus/{service}")
image.pop("newTag", None)
image.update(newName=repository, digest=digest)
path.write_text(json.dumps(overlay, indent=2) + "\n")
