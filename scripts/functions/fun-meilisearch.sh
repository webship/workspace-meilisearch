#!/usr/bin/env bash

# Meilisearch for the Webship Workspace: run the Meilisearch search engine from its official image, and wire the
# search engine's step pack into the testing setup of such a project.
#
# Placed by `plugins.sh --install meilisearch` in core/scripts/plugins/meilisearch/functions/, where bootstrap sources
# it after the core's own functions. Everything runs in containers: the server is the official image of its line,
# pinned by digest, run by the image's own init (tini) as the project's user, the server as its main process, so a stop
# reaches it. It always has a master key, made by the builder (development mode would otherwise run unprotected).
#
# Development mode (the default) serves the server's own dashboard at its address; --production turns it off, as a
# public site should run. The Enterprise Edition parts of Meilisearch (network and sharding, S3 snapshots, dynamic
# search rules: Business Source License 1.1, non-production use only) are never turned on.
#
# The project's folder: data/ (the server's database data.ms, and its dumps in data/dumps/) and .webship-meilisearch/
# (0700): master-key (0600), env.sh (0600: the server's settings), line.
#
# Its database is the plugin's to back up and restore (the core's database hook, webship/workspace#937):
# meilisearch_export_db asks the server for a dump (POST /dumps, its task waited for) and takes the dump out of data/;
# meilisearch_import_db checks the dump's version first (never newer than the line, never another major version), then
# restarts the server on a fresh database that imports it (the old database kept until the import answers).
#
# A project of this builder is recognised by its mark (.ddev/config.meilisearch.yaml on DDEV, `platform: meilisearch`
# in compose.yaml elsewhere), and these names are the ones the core's tools look for:
#   set_meilisearch_users          none: the search engine has keys, not accounts
#   add_meilisearch_users          says so                                 (cmd-tools-add-users.sh <project> meilisearch)
#   cancel_meilisearch_users       says so
#   testing_configure_meilisearch  the step pack in the testing stack      (cmd-tools-testing.sh <project>)
#   meilisearch_is_project, meilisearch_export_db, meilisearch_import_db, meilisearch_db_extension
#                                  the database hook                       (the row's Backup and Restore, core 1.0.42)
#                                  the container's memory limit            (rt_memory, core 1.0.60)

readonly MEILISEARCH_STEPS_PACKAGE='@webship-js/meilisearch-steps';
readonly MEILISEARCH_STEPS_VERSION='^2.0.0';

# The lines the builder is proven with: the official image of each (docker.io/getmeili/meilisearch:v<line>), by digest.
readonly MEILISEARCH_LINES='1.59.0 1.55.1';
readonly MEILISEARCH_DEFAULT_LINE='1.59.0';
readonly MEILISEARCH_IMAGE_1_59_0='docker.io/getmeili/meilisearch@sha256:159db8c7967f7443f7f4b73fe0382e31cbdc27727641d9867d246c71685ad0e5';
readonly MEILISEARCH_IMAGE_1_55_1='docker.io/getmeili/meilisearch@sha256:88f2a08eb9532cc54a60d8fd014a23bf5cfda33d0c01ecbbaca9b4b463e17466';

readonly MEILISEARCH_PORT='7700';
readonly MEILISEARCH_OWN='.webship-meilisearch';
readonly MEILISEARCH_DATA='data';
readonly MEILISEARCH_DB_EXTENSION='.dump';
# The memory the server may give its indexing (its own limit, on every runtime).
readonly MEILISEARCH_INDEXING_MEMORY='256 MiB';
# The search engine's container is capped at this on every runtime, through the core's runtime layer (rt_memory,
# webship/workspace#1044): its own service on DDEV (meilisearch), the project's web service elsewhere. A person changes
# it with `memory:` in core/config/plugin.meilisearch.settings.yml.
readonly MEILISEARCH_MEMORY='512m';
readonly MEILISEARCH_RUNTIMES='ddev docker podman kubernetes';

# The search engine has keys, not accounts: no default users.
function set_meilisearch_users() {
  users=();
}

function meilisearch_image() {
  case "${1:-${MEILISEARCH_DEFAULT_LINE}}" in
    1.59.0) echo "${MEILISEARCH_IMAGE_1_59_0}" ;;
    1.55.1) echo "${MEILISEARCH_IMAGE_1_55_1}" ;;
    *) return 1 ;;
  esac
}

function meilisearch_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of ; else echo 'ddev' ; fi
}

