# Release ownership
GitHub Actions builds the three images, runs black-box tests against Compose, and scans every image with Trivy. Every reported critical vulnerability blocks publication. A successful main run with AWS variables configured publishes images to immutable ECR tags and commits their digests to the EKS overlay. Pull requests run verification without AWS credentials. The local overlay consumes manually imported images.

Argo CD reconciles desired application resources. Argo Rollouts owns revision selectors and the two inventory route weights. The HPA owns the rollout replica count. The Application defines narrow field exceptions for these controllers. Use a healthy inventory baseline before testing a second revision.

## Observe the experiment
Forward the gateway on localhost:8080. Start `k6 run --out json=evidence.json tests/traffic.js`. The response header X-Nexus-Revision identifies the serving replica set. Group revision_requests points by their revision and timestamp during the 10% window. Record numerator, denominator, time interval and observed share. The configured weights and the measured split are separate pieces of evidence.

A new pod template starts at 10% traffic. After 90 seconds the analysis requires at least 15 estimated requests in the last 90 seconds and a 5xx fraction below 5% for three evaluations. The query filters the canary pod-template hash and gates low volume. Missing canary traffic fails the volume check. Healthy runs promote to 100%.

## Reliability checks
- Drift: change the frontend Deployment CPU request with kubectl set resources. Watch the Git value return and capture Argo CD events.
- Recovery: record frontend pod UIDs, delete a single frontend pod, watch the replacement reach Ready and compare UIDs.
- Scaling: run k6 with VUS=80 and DURATION=8m. Watch kubectl top pods and kubectl -n nexus get hpa -w. Adapt load until measured utilization exceeds 55%. Record the baseline, peak, and scale-down after load ends.
- Isolation: from a disposable unrelated pod, attempt TCP to db.nexus.svc:5432. Save the timeout and successful API readiness check. Remove the disposable pod.
- Observability: port-forward service/monitor-grafana in monitoring and open NEXUS delivery. In Explore query Loki with {namespace="nexus"}. Correlate inventory 503s with the AnalysisRun timestamps.

## Portfolio evidence
Record the commit SHA, Actions run, scanner output, ECR digests, Argo CD revision, sampled routing weights, observed response counts, AnalysisRun and recovered application. Save the raw results before editing the recording. Use the architecture SVG for the first LinkedIn post, a measured recovery clip for the second, measured manual vs automated release steps for the third, and the verified case study for the fourth.
