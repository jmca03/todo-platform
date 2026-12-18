# Todo Platform

> A todo app that is not so simple.

Todo Platform is a todo application project. The repository currently includes supporting infrastructure for running project workflows with a self-hosted GitHub Actions runner. The runner is intended to register for one job, run it, and then unregister; deployment and local workflow instructions are still being developed.

## Directories

- `infrastructure/` — infrastructure configuration and documentation for project tooling. For more information, open [`infrastructure/README.md`](infrastructure/README.md).
  - `infrastructure/github-runner/` — Docker setup and environment template for the self-hosted GitHub Actions runner. For setup details, configuration, and security notes, open [`infrastructure/github-runner/README.md`](infrastructure/github-runner/README.md).

## Root files

- `docker-compose.yaml` — defines the GitHub runner service and its Docker mounts.
- `CHANGELOGS.md` — project change history.
- `LICENSE.md` — the project license.