function meilisearch_url() {
  if declare -f rt_url > /dev/null ; then rt_url ; else echo "https://${PROJECT_NAME}.ddev.site" ; fi
}

function meilisearch_is_project() {
  local project_path="$1";
  [ -f "${project_path}/.ddev/config.meilisearch.yaml" ] && return 0 ;
  declare -f rt_is_platform > /dev/null && rt_is_platform "${project_path}" meilisearch ;
}

# The command the server's container runs, from the project's root in it (/var/www/html): its settings (and, for a
# restore, the dump to import), then the server itself, as the main process.
function meilisearch_serve_line() {
  echo "set -a && . ./${MEILISEARCH_OWN}/env.sh && { [ ! -f ./${MEILISEARCH_OWN}/import.env ] || . ./${MEILISEARCH_OWN}/import.env ; } && set +a && exec /bin/meilisearch" ;
}

# The builder's own files: the master key (made once, kept on later builds), the server's settings, the line.
function meilisearch_write_own() {
  local project_path="$1" line="$2" env="$3" own ;
  own="${project_path}/${MEILISEARCH_OWN}" ;
  mkdir -p -m 700 "${own}" "${project_path}/${MEILISEARCH_DATA}/dumps" || return 1 ;
  ( umask 077
    [ -s "${own}/master-key" ] || python3 -c 'import secrets; print(secrets.token_urlsafe(32), end="")' > "${own}/master-key" ;
    {
      echo "# The search engine's settings, written by the Meilisearch builder of the workspace; build again rather than editing by hand."
      echo "MEILI_MASTER_KEY='$(cat "${own}/master-key")'"
      echo "# development serves the dashboard; production (--production) turns it off, as a public site should run."
      echo "MEILI_ENV=${env}"
      echo "MEILI_NO_ANALYTICS=true"
      echo "MEILI_HTTP_ADDR=0.0.0.0:${MEILISEARCH_PORT}"
      echo "MEILI_DB_PATH=/var/www/html/${MEILISEARCH_DATA}/data.ms"
      echo "MEILI_DUMP_DIR=/var/www/html/${MEILISEARCH_DATA}/dumps"
      echo "MEILI_MAX_INDEXING_MEMORY='${MEILISEARCH_INDEXING_MEMORY}'"
    } > "${own}/env.sh" ;
    printf '%s\n' "${line}" > "${own}/line" ;
  ) ;
}

function meilisearch_write_ddev_config() {
  local project_path="$1" line="$2" from="${WORKSPACE_SCRIPTS}/plugins/meilisearch" ;
  if [ ! -f "${from}/docker-compose.meilisearch.yaml" ] ; then
    echo "docker-compose.meilisearch.yaml is not in ${from}: install the plugin (plugins.sh --install meilisearch)." ;
    return 1 ;
  fi
  mkdir -p "${project_path}/.ddev" || return 1 ;
  cp "${from}/docker-compose.meilisearch.yaml" "${project_path}/.ddev/docker-compose.meilisearch.yaml" || return 1 ;
  printf 'MEILISEARCH_IMAGE=%s\n' "$(meilisearch_image "${line}")" > "${project_path}/.ddev/.env" || return 1 ;
  printf '%s\n' "# Meilisearch ${line} in this project: its service (docker-compose.meilisearch.yaml), its image in .env, its" \
    "# data in ../${MEILISEARCH_DATA}/, its settings in ../${MEILISEARCH_OWN}/. Written by the Meilisearch builder of the" \
    "# workspace; build again rather than editing by hand." > "${project_path}/.ddev/config.meilisearch.yaml" ;
}

function meilisearch_runtime_config() {
  local line="$1" ;
  rt_claim meilisearch || return 1 ;
  rt_stack image "$(meilisearch_image "${line}")" || return 1 ;
  rt_serve "${MEILISEARCH_PORT}" "$(meilisearch_serve_line)" ;
}

# The search engine's container capped on every runtime (rt_memory, webship/workspace#1044): its own service on DDEV,
# the project's web service elsewhere, at MEILISEARCH_MEMORY; a person's `memory:` in the plugin's settings wins.
function meilisearch_memory() {
  local service=web ;
  [ "${1:-ddev}" = ddev ] && service=meilisearch ;
  rt_memory "${service}" "${MEILISEARCH_MEMORY}" ;
}

