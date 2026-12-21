## Inspiration

Anyone who has opened the re:Invent catalog knows the problem. There are thousands of sessions across six venues, and a hands-on workshop in one hotel overlaps a talk in another. I was also preparing a 20-minute talk for the Neo4j booth theater, *Build an Expert Agent with AWS Strands Agents and Neo4j Relate*. I wanted a live demo rather than slides: a planner that visitors can type a goal into, and then watch an agent build their day from a graph.

## What it does

You tell it what you care about, for example "see Jeremy's talk, then as many agent talks as fit on Wednesday". It searches the catalog, builds a conflict-free agenda, and explains each pick with the path through the graph that led to it. You can then keep editing in chat ("drop IND302-R", "opt for AIM278-S"). The page shows:

- the agenda,
- a stylized venue map with travel-time estimates,
- "Considered, not chosen" sessions with a one-click **+ Add** (or **↩ Add back**),
- an "under the hood" panel with the Cypher that ran.

A command-line guide answers one-off questions such as "Which MCP talks are at the Venetian on Wednesday?" from the same graph.

## How we built it

- **AWS Strands Agents** orchestrates the model and its tools. The model is OpenAI via `OPENAI_MODEL`, and `gpt-5.4-mini` is the default.
- **Neo4j Relate** (`relate-db`) holds the catalog as one committed `.rl` file. It models sessions, venues, topics, services, repeat runs (`REPEAT_OF`) and `TRAVEL` edges between venues.
- **Hybrid search** is a single Cypher statement. A vector `SEARCH` is pre-filtered by date, venue, start time and kind. A full-text `SEARCH` filters afterwards. The two are fused with reciprocal rank fusion:

$$
\text{score}(d) \;=\; \sum_{r \in \{\text{vector},\,\text{text}\}} \frac{1}{k + \text{rank}_r(d)}
$$

  where $k$ is a smoothing constant (commonly 60). Results are split into *contains the keywords* and *merely similar*, so the model never calls a similar session "about MCP".
- **A deterministic scheduler** does the timing in plain Python (`check`, `solve`, `plan_agenda`). Session $j$ can follow session $i$ only if

$$
\text{start}_j \;\ge\; \text{end}_i + t(v_i, v_j),
$$

  where $t(v_i, v_j)$ is the travel estimate between their venues, read from the `TRAVEL` edges. The solver also allows one run per session series.
- **The front end** is a single page with an inline SVG map. It uses no map tiles, so it works on booth Wi-Fi.
- **Neo4j content** (the booth theater schedule and the Neo4j After Dark event) is loaded from a CSV and a JSON file and badged on the page.

## Challenges we ran into

- **The LLM was a bad scheduler.** Early versions let the model do the timing. It invented conflicts between sessions in the same venue, gave up on replans, and stopped calling tools after a refusal. The fix was to move correctness into code. The model proposes candidates, Python decides what fits, and the page renders only saved state.
- **Keeping versus swapping.** "Keep what still fits" fought with "do what I just asked". Swapping in one session pushed off unrelated ones, dropped sessions crept back in from old candidate lists, and the agent once put its entire agenda in its reject list. This led to first-class `include` and `drop` parameters, pinned sessions, and a rule that this turn's asks outrank earlier ones.
- **"As many as fit"** is not something an agent works out reliably, so it became a slot field the scheduler expands itself.
- **Off-topic filler.** A vague slot label like "Talk 1" pulled a Nova Sonic session into a Strands request. The scheduler's own finds are now limited to replans of carried-over slots.
- **Hallucinated inputs.** Pushed to plan at once, the agent invented session codes (S1–S5) and a conference day. `plan_agenda` now refuses dates that aren't conference days and codes that aren't in the catalog.
- **Variance.** Single test runs hid regressions, so every change gets several runs.

## Accomplishments that we're proud of

- The agent can't invent a schedule conflict, because the schedule is checked by code rather than by the model.
- Edits in chat behave the way a visitor expects: asking for a swap replaces only the sessions it actually conflicts with.
- The scripted booth demo passes on repeated runs, and the nine unscripted goal conversations, which replay past regressions, passed 9/9 on the last full run.
- The whole catalog, with vector and full-text indexes, ships as one portable `.rl` file, and the planner needs no map tiles or external services beyond the model.
- The page shows its work. Visitors can see the Cypher, the hybrid search, and the graph path behind each pick.

## What we learned

- Let the LLM handle language and judgment, and let code handle arithmetic and constraints. The agent got better each time I took work away from it.
- A graph earns its place when the answers are paths ("why this session?", "what's near here?") and not just rows.
- Hybrid search beats either half alone, but only if you tell the model which results matched and which were merely similar.
- If you can replay a failed tool call deterministically against the solver, you can fix it. Logging tool arguments was the most useful debugging move.
- Model choice is a trade-off. `gpt-5.4` picked better candidates in free-form chat, but was slower (about 8.0 s per turn against 5.9 s).

## What's next for AWS re:Invent Schedule Planner Agent

- **A take-away for visitors:** a QR code carrying the agenda, since phones can't reach a localhost demo. It would either encode the agenda as text or be hosted.
- **Richer graph paths for Neo4j sessions,** by tagging them with topics and services so the "why this session" graph is less sparse.
- **The same graph in the browser** with `@relate/relate-wasm`, using a Cypher-script export, because the WASM build can't open `.rl` files.
- **Cleanup:** keep the shared prompt text in one place, and remove the unused 85 MB `.reinvent-2026/` cache from git.
- **Better picks on open-ended requests,** by trying a stronger model, and tightening the case where the agent nominates a loosely related session.
