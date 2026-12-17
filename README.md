<p align="center"><img src="https://raw.githubusercontent.com/webship/workspace-meilisearch/1.0.x/assets/logo.svg" alt="Meilisearch icon" width="96"></p>

# @webship.co/workspace-meilisearch

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-meilisearch) · [GitHub](https://github.com/webship/workspace-meilisearch) · [Issues](https://github.com/webship/workspace-meilisearch/issues) · [Releases](https://github.com/webship/workspace-meilisearch/releases) · [Docs](https://webship.co/docs/webship-workspace/1.0.x/plugins/meilisearch) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Meilisearch for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that runs the
Meilisearch search engine from its official image; the [search engine's step pack](https://github.com/webship/meilisearch-steps)
wired into the testing setup of such a project; and its AI items — two agents, a skill, a command and two prompts for
building and testing search engines — each listed in the workspace folder of its kind.

- **The official image of a line, by digest:** 1.59.0, the latest, or 1.55.1 with `--line`, about a month older. It
  runs as the project's own user, by the image's own init (tini), the server as its main process, so a stop reaches it.
- **Always a master key.** The builder makes one into `.webship-meilisearch/master-key` (0600); the server refuses
  every request without a key but its health check. Development mode would otherwise run unprotected: the builder never
  starts one without a key.
- **Development mode** (`MEILI_ENV=development`, the default) serves the search engine's own dashboard at its address,
  for people and for the step pack's dashboard steps. **A public site runs in production mode** (`--production`),
  which turns the dashboard off.
- **Memory:** the search engine's container is capped at 512 MB on every runtime, DDEV, Docker Compose, Podman and
  Kubernetes, through the core's runtime layer (`rt_memory`,
  [webship/workspace#1044](https://github.com/webship/workspace/issues/1044)): `mem_limit` and `memswap_limit` on
  Docker Compose, Podman and DDEV, a 512Mi limit (and a 128Mi request) on Kubernetes. The server's own indexing memory
  is limited too, to 256 MiB (`MEILI_MAX_INDEXING_MEMORY`). Measured: about 34 MiB at the start, 60 MiB with 50
  documents indexed.
  - **To change it,** set `memory:` in the plugin's tab in Settings (`core/config/plugin.meilisearch.settings.yml`):
    `"meilisearch=1g web=1g"` (the search engine is the `meilisearch` service on DDEV, the `web` service on the other
    runtimes), or `"web=none"` to take the limit away. The next start of the project applies it, and says what applies
    (`memory: web=1g`).
- **Its dumps** are the plugin's to back up and restore: see [Its dumps](#its-dumps).
- Telemetry is off (`MEILI_NO_ANALYTICS=true`).

The workspace is container-based (DDEV by default): a project is a row like any other, so the row menus the core draws
(start, stop, launch, backup, restore, clone, remove, tests) work on it. It needs Webship Workspace 1.0.60 or newer,
the core with the database hook (webship/workspace#937) and the memory limits (webship/workspace#1044), and says so on
an older one before it makes anything.

## Licence of the search engine, and its Enterprise Edition

Meilisearch is `MIT AND OpenLDAP AND BUSL-1.1`: MIT, its LMDB connector under the OpenLDAP licence, and the parts
marked "Enterprise Edition (EE)" under the Business Source License 1.1, whose use grant allows non-production use
only (testing, development, evaluation). **Production use of the EE features needs Meilisearch's commercial licence.**
This plugin only pulls the official image (it never redistributes it) and **never turns the EE features on**: the
network and sharding of several instances, S3 snapshots, dynamic search rules. The image runs none of them by default:
with a master key set, `GET /experimental-features` answers every feature off (`"network": false`,
`"dynamicSearchRules": false`), and `GET /network` answers 400 `"feature_not_enabled"`.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require meilisearch --with-needs     # npm install into the dashboard
bash core/scripts/plugins.sh --activate meilisearch --with-needs    # plugins.meilisearch in settings.yml
bash core/scripts/plugins.sh --install meilisearch                  # the builder, functions, args, AI items
bash core/scripts/plugins.sh --configure meilisearch                # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require meilisearch --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page.

| What | Lands in |
| --- | --- |
| `cmd-meilisearch-project.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `meilisearch-builder`, `meilisearch-tester` | `ai-agents/` |
| The skill `meilisearch-scenarios` | `ai-skills/` |
| The command `/meilisearch-test` | `ai-commands/` |
| The prompts `meilisearch-build-and-test`, `meilisearch-scenarios-for-a-project` | `ai-prompts/` |

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there).
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its items are placed in.

Everything the server does runs in its own container, through the container tool the workspace already needs. The
builder's own requests to the server (its health check, a dump) are sent from the machine with Python, the master key
read from its file inside Python, never on a command line.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-meilisearch-project.sh` | The builder, in the Build list as **Meilisearch (search engine)** |
| `scripts/functions/fun-meilisearch.sh` | The bash functions behind it; the names the core's tools look for (`set_meilisearch_users`, `add_meilisearch_users`, `cancel_meilisearch_users`, `testing_configure_meilisearch`) and the database hook (`meilisearch_is_project`, `meilisearch_export_db`, `meilisearch_import_db`, `meilisearch_db_extension`) |
| `scripts/args/arg-meilisearch.sh` | Its argparse; the Build form draws the builder's flags from it |
| `scripts/docker-compose.meilisearch.yaml` | On DDEV, the server's service (512 MB), copied into the project's `.ddev/` |
| `testing/site.feature`, `testing/books.json` | The first feature a project gets when testing is set up, and its 50 made-up books |
| `ai/` | The agents, the skill, the command and the prompts |
| `src/index.ts` | `register(api)`: what the assistant is told about Meilisearch here |
| `features/meilisearch.feature`, `features/meilisearch-runtimes.feature` | Scenarios for the dashboard's own browser suite |

## Users and roles

None: the sites this covers have no sign-in, so no account is needed.

## The commands

### Build and serve

```bash
cd ~/workspace/dev
bash cmd-meilisearch-project.sh search1 --install                      # 1.59.0, development mode
bash cmd-meilisearch-project.sh search1 --install --line 1.55.1
bash cmd-meilisearch-project.sh search1 --install --production         # no dashboard: a public site
bash cmd-meilisearch-project.sh search1 --install --runtime docker --launch
```

| Flag | What it does |
| --- | --- |
| `--line 1.59.0` / `--line 1.55.1` | The line of Meilisearch: its official image, by digest |
| `--production` | Production mode: no dashboard |
| `--install` | Starts it and checks its health |
| `--runtime ddev` / `docker` / `podman` / `kubernetes` | The container runtime |
| `--launch` | Opens its address in a browser (the dashboard, in development mode) |

The project's folder: `data/` (the server's database `data.ms`, its dumps in `dumps/`) and `.webship-meilisearch/`
(0700): `master-key`, `env.sh` (the server's settings), `line`. Read the master key from its file when you need it,
and never paste it anywhere else.

### Its dumps

The row's Backup asks the server for a dump (`POST /dumps`, its task waited for) and moves it out of `data/dumps/` into
a `.dump` file beside the archive. The row's Restore checks the dump's version first:

- **a dump from an older line of the same major version imports** into a newer one (a dump of 1.55.1 into 1.59.0,
  proven: its documents and settings kept);
- **a dump newer than the project's line is refused**, and **a dump of another major version is refused**, each with
  its reason, before anything is changed.

Then it stops the server, puts the old database aside, starts the server on a fresh database that imports the dump,
and removes the old database once the server answers; if it does not, the old database goes back as it was.

### Test a project

```bash
bash cmd-tools-testing.sh search1          # webship-js, the step pack, the master key read at the run, a first feature
bash cmd-tools-testing.sh search1 --run
```

The testing setup adds `@webship-js/meilisearch-steps` ^2.0.0, its step definitions, the master key
(`MEILISEARCH_MASTER_KEY`, or read at the run from the project's `master-key`; never written into `cucumber.js`), the
project's address, a first feature and its documents (`tests/data/books.json`, our own made-up books). A scenario reads:

```gherkin
Feature: Search
  Background:
    Given the search engine has the index "books" with the documents of "tests/data/books.json"

  Scenario: Found, filtered, refused
    Given the search engine's index "books" has the filterable attributes "genre"
    When I search the search engine's index "books" for "lighthous" filtered by "genre = mystery"
    Then the search engine should find "The Winter Lighthouse" in its "title"
    When I search the search engine's index "books" for "lighthouse"
    Then the search engine should find 4 documents
    And the search engine should highlight "Lighthouse" in its "title"
    When I send the search engine "GET /indexes" without a key
    Then the search engine should answer 401 "missing_authorization_header"
    Given the search engine has a key "reader" that may only "search" on "books"
    When I send the search engine "DELETE /indexes/books" with the key "reader"
    Then the search engine should answer 403 "invalid_api_key"
    And the search engine should be available
```

### Runtimes

| Runtime | The address | Proven with this builder |
| --- | --- | --- |
| DDEV (the default) | `https://<name>.ddev.site` | Yes: the pack 8/8 (the dashboard too), the first feature 3/3, dumps (and a 1.55.1 dump imported; a 1.59.0 dump refused by 1.55.1) |
| Docker Compose (`--runtime docker`) | `http://127.0.0.1:<port>` | Yes: the pack 8/8, a dump backed up and restored; a stop in 0.5 s |
| Podman (`--runtime podman`) | `http://127.0.0.1:<port>` | Yes: the pack 8/8, a dump backed up and restored; the container capped at 512 MB by the core (memory.max read back, 768 MB with the setting) |
| Kubernetes (`--runtime kubernetes`) | `http://<node address>:<NodePort>` | Yes (kind): the pack 8/8, a dump backed up and restored; the pod limited to 512Mi by the core (768Mi with the setting); a stop in 0.1 s |

Each proof built 1.59.0 with `--install` (on core 1.0.57). The container's 512 MB limit now comes from the core on every
runtime (core 1.0.60, webship/workspace#1044).

Lando and Docksal are runtimes of the workspace too, not proven with this builder yet: it says so and stops, before
anything is made.

### Keys, not accounts

The search engine has keys, not accounts: `cmd-tools-add-users.sh <name> meilisearch` and
`cmd-tools-cancel-users.sh <name> meilisearch` say so. The step pack makes the keys a scenario needs, and deletes them.

## The AI items

| Item | Kind | What it is for |
| --- | --- | --- |
| `meilisearch-builder` | agent | Builds and fixes search engines: the server, its master key, its dumps' backup and restore |
| `meilisearch-tester` | agent | Writes and runs scenarios with the step pack |
| `meilisearch-scenarios` | skill | The step pack's phrases, the rules that keep a suite green, three example features |
| `/meilisearch-test <project>` | command | Sets the pack up when missing, matches every step, runs, reports |
| `meilisearch-build-and-test` | prompt | Builds a search engine and proves it |
| `meilisearch-scenarios-for-a-project` | prompt | Writes and runs scenarios for its indexes, searches and keys |

Every item says the workspace is container-based (DDEV by default), and the agents and the skill send the reader to
the book *Automated Functional Testing Recipes* first.

## Develop it

```bash
npm install
npm test        # builds, then the unit tests: the manifest, the scripts, the AI items, the needs
npm run lint    # the TypeScript compiler, no output
```

CI runs the same on Node.js 24 and 26, checks that every shell script parses, and runs the plugin's webship-js
features against a dashboard with the plugin installed (`featuresSite`:
`cmd-meilisearch-project.sh ci-meilisearch --install --runtime docker`).

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

## License

ISC (see `LICENSE`). The package carries no code of Meilisearch: the builder pulls the official image.

## Logo

The logo is Simple Icons' Meilisearch icon (`icons/meilisearch.svg` of simple-icons 16.39.0, CC0-1.0), in the colour
the set lists for it (`#FF5CAA`); its path is unmodified. It is not covered by this package's licence.

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.
