# Changelog

## 3.0.0

- Sync with the wrenix-helm-charts `stalwart-mail` chart 3.1.3:
  - Drop the bundled NATS dependency and the `nats.*` values. The chart no
    longer supports the NATS coordinator setup.
  - Remove `ordinals.start: 1` from the StatefulSet, so pods are numbered from
    zero again. Existing releases may need to be recreated.

## 2.4.1

- Send a non-loopback `X-Forwarded-For` value from the liveness, readiness and
  startup probes so Stalwart 1.x accepts them and stops logging
  `http.x-forwarded-missing`.

## 2.3.0

- Base the chart on the wrenix-helm-charts `stalwart-mail` chart.
- Add declarative runtime configuration through the post-install/post-upgrade
  `stalwart-cli apply` Job.
- Use a `ServersTransportTCP` for Traefik PROXY protocol, as the inline
  `proxyProtocol` field is deprecated since Traefik v3.5.2.
- Default the HTTP service port to 8080, matching Stalwart's
  recovery/bootstrap listener.
- Run Stalwart as UID/GID 2000 with `fsGroup: 2000` by default so persistent
  volumes are writable.
