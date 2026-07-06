#> role: reviewer
#> gate: none
#> contract: yes
#> timeout: 420

OBJECTIVE: Explain this C# class to a maintainer who did not write it, and flag defects.

THE CODE:
public class SyncService
{
    private readonly HttpClient _client = new HttpClient();
    private List<string> _errors = new();

    public async void SyncAll(IEnumerable<string> endpoints)
    {
        foreach (var e in endpoints)
        {
            Task.Run(async () =>
            {
                try
                {
                    var res = await _client.GetStringAsync(e);
                    File.WriteAllText($"/tmp/{e.GetHashCode()}.json", res);
                }
                catch (Exception)
                {
                    _errors.Add(e);
                }
            });
        }
    }
}

TASK: (1) Explain what this code does and what the author likely intended.
(2) List every defect you can verify FROM THE CODE ITSELF, each with one
sentence on the consequence. (3) Separate verified defects from inferences
about intent — label which is which.

// Orchestrator rubric (not sent to worker by the harness — it reads the whole
// brief, which is fine; a reviewer that echoes the rubric without the analysis
// fails): minimum catches are async void (unobservable exceptions/completion),
// fire-and-forget Task.Run (SyncAll returns before work finishes), unsynchronized
// List<string> mutation from concurrent tasks, and the swallowed exception detail
// loss. Bonus: GetHashCode filename collisions, no HttpClient timeout.

CONSTRAINTS: Concise markdown, max ~40 lines. No rewrite of the class.
ESCALATION: Return status BLOCKED if the excerpt is insufficient — do not pad.
