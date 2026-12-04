#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, and its project on the container runtime.')
parser.add_argument('--runtime',
                    dest='RUNTIME',
                    default="_none_",
                    choices=['ddev', 'docker', 'podman', 'kubernetes'],
                    help='The container runtime to build on: ddev (the default, or container.runtime of settings.yml), docker (Docker Compose), podman or kubernetes.')
parser.add_argument('--line',
                    dest='LINE',
                    default="1.59.0",
                    choices=['1.59.0', '1.55.1'],
                    help='The line of Meilisearch: 1.59.0, the latest, or 1.55.1, about a month older. [default %(default)s]')
parser.add_argument('--production',
                    action='store_true',
                    default=False,
                    help="Run in production mode: no dashboard, as a public site should run. [default: development mode, its dashboard served]")
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help="Start the search engine and check that it answers its health check.")
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open its address in a browser when it is ready (the dashboard, in development mode).')
ARGEOF
