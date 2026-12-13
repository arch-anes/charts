# obico

Self-hosted [Obico](https://www.obico.io/) server for AI-powered 3D printer
monitoring (OctoPrint/Klipper), built on the TrueForge `common` library.

The chart deploys the same services as Obico's
[`docker-compose.yml`](https://github.com/TheSpaghettiDetective/obico-server/blob/release/docker-compose.yml):

| Component | Image | Purpose |
| --- | --- | --- |
| web | `ghcr.io/thespaghettidetective/obico-web` | Django API, web UI and websockets (Daphne) |
| tasks | `ghcr.io/thespaghettidetective/obico-web` | Celery worker and beat scheduler, same pod as web |
| ml | `ghcr.io/thespaghettidetective/obico-ml-api-cpu` (or `-gpu`) | AI print-failure detection |
| postgresql | common dependency | Obico database |
| valkey | common dependency | Celery broker, Django Channels and cache |

Unlike the Compose stack, which builds the images from source, this chart
consumes the prebuilt images published by the upstream `build-images.yaml`
workflow. The default tag is the chart's `appVersion`.

## Installing

```bash
helm repo add arch-anes https://arch-anes.github.io/charts
helm repo update
helm install obico arch-anes/obico
```

Or from a checkout of this repository:

```bash
helm dependency update charts/obico
helm install obico charts/obico
```

## Generated credentials

The chart reuses the live Secrets on `helm install`/`upgrade`, so the Django
key and the PostgreSQL/Valkey passwords stay stable across upgrades. Render-only
paths (`helm template`, `--dry-run`, `helm diff`, ArgoCD) cannot read the
cluster and generate new values on every render. For GitOps, set them
explicitly:

```yaml
obico:
  secretKey: "your-long-random-string"
dependencies:
  postgresql:
    depconfig:
      password: "your-postgres-password"
  valkey:
    depconfig:
      password: "your-valkey-password"
```

The PostgreSQL volume is retained on uninstall, but its credential Secret is
not. Set explicit dependency passwords before reinstalling over retained data,
otherwise the new credentials will not match the existing database.

The Compose entrypoint also runs `python manage.py resign_media_urls
--once-per-key`. This chart omits it because the command writes its marker file
next to the application code (`/app/.media_urls_signed_with`), which is
read-only here. If you rotate `DJANGO_SECRET_KEY` after media has been stored,
run that command in a pod with a writable `/app` so previously stored media
URLs keep working.

## Exposing the web UI

```yaml
ingress:
  main:
    enabled: true
    ingressClassName: nginx
    hosts:
      - host: obico.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: obico-tls
        hosts:
          - obico.example.com
obico:
  siteUsesHttps: true
  csrfTrustedOrigins:
    - https://obico.example.com
```

Set `obico.siteUsesHttps` when the site is served over HTTPS, otherwise Django
rejects HTTPS form posts (login, signup, admin). `CSRF_TRUSTED_ORIGINS` is only
set when `obico.csrfTrustedOrigins` is non-empty.

## Persistence

Four ReadWriteOnce volumes are used:

* `data` (1 GiB) — Celery beat schedule.
* `media` (10 GiB) — generated static assets and user media. It is mounted at
  `/app/static_build`, which contains both Django's `STATIC_ROOT` and
  `MEDIA_ROOT` (`/app/static_build/media`).
* `postgresql-data` (10 GiB) — database; retained on uninstall.
* `valkey-data` (1 GiB) — broker data.

Use `persistence.<volume>.existingClaim` to mount a volume you provisioned
yourself, or `storageClass` to override the cluster default. The PostgreSQL and
Valkey volumes are configured under `dependencies.postgresql.persistence` and
`dependencies.valkey.persistence`.

## GPU inference

The ML API runs on the CPU by default. To use the CUDA image:

```yaml
mlApi:
  gpu: true
workload:
  mlgpu:
    podSpec:
      containers:
        ml:
          resources:
            limits:
              nvidia.com/gpu: 1
podOptions:
  nodeSelector:
    kubernetes.io/arch: amd64
    nvidia.com/gpu.present: "true"
```

The chart only selects the CUDA image; it does not request a GPU for you.
This requires the NVIDIA device plugin. The GPU image is amd64-only.

To disable the bundled ML API entirely, set `mlApi.enabled: false` and point
`mlApi.externalHost` at another instance. Obico still calls the ML API for
printers that have detection enabled, so also turn detection off on those
printers if no external instance is available.

## Scaling

The web pod runs one replica. Multiple web replicas require a ReadWriteMany
media volume; the Celery worker also assumes a single beat scheduler.

## Key values

| Key | Default | Description |
| --- | --- | --- |
| `obico.secretKey` | `""` | Stable Django `SECRET_KEY` |
| `obico.siteUsesHttps` | `false` | Site is served over HTTPS |
| `obico.csrfTrustedOrigins` | `[]` | CSRF trusted origins |
| `obico.accountAllowSignUp` | `false` | Allow public sign-ups |
| `mlApi.enabled` | `true` | Deploy the bundled ML API |
| `mlApi.gpu` | `false` | Use the CUDA ML image |
| `mlApi.externalHost` | `""` | External ML API URL when disabled |
| `persistence.data.size` | `1Gi` | Celery beat volume |
| `persistence.media.size` | `10Gi` | Static assets and media volume |

Add any other non-default environment variable under `configmap.obico.data`
(secret values under `secret.obico.data`); every web-image container loads both
with `envFrom`. ML-specific variables go under
`workload.ml.podSpec.containers.ml.env` (CPU) or
`workload.mlgpu.podSpec.containers.ml.env` (GPU).

Optional Compose integrations (SMTP, Twilio, Slack, Telegram, Sentry,
Pushover, LLM/VLM) are intentionally not mirrored as values; add only the
environment variables you actually use.
