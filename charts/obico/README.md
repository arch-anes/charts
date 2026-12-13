# obico

Self-hosted [Obico](https://www.obico.io/) server for AI-powered 3D printer
monitoring (OctoPrint/Klipper), built on the TrueForge `common` library.

The chart deploys the same services as Obico's
[`docker-compose.yml`](https://github.com/TheSpaghettiDetective/obico-server/blob/release/docker-compose.yml):

| Component | Image | Purpose |
| --- | --- | --- |
| web | `ghcr.io/thespaghettidetective/obico-web` | Django API, web UI and websockets (Daphne) |
| tasks | `ghcr.io/thespaghettidetective/obico-web` | Celery worker and beat scheduler, same pod as web |
| ml | CPU, CUDA or Intel OpenVINO image | AI print-failure detection |
| postgresql | common dependency | Obico database |
| valkey | common dependency | Celery broker, Django Channels and cache |

Unlike the Compose stack, which builds the images from source, this chart
consumes prebuilt images published by the upstream `build-images.yaml`
workflow. Images are pinned by digest.

## Installing

```bash
helm repo add arch-anes https://arch-anes.github.io/charts
helm repo update
helm install obico arch-anes/obico
```

Or from a checkout of this repository:

```bash
helm dependency build charts/obico
helm install obico charts/obico
```

## Credentials

The chart ships visible placeholders. Replace them before the first start:

- `secret.obico.data.DJANGO_SECRET_KEY` defaults to `PLACEHOLDERDJANGOSECRETKEY`.
- `dependencies.postgresql.depconfig.password` and
  `dependencies.valkey.depconfig.password` default to `PLACEHOLDERPASSWORD`.

Changing the dependency passwords after the first start does not change the
passwords already stored in PostgreSQL or Valkey.

PostgreSQL uses the `common` default, which requires the CloudNativePG
operator. Set `dependencies.postgresql.mode: standalone` to deploy a plain
PostgreSQL server instead.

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

- `data` (1 GiB) — Celery beat schedule.
- `media` (10 GiB) — generated static assets and user media. It is mounted at
  `/app/static_build`, which contains both Django's `STATIC_ROOT` and
  `MEDIA_ROOT` (`/app/static_build/media`).
- `valkey-data` (1 GiB) — broker data.
- PostgreSQL data is managed by CloudNativePG in the default operator mode.

Use `persistence.<volume>.existingClaim` to mount a volume you provisioned
yourself, or `storageClass` to override the cluster default.

## Accelerated inference

The ML API runs on the CPU image by default. To use an accelerator, override
`mlImage`; the chart does not request accelerator resources for you.

### NVIDIA CUDA

```yaml
mlImage:
  repository: ghcr.io/thespaghettidetective/obico-ml-api-gpu
  tag: "2026.12.5@sha256:ac7a583d46a652b4d9a377d8abf2c32dec6d4a630b43a0bb07642f525ed41505"
workload:
  ml:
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

This requires the NVIDIA device plugin. The CUDA image is amd64-only.

### Intel OpenVINO

```yaml
mlImage:
  repository: ghcr.io/thespaghettidetective/obico-ml-api-intel
  tag: "sha-933a685@sha256:50fb79277847dfae58a30be3823107aee77790859f0aa3a227ab515b07245644"
workload:
  ml:
    podSpec:
      containers:
        ml:
          env:
            ML_API_GPU_PROVIDER: OpenVINOExecutionProvider
            ML_API_OPENVINO_DEVICE: GPU
          resources:
            limits:
              gpu.intel.com/i915: 1
podOptions:
  nodeSelector:
    kubernetes.io/arch: amd64
```

This requires an Intel GPU device plugin and a supported Intel kernel driver.
The resource name depends on the plugin (`gpu.intel.com/i915` or
`gpu.intel.com/xe`). The OpenVINO image falls back to its CPU provider when GPU
initialization fails.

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
| `obico.siteUsesHttps` | `false` | Site is served over HTTPS |
| `obico.csrfTrustedOrigins` | `[]` | CSRF trusted origins |
| `obico.accountAllowSignUp` | `false` | Allow public sign-ups |
| `mlApi.enabled` | `true` | Deploy the bundled ML API |
| `mlApi.externalHost` | `""` | External ML API URL when disabled |
| `persistence.data.size` | `1Gi` | Celery beat volume |
| `persistence.media.size` | `10Gi` | Static assets and media volume |

Add any other non-default environment variable under `configmap.obico.data`
(secret values under `secret.obico.data`); every web-image container loads both
with `envFrom`. ML-specific variables go under
`workload.ml.podSpec.containers.ml.env`.

Optional Compose integrations (SMTP, Twilio, Slack, Telegram, Sentry,
Pushover, LLM/VLM) are intentionally not mirrored as values; add only the
environment variables you actually use.
