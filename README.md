# charts

Helm charts for the arch-anes stack, published as OCI artifacts in GitHub
Container Registry.

## Install

```sh
helm install my-release oci://ghcr.io/arch-anes/charts/<chart> --version <version>
```

Omit `--version` to install the newest semver version. Inspect a chart before
installing it:

```sh
helm show chart oci://ghcr.io/arch-anes/charts/opencode
helm show values oci://ghcr.io/arch-anes/charts/opencode
```

To download a package instead:

```sh
helm pull oci://ghcr.io/arch-anes/charts/opencode --version 2.6.0
```
