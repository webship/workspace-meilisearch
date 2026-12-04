---
name: meilisearch-scenarios
description: The phrases of the search engine's step pack (@webship-js/meilisearch-steps) for webship-js scenarios of a Meilisearch search engine built in the container-based Webship Workspace (DDEV by default) with cmd-meilisearch-project.sh — indexes from JSON documents and their tasks, settings, searches through the API (filters, sorts, facets, highlighting), its dashboard, keys with limited rights and their refusals. Use when writing or fixing a feature for such a project, or when a step about the search engine does not match.
---

# Scenarios for a Meilisearch search engine

Every write to the search engine is a task the steps wait for; every route but the health check needs a key; its own
dashboard (development mode) asks for the key in the browser. The pack's phrases say "the search engine", never the
platform's name. The workspace is container-based (DDEV by default). The pack's own features are its examples:
`examples/indexes.feature` (indexes and searches), `examples/dashboard.feature` (the dashboard) and
`examples/keys.feature` (keys and the server).

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Meilisearch.** Start with `ch11-api-testing-recipes.md` (its REST API, its answers and refusals),
  `ch10-authentication-authorization.md` (keys and their rights) and `ch44-javascript-and-friendly-errors.md` (the
  dashboard's own errors, allowed only at their moments).

## Keeping a suite green

- An index a scenario needs is made with `Given the search engine has the index "…" with the documents of "…"`: made
  afresh, and deleted at the scenario's end. Keys too.
- The master key comes from the environment (or the project's own file, read at the run); never in a feature.
- The dashboard steps need development mode; in production mode use the API steps.
- Never turn on the search engine's Enterprise Edition features (network, S3 snapshots, dynamic search rules).

## The phrases

22 step definitions; each has five examples in its JSDoc block.

### `meilisearch-indexes.steps.js` (10)

- `Given the search engine has the index "<uid>" with the documents of "<file>"`: made afresh, its task waited for;
  deleted at the scenario's end.
- `When I delete the index "<uid>" from the search engine`
- `Then the search engine should have the index "<uid>"` (`with <n> documents`) / `should not have the index "<uid>"`
- `Given the search engine's index "<uid>" has the filterable|sortable|searchable attributes "<a, b>"`
- `Given the search engine's index "<uid>" has the synonyms "<word>" for "<w1, w2>"`
- `When I search the search engine's index "<uid>" for "<q>"` (`filtered by "<filter>"`) (`sorted by "<a:desc>"`)
  (`with the facets "<a>"`)
- `Then the search engine should find "<value>" in its "<field>"` / `should find nothing` / `should find <n> documents`
- `Then the search engine's first hit should have "<value>" in its "<field>"`
- `Then the search engine's facet "<a>" should count <n> for "<value>"`
- `Then the search engine should highlight "<text>" in its "<field>"`

### `meilisearch-dashboard.steps.js` (6)

- `Given I am on the search engine's dashboard with the master key`
- `When I choose the index "<uid>" in the search engine's dashboard`
- `When I search the search engine's dashboard for "<q>"`
- `Then the search engine's dashboard should show the hit "<value>"` / `should show no results`
- `Then the search engine's dashboard should have sent no request outside its address`

### `meilisearch-keys.steps.js` (6)

- `Given the search engine has a key "<name>" that may only "<actions>" on "<indexes>"`: deleted at the scenario's end.
- `When I send the search engine "<METHOD> <path>" with the key "<name>"` (`and the body "<json>"`)
- `When I send the search engine "<METHOD> <path>" with the master key` / `without a key`
- `Then the search engine should answer <status>` (`"<code>"`)
- `Then the search engine should be available`
- `Then the search engine's version should be "<line>"`