# A request to the search engine from this machine, with the master key read from its file inside Python (never on a
# command line): prints the answer's status, then its body.   meilisearch_request <project folder> <METHOD> <path> [<json>]
function meilisearch_request() {
  local project_path="$1" method="$2" where="$3" body="${4:-}" url ;
  url="$(cd "${project_path}" && PROJECT_NAME="$(basename "${project_path}")" meilisearch_url)" ;
  python3 - "${project_path}/${MEILISEARCH_OWN}/master-key" "${url}${where}" "${method}" "${body}" <<'PYEOF'
import ssl, sys, urllib.request, urllib.error
key_file, url, method, body = sys.argv[1:5]
key = open(key_file).read().strip()
req = urllib.request.Request(url, method=method, data=body.encode() if body else None,
                             headers={'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'})
ctx = ssl._create_unverified_context()
try:
    with urllib.request.urlopen(req, context=ctx, timeout=30) as a:
        print(a.status); print(a.read().decode())
except urllib.error.HTTPError as e:
    print(e.code); print(e.read().decode())
except Exception as e:
    print(0); print(str(e).replace(key, '…'))
PYEOF
}

# Wait until the server answers its health check, up to 2 minutes.
function meilisearch_wait() {
  local project_path="$1" attempt ;
  for attempt in $(seq 1 60) ; do
    [ "$(meilisearch_request "${project_path}" GET /health | head -1)" = 200 ] && return 0 ;
    sleep 2 ;
  done
  echo "The search engine does not answer its health check." ;
  return 1 ;
}

