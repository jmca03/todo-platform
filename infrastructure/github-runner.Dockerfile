FROM myoung34/github-runner:latest

# --- Environment Variables ---
# --- Required (pass at runtime via --env-file or -e; do not bake into ENV) ---
# REPO_URL - The Github URL
# ACCESS_TOKEN - A GitHub Personal Access Token (PAT) used at startup to request a short-lived registration token

# --- Optional (defaults baked into the image; override at runtime if needed) ---
# Sets the prefix for the runner shown in Github (Settings -> Actions -> Runners) (e.g. local-docker-a12bc)
ENV RUNNER_NAME_PREFIX = 'local-docker'
# Defines what level in Github runner register against
# Allowed options:
#   repo - a single repository (requires REPO_URL)
#   org - an entire GitHub Organization (requires ORG_NAME)
#   ent - a GitHub enterprise account (requires ENTERPRISE_NAME)
ENV RUNNER_SCOPE = 'repo'
# Assigns comma-separated tags that workflows use to choose where a job runs
# (GitHub automatically attaches self-hosted, OS, and architecture labels)
ENV LABELS = 'self-hosted,linux,local-docker'
# Registers the runner to handle one job only.
# Once job finishes, it unregisters itself from GitHub and the container exits.
ENV EPHEMERAL = 'true'
# Sets the runner's _work directory, where repositories are checked out and temporary job files live.
# Serves as the base path for GITHUB_WORKSPACE (see note below).
ENV RUNNER_WORKDIR = '/tmp/gh-runner-work'
# Stops the runner from trying to download and update its own actions/runner binary in place at startup
ENV DISABLE_AUTO_UPDATE = 'true'

# --- Auto-set by GitHub Actions (do not declare as ENV) ---
# GITHUB_WORKSPACE - Built-in job variable pointing to the checked-out repository path:
#   <RUNNER_WORKDIR>/<repo-name>/<repo-name>
#   e.g. /tmp/gh-runner-work/todo-platform/todo-platform
#   When launching sibling containers via /var/run/docker.sock with -v "$GITHUB_WORKSPACE:/app",
#   mount -v /tmp/gh-runner-work:/tmp/gh-runner-work so the host daemon sees the same path.