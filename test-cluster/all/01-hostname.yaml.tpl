# Use the host from topf.yaml as the node hostname.
# Changes the etcd member names on an existing cluster.
apiVersion: v1alpha1
kind: HostnameConfig
auto: "off"
hostname: {{ .Node.Host }}
