{{/*
  The bundled TrueCharts common 32.9.0 library does not render
  securityContext.appArmorProfile or securityContext.procMount, but rootless
  Podman needs both inside this pod:

  - containerd's default AppArmor profile contains `deny mount,`, which blocks
    the mounts Podman needs in its nested user namespace.
  - containerd masks parts of /proc. The kernel refuses to mount a fresh procfs
    in a nested user namespace when the outer procfs is masked, so Podman
    cannot start containers. procMount: Unmasked requires hostUsers: false,
    which this chart sets in podOptions.

  Keep this in sync with the container security context renderer in the common
  chart. Only the two fields above are added.
*/}}
{{- define "tc.v1.common.lib.container.securityContext" -}}
  {{- $rootCtx := .rootCtx -}}
  {{- $objectData := .objectData -}}

  {{/* Initialize from the "global" options */}}
  {{- $secContext := fromJson (include "tc.v1.common.lib.container.securityContext.calculate" (dict "rootCtx" $rootCtx "objectData" $objectData)) }}
runAsNonRoot: {{ $secContext.runAsNonRoot }}
runAsUser: {{ $secContext.runAsUser }}
runAsGroup: {{ $secContext.runAsGroup }}
readOnlyRootFilesystem: {{ $secContext.readOnlyRootFilesystem }}
allowPrivilegeEscalation: {{ $secContext.allowPrivilegeEscalation }}
privileged: {{ $secContext.privileged }}
appArmorProfile:
  type: Unconfined
procMount: Unmasked
seccompProfile:
  type: {{ $secContext.seccompProfile.type }}
  {{- if eq $secContext.seccompProfile.type "Localhost" }}
  localhostProfile: {{ $secContext.seccompProfile.profile }}
  {{- end }}
capabilities:
  {{- if $secContext.capabilities.add }}
  add:
    {{- range $secContext.capabilities.add }}
    - {{ . }}
    {{- end -}}
  {{- else }}
  add: []
  {{- end }}
  {{- if $secContext.capabilities.drop }}
  drop:
    {{- range $secContext.capabilities.drop }}
    - {{ . }}
    {{- end -}}
  {{- else }}
  drop: []
  {{- end }}
{{- end }}
