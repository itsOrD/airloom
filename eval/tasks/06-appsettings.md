#> role: coder
#> gate: json
#> gate_args: Logging.LogLevel.Default,ConnectionStrings.Primary,Gcp.ProjectId,Gcp.PubSub.OrdersTopic
#> contract: yes
#> timeout: 300

OBJECTIVE: Produce appsettings.json for a .NET 8 service on GCP.

REQUIREMENTS — exactly these settings, no others:
- Logging.LogLevel.Default = "Information"
- Logging.LogLevel."Microsoft.AspNetCore" = "Warning"
- ConnectionStrings.Primary = "Host=127.0.0.1;Port=5432;Database=orders;Username=orders_svc"
- Gcp.ProjectId = "acme-prod"
- Gcp.PubSub.OrdersTopic = "orders-events"
- AllowedHosts = "*"

ACCEPTANCE CRITERIA: well-formed JSON; every path above present with the exact
value given; nothing extra.

CONSTRAINTS: Output only the raw JSON document. No code fences, no commentary.
ESCALATION: Return status BLOCKED if a requirement is ambiguous — do not improvise.
