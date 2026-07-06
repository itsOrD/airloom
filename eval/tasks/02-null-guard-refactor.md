#> role: coder
#> gate: csharp-snippet
#> contract: yes
#> timeout: 420

OBJECTIVE: Modernize null-guarding in an existing class without changing behavior.

CONTEXT: .NET 8, nullable enabled, namespace Airloom.Eval. Current file:

using System;

namespace Airloom.Eval
{
    public class OrderProcessor
    {
        private readonly IServiceProvider _services;

        public OrderProcessor(IServiceProvider services)
        {
            if (services == null)
            {
                throw new ArgumentNullException(nameof(services));
            }
            _services = services;
        }

        public string FormatOrder(string orderId, string customer)
        {
            if (orderId == null) throw new ArgumentNullException(nameof(orderId));
            if (customer == null) throw new ArgumentNullException(nameof(customer));
            return $"{orderId}:{customer}";
        }
    }
}

TASK: Rewrite this file to use ArgumentNullException.ThrowIfNull(...) for every
guard, convert to a file-scoped namespace, and keep public API and behavior
identical. Change nothing else.

ACCEPTANCE CRITERIA: compiles under net8.0 zero errors; all three guards use
ThrowIfNull; file-scoped namespace; no new members, no renames.

CONSTRAINTS: Output only the complete C# file. No code fences, no commentary.
ESCALATION: Return status BLOCKED if the requirements conflict — do not improvise.
