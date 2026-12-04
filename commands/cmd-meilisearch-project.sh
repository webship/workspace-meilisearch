#!/usr/bin/env bash

# workspace-name: Meilisearch (search engine)

# Installed by the Meilisearch plugin (plugins.sh --install meilisearch); __WORKSPACE__ is the workspace it was
# installed into.
#
# Run the Meilisearch search engine from its official image (1.59.0, the latest, or 1.55.1 with --line), always with a
# master key made here (.webship-meilisearch/master-key, 0600). Development mode, the default, serves its dashboard at
# its address; --production turns the dashboard off, as a public site should run. Its Enterprise Edition parts are
# never turned on. The workspace is container-based (DDEV by default, at https://<name>.ddev.site); --runtime docker,
# podman or kubernetes builds it on Docker Compose, Podman or a Kubernetes cluster instead.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="meilisearch";
distribution_title="Meilisearch";
distribution_webroot="";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/meilisearch/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/meilisearch/args/arg-meilisearch.sh || exit 1 ;

shift $#;

meilisearch_build ;
