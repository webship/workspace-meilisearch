# Stand-ins for the commands the Meilisearch plugin's functions run, for its tests: ddev and the core's helpers, each
# call written to $LOG. Nothing here reaches a container or the network (the tests stand in for meilisearch_request).
#   FAIL   start: the server does not start again after a restore

trim_project_name() { :; }
drop_database() { echo "drop_database" >> "${LOG}" ; }
ddev_up() { ddev "$@" ; }
export_project_db() { echo "export_project_db $*" >> "${LOG}" ; }
# The core's memory limits (rt_memory, core 1.0.60, webship/workspace#1044): the call recorded.
rt_memory() { echo "rt_memory $*" >> "${LOG}" ; }

ddev() {
  echo "ddev $*" >> "${LOG}" ;
  [ "$1" = start ] && [ "${FAIL:-}" = start ] && return 1 ;
  return 0 ;
}
