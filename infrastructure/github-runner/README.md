# GitHub Actions Runner

## Introduction

This directory contains the project-specific setup for a self-hosted GitHub Actions runner. Unlike a GitHub-hosted runner, a self-hosted runner executes workflow jobs in an environment we provide. This gives the project a path to run deployment jobs from GitHub Actions on our own infrastructure.

The runner is packaged as a Docker image based on [`myoung34/github-runner`](https://github.com/myoung34/docker-github-actions-runner). The intended configuration is repository-scoped and ephemeral: it registers with GitHub, accepts one job, then unregisters and exits. This keeps a runner available only for the job it needs to perform.

## How this fits this project

The intended use is to let a GitHub Actions workflow target a self-hosted runner for project deployment tasks. GitHub Actions remains responsible for defining and triggering the workflow; the runner supplies the execution environment for the job.

There are two intended ways to use this setup:

1. **Deployment through GitHub Actions** — a workflow in GitHub can send a deployment job to the self-hosted runner. The exact workflow, hosting environment, and deployment procedure are **TBA**.
2. **Local experimentation** — run a workflow locally to check or experiment with Actions behavior without triggering or changing the project's GitHub-hosted workflows or deployments. The local execution tool and safe-use steps are **TBA**.

Local runs should be treated as a separate development workflow, not as a deployment. Until the local instructions are documented, do not assume that running a workflow locally is isolated from external services or side effects: workflows may still access configured credentials, networks, or deployment targets.

## GitHub-hosted and self-hosted runners

Both runner types execute jobs defined by GitHub Actions workflows. The difference is who provides and maintains the machine that runs each job:

| | GitHub-hosted runner | Self-hosted runner in this project |
| --- | --- | --- |
| Infrastructure | GitHub provisions and maintains the job environment. | We provide and operate the runner container and its Docker host. |
| Environment | Uses GitHub's supported runner images and their preinstalled software. | Can be customized for project-specific tools, network access, and deployment needs. |
| Operations and security | GitHub manages the runner infrastructure. | We are responsible for updates, credentials, access controls, isolation, and maintenance. |
| Workflow selection | Usually selected with labels such as `ubuntu-latest`. | Selected with `runs-on: [self-hosted, linux, local-docker]` (or the configured labels). |

GitHub still schedules and reports the workflow in both cases; only the execution environment changes. A self-hosted runner is not automatically safer or more isolated. In this setup the runner is intended to be ephemeral and handle one job, but the host and any mounted resources remain under our responsibility.

## What is in this directory

- `Dockerfile` — starts from `myoung34/github-runner` and documents the intended runner settings, including a repository scope, runner labels, one-job lifetime, and work directory.
- `.env.example` — lists the runtime values expected by the current example configuration: `REPO_URL` and `ACCESS_TOKEN`.

The root `docker-compose.yaml` contains a Compose service for the runner; there is no example workflow or complete deployment runbook yet. The precise deployment and local setup steps are therefore **TBA**.

## Configuration and credentials

The example environment file is a template, not a credential store. Supply the actual repository URL and a GitHub Personal Access Token at runtime when the runner is started; do not bake credentials into the image or commit them to the repository. Use a token with only the permissions needed to register the runner, and follow the project's approved secret-management process.

### Environment variables

| Variable | Required? | Purpose and current configuration |
| --- | --- | --- |
| `REPO_URL` | Yes for repository scope | URL of the GitHub repository to which the runner registers. The current `RUNNER_SCOPE` is `repo`, so this should identify the target repository. |
| `ACCESS_TOKEN` | Yes | GitHub Personal Access Token used at startup to request a short-lived runner registration token. Pass it at runtime and keep it secret. |
| `RUNNER_NAME_PREFIX` | No | Prefix for the runner name shown in GitHub's runner settings. The Dockerfile intends `local-docker` as the default. |
| `RUNNER_SCOPE` | No | Registration scope: `repo` for one repository, `org` for an organization, or `ent` for an enterprise. The current intended value is `repo`. Organization and enterprise scopes require their corresponding `ORG_NAME` or `ENTERPRISE_NAME` setting; those are not currently listed in `.env.example`. |
| `LABELS` | No | Comma-separated labels that workflows can use with `runs-on` to select this runner. The Dockerfile intends `self-hosted,linux,local-docker`; GitHub also supplies platform labels. |
| `EPHEMERAL` | No | When `true`, the runner handles one job, unregisters, and exits. This is the intended configuration. |
| `RUNNER_WORKDIR` | No | Directory used for the runner's work area and checked-out repositories. The Dockerfile intends `/tmp/gh-runner-work`. |
| `DISABLE_AUTO_UPDATE` | No | When `true`, prevents the runner from updating its runner binary in place at startup. The Dockerfile intends this to be enabled; ensure runner updates are handled through the image lifecycle. |
| `START_DOCKER_SERVICE` | No | Starts the image's internal Docker daemon (`dockerd`) when set to `true`. It is not enabled by default; see [Docker access for workflow jobs](#docker-access-for-workflow-jobs). |
| `GITHUB_WORKSPACE` | No — set by GitHub Actions | Job-provided path to the checked-out repository, under the runner work directory. Do not configure this as a container environment variable. If sibling containers access the workspace through the Docker socket, the corresponding work-directory path must also be mounted for the host daemon. |

The runner defaults above reflect the Dockerfile's documented intent. `START_DOCKER_SERVICE` is an option provided by the base image. Check the base image's configuration and GitHub runner settings before relying on any defaults; values and registration requirements may change as this setup is completed.

## Docker access for workflow jobs

Having the Docker CLI available in a job does not mean a Docker daemon is running. The runner image can start its own internal daemon, but that service is disabled by default. Another common arrangement is Docker-outside-of-Docker, where the runner uses the host daemon through `/var/run/docker.sock`. The checked-in `docker-compose.yaml` currently uses Docker-outside-of-Docker. To use the internal daemon instead, enable it in `.env` and remove the host socket mount from the Compose service; the example below shows that alternative configuration and does not change the checked-in Compose file.

To enable the internal daemon, add this setting to `infrastructure/github-runner/.env`:

```dotenv
START_DOCKER_SERVICE=true
```

**Security warning:** Do not enable `START_DOCKER_SERVICE=true` while `/var/run/docker.sock` is mounted. Both target the same socket path and can conflict with or affect the host daemon. With standard Docker, running an internal `dockerd` requires `privileged: true`; this grants the container broad root-level access to the host kernel and devices. Restrict this configuration to trusted private repositories, or use a rootless/Sysbox runtime when stronger isolation is needed.

The root `docker-compose.yaml` service for this mode is:

```yaml
services:
  github-runner:
    # Shorthand for:
    # build:
    #   context: ./infrastructure/github-runner
    #   dockerfile: Dockerfile
    build: ./infrastructure/github-runner
    container_name: github-runner
    restart: unless-stopped
    privileged: true # Near-host-root access; only for inner dockerd and trusted repos
    env_file:
      - ./infrastructure/github-runner/.env # env_file is relative to docker-compose.yaml
    volumes:
      - /tmp/gh-runner-work:/tmp/gh-runner-work
```

The `/var/run/docker.sock` host mount is intentionally absent from this example. Docker images and build layers stored by the internal daemon are not persisted across container removal/recreation unless `/var/lib/docker` is also mounted to persistent storage.

**Privilege note:** The Compose example sets `privileged: true` unconditionally to support standard internal `dockerd`. Therefore, the container still has broad host access even when `START_DOCKER_SERVICE` is unset or `false`. If Docker is not needed, remove that privilege; do not assume disabling the daemon also removes the container's elevated access. Mounting the host Docker socket instead is a separate, powerful access path and should also be restricted.

### Why the internal daemon is off by default

- Most jobs that only check out code, lint, type-check, or run unit tests do not need Docker, so leaving `dockerd` off keeps startup lighter and faster.
- Many self-hosted configurations use the host socket instead. Starting an internal daemon alongside that mount can conflict with the host daemon's socket.
- The image leaves its internal daemon off unless requested. Starting it with standard Docker requires `privileged: true` in this setup; the example above enables that privilege for internal-daemon mode. Do not add it to the service when Docker-in-Docker is not needed.
- The internal daemon starts in the background. An early Docker command can run before it is ready, and its image/build cache is lost when the container is removed or recreated unless `/var/lib/docker` is persisted.

## Running and operating the runner

**Deployment runbook: TBA.** This section will be completed when the runner's host, image build/run procedure, secret delivery, workflow labels, and deployment workflow are defined. No production deployment command is provided yet.

## Running workflows locally

### Getting started

1. Go to the runner directory: `cd infrastructure/github-runner`.
2. Copy the environment template: `cp .env.example .env`.
3. **TBA** — complete the local setup and run a workflow.

**Local workflow instructions: TBA.** The local tool, prerequisites, commands, and safe test workflow have not yet been selected or documented. When adding those instructions, distinguish local-only checks from jobs that can publish artifacts, access production credentials, or deploy services.

## Related files

- [`Dockerfile`](./Dockerfile)
- [`.env.example`](./.env.example)