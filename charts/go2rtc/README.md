# go2rtc

A [go2rtc](https://github.com/AlexxIT/go2rtc) chart based on the trueforge
`common` library.

The `go2rtc.yaml` is set directly in `configmap.go2rtc.data` and mounted at
`/config/go2rtc.yaml`. Devices, streams, auth, and device-plugin resources
belong to the consuming chart. The go2rtc chart does not model cameras or
device topology.

## Generated objects

| Object | Name | What it contains |
| --- | --- | --- |
| ConfigMap | `<fullname>-go2rtc` | The `go2rtc.yaml` entry from values |
| Service | `<fullname>` | HTTP `1984`, RTSP `8554` |
| Deployment | `<fullname>` | One go2rtc container with the config mounted |
| Ingress | `<fullname>` | Only when `ingress.main.enabled` is true |

`<fullname>` is the common library's release name. The Deployment is rendered
by the common loader. The chart does not set a strategy or container
resources; override them in the consuming values if needed.

There are no custom templates or helpers; `templates/common.yaml` only calls
the common loader.

## Configuration

The default `go2rtc.yaml` is in `values.yaml`:

```yaml
configmap:
  go2rtc:
    enabled: true
    data:
      go2rtc.yaml: |
        api:
          listen: ":1984"
        log:
          level: info
        rtsp:
          listen: ":8554"
        streams: {}
        webrtc:
          listen: ":8555"
```

The consumer replaces the `go2rtc.yaml` key with the complete configuration
when adding streams and device resources:

```yaml
configmap:
  go2rtc:
    data:
      go2rtc.yaml: |
        api:
          listen: ":1984"
        log:
          level: info
        rtsp:
          listen: ":8554"
        webrtc:
          listen: ":8555"
        streams:
          printer:
            - v4l2:device?video=/dev/video0&input_format=mjpeg&video_size=1920x1080&framerate=30
          workshop:
            - v4l2:device?video=/dev/video2&input_format=mjpeg&video_size=1280x720&framerate=15

workload:
  main:
    podSpec:
      containers:
        main:
          resources:
            limits:
              akri.sh/akri-udev-aaaa: "1"
              akri.sh/akri-udev-bbbb: "1"
```

The ConfigMap data is a map, so the `go2rtc.yaml` key is replaced as a whole.
Include the listeners in the replacement config.

The device-plugin resources are ordinary extended resources in the consuming
chart's values. The scheduler pins the pod to a node that exposes all of them.
A single go2rtc instance can serve multiple devices. If the devices are on
different hosts, deploy separate releases of this chart with each host's
devices and streams. There is no host mapping inside the chart.

If the device node is not readable by these GIDs, adjust `supplementalGroups`
or the container security context in the consuming values.

## Security context

The chart adds the common host device groups for video, render, and input
devices:

```yaml
securityContext:
  pod:
    supplementalGroups:
      - 44
      - 46
      - 109
      - 110
      - 993
```

The common library provides the container defaults: non-root, read-only root
filesystem, no privilege escalation, and all capabilities dropped. Override
`securityContext.pod.supplementalGroups` if the host uses different GIDs.

## Authentication

go2rtc's Basic auth is configured in `go2rtc.yaml`. Use its `${NAME}`
substitution and set the values from a Secret in the common env values:

```yaml
configmap:
  go2rtc:
    data:
      go2rtc.yaml: |
        api:
          listen: ":1984"
          username: ${GO2RTC_API_USER}
          password: ${GO2RTC_API_PASSWORD}
        rtsp:
          listen: ":8554"
          username: ${GO2RTC_RTSP_USER}
          password: ${GO2RTC_RTSP_PASSWORD}
        streams: {}

workload:
  main:
    podSpec:
      containers:
        main:
          env:
            GO2RTC_API_USER:
              secretKeyRef:
                name: go2rtc-auth
                key: api-username
                expandObjectName: false
            GO2RTC_API_PASSWORD:
              secretKeyRef:
                name: go2rtc-auth
                key: api-password
                expandObjectName: false
            GO2RTC_RTSP_USER:
              secretKeyRef:
                name: go2rtc-auth
                key: rtsp-username
                expandObjectName: false
            GO2RTC_RTSP_PASSWORD:
              secretKeyRef:
                name: go2rtc-auth
                key: rtsp-password
                expandObjectName: false
```

`api.local_auth: true` also enforces API auth for localhost requests. The
chart's probes are TCP, so they do not need credentials.

## Ports

- `1984/tcp` — HTTP API and WebUI
- `8554/tcp` — RTSP
- `8555/tcp,udp` — WebRTC media; not exposed by the Service by default

## Ingress

The default ingress is disabled. Enable it in the consumer's values:

```yaml
ingress:
  main:
    enabled: true
    hosts:
      - host: go2rtc.example.com
        paths:
          - path: /
```

The generated configuration is mounted read-only. Change the consuming values
and upgrade the release; the WebUI configuration editor cannot persist changes.
