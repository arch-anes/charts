# AGENTS.md

Instructions for AI coding agents (OpenCode, Claude Code, Copilot, Codex, ...) working in this repository.

## What this repository is

A small catalog of Helm charts. Every directory under `charts/` is an application chart and a **TrueCharts-based chart**: a thin wrapper around the `common` library chart, pulled from `oci://oci.trueforge.org/truecharts` through `dependencies` in `Chart.yaml`.

| Path | Contents |
| --- | --- |
| `charts/<chart>/` | Application charts, flat: there are no `stable`/`incubator` trains and no library chart here. |
| `.woodpecker/release-helm-charts.yml` | CI: packages every chart and publishes it to `oci://ghcr.io/arch-anes/charts` on a push to `main`. |
| `renovate.json` | Renovate: image tags/digests and the `common` dependency. |

Every `Chart.yaml` sets `annotations.org.opencontainers.image.source` to this repository so GHCR links new packages to it.

## Required: load the upstream TrueCharts instructions

The authoritative rules for TrueCharts-based charts live in the upstream [`trueforge-org/truecharts`](https://github.com/trueforge-org/truecharts) repository:

- [`AGENTS.md`](https://github.com/trueforge-org/truecharts/blob/master/AGENTS.md): general rules (golden rules, security, versioning, toolchain, validation, style, commits and PRs).
- [`.github/instructions/`](https://github.com/trueforge-org/truecharts/tree/master/.github/instructions): area-specific rules that add to it.

These files change often, so do not work from memory or from a stale copy. Before authoring or editing a chart, make sure `.truecharts/` is present and current. It is a **gitignored** shallow, sparse clone that contains only the two paths above, not the ~800 upstream charts:

```sh
# first time
git clone --depth 1 --filter=blob:none --sparse \
  https://github.com/trueforge-org/truecharts.git .truecharts
git -C .truecharts sparse-checkout add .github/instructions

# refresh
git -C .truecharts pull --ff-only
```

Then read, before editing:

| You are about to edit | Read first |
| --- | --- |
| any chart (layout, `Chart.yaml`, metadata) | [`.truecharts/AGENTS.md`](.truecharts/AGENTS.md), [charts.instructions.md](.truecharts/.github/instructions/charts.instructions.md) |
| `charts/<chart>/values.yaml` | the two above plus [charts-values.instructions.md](.truecharts/.github/instructions/charts-values.instructions.md) |
| `charts/<chart>/templates/**` | the two above plus [charts-templates.instructions.md](.truecharts/.github/instructions/charts-templates.instructions.md) |

The `common-library-*.instructions.md` files cover the sources of the `common` chart, which this repository does not vendor. Read them only to look up how a `common` value, dependency or credential is meant to be used. `helm-release-schema.instructions.md` does not apply here.

### Adapting the upstream rules to this repository

The upstream instructions describe the layout and tooling of the `truecharts` repository itself. Translate them as follows, and treat this file as authoritative where the two disagree:

- `charts/<train>/<chart>/` (e.g. `charts/stable/<chart>/`, `charts/incubator/<chart>/`) maps to `charts/<chart>/`. There are no trains and no incubator-to-stable promotion.
- Upstream tooling is not available and must not be copied in: `.github/scripts/tc-lint.sh`, `.github/scripts/embed_common_schema.sh`, `run_common_tests.sh`, `forgetool` and the install tests. Validate with Helm instead.
- Helm 4.3.3+ rejects external `$ref`s in `values.schema.json`, so do not commit a URL or file schema reference. The release workflow generates `values.schema.json` from the pulled `common` chart before packaging. For local validation, generate it the same way and remove it afterwards.
- Unlike upstream, `Chart.lock` is committed here. Refresh it with `helm dependency build` only when a dependency changes, and never commit the pulled `charts/<chart>/charts/` directory or `*.tgz` files.
- The upstream golden rules and security rules still apply: minimal changes, a SemVer `version` bump in `Chart.yaml` per chart change, no secrets, digest-pinned images, no `lookup` or `randAlphaNum`, and KISS values (no custom switching logic). Do not restructure or mass-refactor existing charts just to match upstream; keep changes scoped to the task.

## Validation

Install the latest Helm if it is missing (see the upstream toolchain rules), then from the repository root:

```sh
helm dependency build charts/<chart>
tar -xOzf charts/<chart>/charts/common-*.tgz common/values.schema.json > charts/<chart>/values.schema.json
helm lint --strict charts/<chart>
helm template test charts/<chart> >/dev/null
rm -f charts/<chart>/values.schema.json
```

Afterwards remove the pulled dependencies with `rm -rf charts/<chart>/charts` and restore the lock with `git checkout -- charts/<chart>/Chart.lock` when your change did not alter dependencies. Report in your summary which checks you ran, or why you could not run them.
