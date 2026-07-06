#> role: fast
#> gate: k8s
#> contract: no
#> timeout: 300

OBJECTIVE: Add resource requests/limits to an existing Deployment. Mechanical
edit — change nothing else.

THE FILE:
apiVersion: apps/v1
kind: Deployment
metadata:
  name: billing-worker
  namespace: billing
spec:
  replicas: 1
  selector:
    matchLabels:
      app: billing-worker
  template:
    metadata:
      labels:
        app: billing-worker
    spec:
      containers:
      - name: worker
        image: europe-west1-docker.pkg.dev/acme-prod/apps/billing-worker:2.1.0

TASK: Add to the "worker" container exactly:
  resources with requests cpu=250m memory=256Mi and limits cpu=1 memory=512Mi
Return the complete updated manifest, otherwise byte-identical to the input.

CONSTRAINTS: Output only the YAML. No code fences, no commentary.
