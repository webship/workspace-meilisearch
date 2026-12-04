/**
 * Meilisearch for Webship Workspace: a plugin for the Meilisearch search engine.
 *
 * What the package carries is placed by the installer from the manifest: the builder in the sites folders, its
 * functions, argparse and machine files (the project's compose service on DDEV, a first feature and its made-up books)
 * under core/scripts/plugins/meilisearch/, its AI items (ai/) in the AI folders. The builder runs the official image of
 * a line by digest, always with a master key; its dumps are the plugin's to back up and restore (the core's database
 * hook). The step pack (@webship-js/meilisearch-steps) goes into the testing setup of such a project with the core's
 * `cmd-tools-testing.sh <project>`. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name, which its functions are named after. */
export const PLATFORM = 'meilisearch';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-meilisearch-project.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['meilisearch-builder', 'meilisearch-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['meilisearch-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['meilisearch-test'];

/** The prompts the installer places in the AI Prompts folder: whole launch commands for a new session. */
export const PROMPTS = ['meilisearch-build-and-test', 'meilisearch-scenarios-for-a-project'];

/** What the assistant is told about Meilisearch in this workspace. */
export function assistantContext(): string {
  return [
    'Meilisearch (a plugin, @webship.co/workspace-meilisearch): its builder runs the Meilisearch search engine from its official image by digest,',
    'with `bash cmd-meilisearch-project.sh <name> --install` from a sites folder (dev, test, sandboxes, demos), at https://<name>.ddev.site: 1.59.0 by',
    'default, or `--line 1.55.1`; always with a master key, in <project>/.webship-meilisearch/master-key. Development mode (the default) serves its',
    'dashboard at its address; `--production` turns it off, as a public site should run. Its Enterprise Edition parts (network and sharding, S3',
    'snapshots, dynamic search rules: BUSL-1.1, non-production only) are never turned on. Its data is in the project\'s data/; the row\'s Backup',
    'and Restore use its own dumps (the core\'s database hook), a restore refused for a dump newer than the line or of another major version.',
    '`--runtime docker`, `podman` or `kubernetes` builds it on Docker Compose, Podman or a Kubernetes cluster instead.',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the step pack @webship-js/meilisearch-steps on such a project: its steps index',
    'documents and wait for their tasks, search through the API (filters, sort, facets, highlighting) and in the dashboard, make keys with',
    'limited rights and read their refusals, and delete what a scenario made.',
    `For building or fixing a Meilisearch project, hand over to the agent \`${AGENTS[0]}\`; for testing one, to \`${AGENTS[1]}\`.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <project>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never print or paste the master key or a key.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
