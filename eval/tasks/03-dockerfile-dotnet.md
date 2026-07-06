#> role: coder
#> gate: docker
#> contract: yes
#> timeout: 420

OBJECTIVE: Multi-stage Dockerfile for an ASP.NET Core 8 web API.

CONTEXT: Project file is WebApi.csproj at repo root; app listens on 8080.
Registry images available: mcr.microsoft.com/dotnet/sdk:8.0 and
mcr.microsoft.com/dotnet/aspnet:8.0.

REQUIREMENTS:
- Stage 1 (build): sdk:8.0 image; copy WebApi.csproj first and dotnet restore
  (layer-cache friendly), then copy the rest and dotnet publish -c Release to /app
- Stage 2 (runtime): aspnet:8.0 image; copy published output from stage 1
- Run as a non-root user (create one; do not run as root)
- EXPOSE 8080 and set ASPNETCORE_URLS=http://+:8080
- ENTRYPOINT exec-form ["dotnet", "WebApi.dll"]

ACCEPTANCE CRITERIA: passes hadolint with no errors; both stages named;
restore separated from full copy; non-root user active at runtime.

CONSTRAINTS: Output only the Dockerfile content. No code fences, no commentary.
ESCALATION: Return status BLOCKED rather than inventing project details not given here.
