# The endpoint is a DNS name the nodes don't know about, so it has to be a
# certificate SAN, along with the VIP and every control-plane node.
machine:
  certSANs:
    - {{ .Data.vipDns }}
    - {{ .Data.vip }}
{{- range .Nodes }}
{{- if eq .Role "control-plane" }}
    - {{ .Host }}
    - {{ .IP }}
{{- end }}
{{- end }}
