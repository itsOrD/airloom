#> role: coder
#> gate: csharp-snippet
#> contract: yes
#> timeout: 420

OBJECTIVE: Create a C# string extension method for safe truncation.

CONTEXT: .NET 8 class library, nullable reference types enabled, file-scoped
namespaces are the house style. Namespace must be Airloom.Eval.

Produce ONE complete C# file containing:
- public static class StringExtensions
- public static string Truncate(this string? value, int maxLength)
  - null or empty input returns string.Empty
  - maxLength < 0 throws ArgumentOutOfRangeException naming the parameter
  - value.Length <= maxLength returns value unchanged
  - otherwise returns the first maxLength characters with no suffix added

ACCEPTANCE CRITERIA:
- Compiles under net8.0 with Nullable=enable, zero errors
- No packages beyond the BCL; no other types in the file
- XML doc comment on the public method

CONSTRAINTS: Output only the C# file content. No code fences, no commentary.
ESCALATION: If any requirement seems contradictory, return status BLOCKED — do not improvise.
