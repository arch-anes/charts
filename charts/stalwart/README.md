# stalwart

A [Stalwart Mail Server](https://stalw.art/) chart built on the TrueForge
`common` library.

The chart runs Stalwart as a StatefulSet and renders all supporting objects
(Service, PVC, ConfigMap, Secret, probes, ingress and optional webmail clients)
through the `common` library. Only the features that `common` cannot express
directly have small chart templates: Traefik TCP routing, the Grafana dashboard
ConfigMap and the optional basic-auth ServiceMonitor.

## Configuration

- `image` and `imageCli` select the Stalwart server and CLI images.
- `stalwart.baseConfig` is rendered to `/etc/stalwart/config.json`.
- `stalwart.runtimeConfig` is rendered as NDJSON and applied after install and
  upgrade by the `workload.apply-config` Job. Entries support Helm `tpl` and the
  Job runs `envsubst`, so environment variables can be supplied with
  `workload.apply-config.podSpec.initContainers.wait-for-stalwart.env` and
  `workload.apply-config.podSpec.containers.apply-config.env` without storing
  secrets in values.
- `service.main.ports` exposes SMTP, submission, IMAP, POP3, Sieve, HTTP and
  HTTPS.
- `persistence.data` stores `/var/lib/stalwart`; `persistence.config` mounts the
  rendered configuration.
- `ingress.main` exposes HTTP endpoints. `ingressRouteTCP` creates Traefik
  `IngressRouteTCP` routes and per-route `ServersTransportTCP` objects when a
  route is enabled (requires Traefik >= v3.5.2 CRDs).
- Optional webmail clients are deployed with `workload.twake.enabled`,
  `workload.rootfr.enabled` and `workload.bulwarklite.enabled`. The matching
  Services, ConfigMaps and the Root-FR Secret are enabled automatically; enable
  the matching `ingress.<name>` and mark one enabled ingress `primary: true`
  when `ingress.main` is disabled.
- The chart runs in recovery mode by default (`STALWART_RECOVERY_MODE=1`) so the
  management API on port 8080 is available for the runtime-config Job.

## Credentials

The chart ships visible placeholders. Replace them before the first start:

- `secret.env.data.FALLBACK_ADMIN_SECRET` (`PLACEHOLDERFALLBACKADMINSECRET`) is
  used by the recovery administrator and the runtime-config Job.
- `secret.env.data.METRICS_SECRET` (`PLACEHOLDERMETRICSSECRET`) and
  `METRICS_USERNAME` are used by the ServiceMonitor when enabled.
- `secret.rootfr.data.session_secret` (`PLACEHOLDERROOTFRSESSIONSECRET`) is used
  when the Root-FR webmail client is enabled.

## Probes

Stalwart 1.x rejects loopback `X-Forwarded-For` values. The liveness, readiness
and startup probes send `192.0.2.1` so they are accepted and do not log
`http.x-forwarded-missing`.

## Migrating from the wrenix-based chart

Version 4.0.0 restores the TrueCharts `common` library based chart. The main
value mappings are:

| Previous value | New value |
| --- | --- |
| `image`, `runtimeConfigJob.image` | `image`, `imageCli` |
| `service.ports.*` | `service.main.ports.*` |
| `env`, `envFrom` | `workload.main.podSpec.containers.main.env` / `envFrom` |
| `config` | `stalwart.baseConfig` |
| `runtimeConfig` | `stalwart.runtimeConfig` |
| `secrets.env` | `secret.env.data` |
| `persistence` | `persistence.data` |
| `traefik` | `ingressRouteTCP` |
| `prometheus.servicemonitor` | `prometheus.servicemonitor` (same key) |
| `grafana.dashboards` | `grafana.dashboards` (same key) |
| `extraManifests` | `extraTpl` |
| `certificate.certmanager` / `certificate.secretName` | `certificate.cert` / `persistence.certificate` |
| `webclients.twake` / `rootfr` / `bulwarkLite` | `workload.twake` / `workload.rootfr` / `workload.bulwarklite` |
