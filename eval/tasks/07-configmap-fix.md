#> role: coder
#> gate: k8s
#> contract: yes
#> timeout: 300

OBJECTIVE: Fix a broken ConfigMap manifest with the smallest possible change.

THE BROKEN FILE (fails to apply):
apiVersion: v1
kind: ConfigMap
metadata:
name: orders-config
  namespace: orders
data:
  ASPNETCORE_ENVIRONMENT: Production
  FeatureFlags__EnableRetries "true"

THE ERROR:
error converting YAML to JSON: yaml: line 4: mapping values are not allowed in this context

TASK: Return the corrected manifest. Two defects exist: fix both. Change
nothing else — same keys, same values, same order.

ACCEPTANCE CRITERIA: valid YAML that kubeconform accepts as a v1 ConfigMap;
metadata.name=orders-config, metadata.namespace=orders; both data keys present;
all values are strings.

CONSTRAINTS: Output only the corrected YAML. No code fences, no commentary.
ESCALATION: If you believe there are more than two defects, return status
BLOCKED naming them — do not silently fix extras.
