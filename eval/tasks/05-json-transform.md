#> role: coder
#> gate: json
#> gate_args: activeUserIds,byDepartment,counts.total,counts.active
#> contract: yes
#> timeout: 300

OBJECTIVE: Transform a users payload into a summary document.

INPUT:
{
  "users": [
    {"id": 101, "name": "Ana",   "department": "platform", "active": true},
    {"id": 102, "name": "Bo",    "department": "platform", "active": false},
    {"id": 103, "name": "Cyra",  "department": "billing",  "active": true},
    {"id": 104, "name": "Dev",   "department": "billing",  "active": true}
  ]
}

TASK: Produce the transformed JSON with exactly this shape:
- "activeUserIds": array of ids of active users, ascending
- "byDepartment": object mapping department -> array of user names in that
  department (all users, active or not), names in input order
- "counts": {"total": <all users>, "active": <active users>}

ACCEPTANCE CRITERIA: well-formed JSON; values correct for the input above;
no fields beyond the three specified.

CONSTRAINTS: Output only the raw JSON document. No code fences, no commentary.
ESCALATION: Return status BLOCKED if the spec is ambiguous — do not improvise.
