# Layer2 VIP shared by the control-plane nodes; used as clusterEndpoint.
apiVersion: v1alpha1
kind: Layer2VIPConfig
name: {{ .Data.vip }}
link: {{ .Data.vipLink }}
