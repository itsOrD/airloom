#> role: coder
#> gate: k8s
#> contract: yes
#> timeout: 420

OBJECTIVE: Kubernetes Deployment + Service for an ASP.NET Core API.

CONTEXT: GKE cluster, namespace "orders" already exists. Image:
europe-west1-docker.pkg.dev/acme-prod/apps/orders-api:1.4.2, listens on 8080,
health endpoints /healthz/live and /healthz/ready.

REQUIREMENTS — one YAML document stream (----separated), in this order:
1. apps/v1 Deployment "orders-api" in namespace orders: 2 replicas;
   labels app=orders-api on selector/template; container port 8080;
   livenessProbe on /healthz/live and readinessProbe on /healthz/ready (both HTTP, port 8080);
   resources requests cpu=100m memory=128Mi, limits cpu=500m memory=256Mi;
   securityContext runAsNonRoot=true, allowPrivilegeEscalation=false.
2. v1 Service "orders-api" in namespace orders: ClusterIP, port 80 → targetPort 8080,
   selector app=orders-api.

ACCEPTANCE CRITERIA: valid per kubeconform -strict; exactly two documents;
every field above present with the exact values given.

CONSTRAINTS: Output only YAML. No code fences, no commentary, no extra resources.
ESCALATION: Return status BLOCKED if any requirement is ambiguous — do not improvise.