function meilisearch_build() {
  trim_project_name ;
  local base_url runtime line="${LINE:-${MEILISEARCH_DEFAULT_LINE}}" env=development ;
  [ "${PRODUCTION:-no}" = yes ] && env=production ;
  runtime="$(meilisearch_runtime)" ;
  if ! meilisearch_image "${line}" > /dev/null ; then
    echo "Meilisearch ${line} is not a line this builder is proven with: ${MEILISEARCH_LINES}. Nothing was changed." ;
    exit 1 ;
  fi
  if [ "${RUNTIME:-_none_}" != '_none_' ] && [ "${RUNTIME}" != "${runtime}" ] ; then
    echo "--runtime ${RUNTIME} needs a Webship Workspace with the container runtimes (webship/workspace#694): update the workspace, or build on DDEV." ;
    exit 1 ;
  fi
  case " ${MEILISEARCH_RUNTIMES} " in
    *" ${runtime} "*) ;;
    *) echo "Meilisearch builds on DDEV, Docker Compose, Podman and Kubernetes for now (--runtime ddev, docker, podman or kubernetes), not on ${runtime}: that runtime is not proven for it yet. Nothing was changed." ; exit 1 ;;
  esac
  if ! declare -F export_project_db > /dev/null || ! declare -F rt_memory > /dev/null ; then
    echo "The search engine's dumps go through the core's database hook (webship/workspace#937) and its container is capped through the core's runtime layer (webship/workspace#1044): it needs Webship Workspace 1.0.60 or newer. Update the workspace. Nothing was changed." ;
    exit 1 ;
  fi
  if [ ${#PROJECT_NAME} -gt 40 ] || ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] ; then
    echo "The project name ${PROJECT_NAME} must be small letters, digits and dashes (its address and its containers take it). Nothing was changed." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;
  drop_database ;
  rm -rf "${PROJECT_NAME:?}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  ddev config --project-type=generic --webserver-type=generic --docroot="" --project-name=${PROJECT_NAME} \
    --omit-containers=db --auto < /dev/null || exit 1 ;
  meilisearch_write_own "${project_path}" "${line}" "${env}" || { echo "The search engine's settings could not be written." ; exit 1 ; } ;
  if [ "${runtime}" == 'ddev' ] ; then
    meilisearch_write_ddev_config "${project_path}" "${line}" || exit 1 ;
  else
    meilisearch_runtime_config "${line}" || { echo "The search engine's stack could not be written through the runtime layer." ; exit 1 ; } ;
  fi
  meilisearch_memory "${runtime}" || { echo "The search engine's memory limit could not be written through the runtime layer." ; exit 1 ; } ;
  base_url="$(meilisearch_url)" ;

  if [ "${INSTALL}" == 'yes' ] ; then
    echo "Starting the project: Meilisearch ${line} (${env} mode)${runtime:+ on ${runtime}}." ;
    ddev_up start -y < /dev/null || exit 1 ;
    meilisearch_wait "${project_path}" || exit 1 ;
    echo "${doc_name} ${PROJECT_NAME} is served: Meilisearch ${line}, ${env} mode." ;
    echo "Go to ${base_url}   (its master key in ${PROJECT_NAME}/${MEILISEARCH_OWN}/master-key$([ "${env}" = development ] && echo '; the dashboard asks for it'))" ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready: Meilisearch ${line}, ${env} mode, at ${base_url} once started." ;
    if [ "${runtime}" = 'ddev' ] ; then echo "Serve it with: cd ${PROJECT_NAME} && ddev start   (or build with --install)" ;
    else echo "Serve it with Start in its row of the dashboard (or build with --install)" ; fi
  fi
  [ "${LAUNCH}" == 'yes' ] && ddev launch ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

function add_meilisearch_users() {
  echo "  The search engine has keys, not accounts: its master key is in .webship-meilisearch/master-key, and the step pack makes the keys a scenario needs (and deletes them)." ;
}

function cancel_meilisearch_users() {
  echo "  The search engine has keys, not accounts: delete a key with DELETE /keys/<uid> and the master key. Nothing was changed." ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The database hook (webship/workspace#937): the row's Backup and Restore ask these first, on every runtime.
# ---------------------------------------------------------------------------------------------------------------------

function meilisearch_db_extension() {
  echo "${MEILISEARCH_DB_EXTENSION}" ;
}

# Write the search engine's dump to <file>: the server's own dump (POST /dumps, its task waited for), taken out of
# data/dumps/.
function meilisearch_export_db() {
  local file="$1" project_path project answer uid made status ; project_path="$(pwd)" ; project="$(basename "${project_path}")" ;
  answer="$(meilisearch_request "${project_path}" POST /dumps)" ;
  uid="$(echo "${answer}" | tail -1 | python3 -c 'import json,sys; print(json.load(sys.stdin).get("taskUid",""))' 2> /dev/null)" ;
  if [ -z "${uid}" ] ; then
    echo "The search engine of ${project} did not take the dump ($(echo "${answer}" | head -1))." >&2 ;
    return 1 ;
  fi
  for attempt in $(seq 1 150) ; do
    status="$(meilisearch_request "${project_path}" GET "/tasks/${uid}" | tail -1)" ;
    made="$(echo "${status}" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("status",""), (d.get("details") or {}).get("dumpUid") or "")' 2> /dev/null)" ;
    case "${made}" in
      succeeded*) break ;;
      failed*|canceled*) echo "The search engine of ${project} could not make its dump." >&2 ; return 1 ;;
    esac
    sleep 2 ;
  done
  made="${made#succeeded }" ;
  if [ -z "${made}" ] || [ ! -s "${MEILISEARCH_DATA}/dumps/${made}.dump" ] ; then
    echo "The dump of ${project} did not end in ${MEILISEARCH_DATA}/dumps/." >&2 ;
    return 1 ;
  fi
  mv "${MEILISEARCH_DATA}/dumps/${made}.dump" "${file}" || return 1 ;
  echo "The search engine of ${project} (Meilisearch $(cat "${MEILISEARCH_OWN}/line" 2> /dev/null), its own dump) is in ${file}." ;
}

# The version of the server a dump was made by (its metadata.json's dbVersion).
function meilisearch_dump_version() {
  python3 - "$1" <<'PYEOF'
import json, sys, tarfile
try:
    with tarfile.open(sys.argv[1], 'r:gz') as t:
        meta = json.load(t.extractfile(next(m for m in t.getmembers() if m.name.rstrip('/').split('/')[-1] == 'metadata.json')))
    print(meta.get('dbVersion', ''))
except Exception:
    print('')
PYEOF
}

# Put <file> back as the search engine's data: a dump of this line's major version, never newer than the line; the
# server restarted on a fresh database that imports it, the old database kept aside until the import answers.
function meilisearch_import_db() {
  local file="$1" project_path project line made old ; project_path="$(pwd)" ; project="$(basename "${project_path}")" ;
  line="$(cat "${MEILISEARCH_OWN}/line" 2> /dev/null)" ;
  made="$(meilisearch_dump_version "${file}")" ;
  if [ -z "${made}" ] ; then
    echo "${file##*/} is not a dump of the search engine. Nothing was changed." >&2 ;
    return 1 ;
  fi
  if [ "${made%%.*}" != "${line%%.*}" ] ; then
    echo "${file##*/} is a dump of Meilisearch ${made}, another major version than this project's ${line}: it is not imported. Nothing was changed." >&2 ;
    return 1 ;
  fi
  if [ "$(printf '%s\n%s\n' "${made}" "${line}" | sort -V | tail -1)" != "${line}" ] ; then
    echo "${file##*/} is a dump of Meilisearch ${made}, newer than this project's ${line}: a dump only goes from an older line to a newer one. Nothing was changed." >&2 ;
    return 1 ;
  fi
  old="${MEILISEARCH_DATA}/data.ms.before-restore" ;
  ddev stop < /dev/null > /dev/null 2>&1 ;
  rm -rf "${old}" ; [ -d "${MEILISEARCH_DATA}/data.ms" ] && mv "${MEILISEARCH_DATA}/data.ms" "${old}" ;
  cp "${file}" "${MEILISEARCH_DATA}/dumps/restore.dump" || return 1 ;
  ( umask 077 ; printf 'MEILI_IMPORT_DUMP=/var/www/html/%s/dumps/restore.dump\n' "${MEILISEARCH_DATA}" > "${MEILISEARCH_OWN}/import.env" ) ;
  if ddev start -y < /dev/null > /dev/null 2>&1 && meilisearch_wait "${project_path}" > /dev/null ; then
    rm -f "${MEILISEARCH_OWN}/import.env" "${MEILISEARCH_DATA}/dumps/restore.dump" ; rm -rf "${old}" ;
    echo "The search engine of ${project} is now ${file##*/} (a dump of Meilisearch ${made})." ;
    return 0 ;
  fi
  # The import did not answer: the old database back, as it was.
  ddev stop < /dev/null > /dev/null 2>&1 ;
  rm -f "${MEILISEARCH_OWN}/import.env" "${MEILISEARCH_DATA}/dumps/restore.dump" ; rm -rf "${MEILISEARCH_DATA}/data.ms" ;
  [ -d "${old}" ] && mv "${old}" "${MEILISEARCH_DATA}/data.ms" ;
  ddev start -y < /dev/null > /dev/null 2>&1 ;
  echo "${file##*/} did not import. The search engine of ${project} is as it was." >&2 ;
  return 1 ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The step pack in the testing stack
# ---------------------------------------------------------------------------------------------------------------------

# The step pack in the testing stack of a project of this builder: the pack in package.json, its step definitions in
# cucumber.js after webship-js's own, the project's address where the scaffold has its placeholder, the master key
# (from MEILISEARCH_MASTER_KEY, or read at the run from the project's own .webship-meilisearch/master-key, never written
# into cucumber.js), and a first feature. Every part is skipped when it is already done.
function testing_configure_meilisearch() {
  local project_path="$1" address ;
  meilisearch_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Meilisearch: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi
  address="$(cd "${project_path}" && PROJECT_NAME="${PROJECT_NAME:-$(basename "${project_path}")}" meilisearch_url)" ;
  echo "Adding the search engine's step pack (${MEILISEARCH_STEPS_PACKAGE} ${MEILISEARCH_STEPS_VERSION}).";
  python3 - "${project_path}" "${MEILISEARCH_STEPS_PACKAGE}" "${MEILISEARCH_STEPS_VERSION}" "${address}" "${MEILISEARCH_OWN}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, address, own = sys.argv[1:6]

pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    entry = "'node_modules/%s/tests/step-definitions/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + entry + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + entry + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + entry)
    print('  cucumber.js: the step definitions of %s' % pack)

wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if wp and not re.search(r"^\s*meilisearch:\s*\{", src, re.M):
    indent = wp.group(1) + '  '
    lines = ["// The search engine's master key: from the environment, or the project's own file, read at the run (never written here).",
             "meilisearch: {",
             "  masterKey: process.env.MEILISEARCH_MASTER_KEY || (() => { try { return require('fs').readFileSync(require('path').join(__dirname, '%s/master-key'), 'utf8').trim(); } catch (e) { return ''; } })()," % own,
             "},"]
    src = src[:wp.end()] + '\n' + '\n'.join(indent + l for l in lines) + src[wp.end():]
    print('  cucumber.js: the master key, read at the run from %s/master-key' % own)

placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if address and placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the search engine (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF
  local feature="${WORKSPACE_SCRIPTS}/plugins/meilisearch/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" && echo "  tests/features/site.feature: a first feature" ;
  fi
  local books="${WORKSPACE_SCRIPTS}/plugins/meilisearch/books.json" ;
  if [ -f "${books}" ] && [ ! -f "${project_path}/tests/data/books.json" ] ; then
    mkdir -p "${project_path}/tests/data" && cp "${books}" "${project_path}/tests/data/books.json" && echo "  tests/data/books.json: the documents of the first feature (made-up books)" ;
  fi
}
