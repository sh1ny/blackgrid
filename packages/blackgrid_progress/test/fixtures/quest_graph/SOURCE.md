# Frozen tarkov.dev quest graph data

`manifest.json` records the REST URL, UTC fetch time, original task count, raw response body SHA-256 and projection SHA-256 for each supported mode. The response body hash is capture provenance; the raw bodies are not committed. The tests verify the committed projection hash with LF line endings and use no network connection.

The three projections contain every source task in source order. They keep the keyed `data.tasks` wire shape and copy these fields without changing their values:

- `id`, `trader`, `normalizedName`, `taskRequirements`, `kappaRequired` and `lightkeeperRequired`.
- `startRewards.items` and `finishRewards.items`, keeping each row's `item` and `count` in order. Repeated item rows are preserved.
- `objectives`, keeping each row's `id` and `type` so the package can parse the tasks and still detect shared objective IDs.

The projections omit item attributes, other reward kinds, and task and objective facts that the graph, reward and flag tests do not use. They do not fill in a missing field. A projected task's assigning trader ID comes from the task dataset; the tests collect those IDs for the parser. The separate M9 excerpts in `../tarkov_dev/` are unchanged.

## Reproducing a projection

Fetch the recorded URL without redirects and hash the response body. Select the fields above from each keyed task, keeping the listed field order. Put start rewards before finish rewards and objectives last. Encode UTF-8 JSON without trailing spaces, with `{"data":{"tasks":{` on the first line, each JSON-encoded task key and its value on one line, and `}}}` on the last line. Keep the final LF. Record the original task count and both digests when deliberately updating the capture; a later fetch can return different data.
