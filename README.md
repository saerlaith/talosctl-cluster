# talosctl-cluster

Talos cluster configuration for the homelab, managed with
[TOPF](https://github.com/postfinance/topf). Each directory is one cluster: `topf.yaml`, a
`secrets.yaml` bundle and a tree of machine-config patches.

## Cluster: test-cluster

| | |
|---|---|
| Nodes | `node1` 192.168.88.123, `node2` 192.168.88.121, `node3` 192.168.88.120 - all control-plane |
| Endpoint | `https://talos.saerlaith.eu:6443`, Layer2 VIP 192.168.88.122 |
| Versions | Talos 1.15.0, Kubernetes 1.38.0 |
| Extensions | `iscsi-tools`, `util-linux-tools`, `i915`, `intel-ucode` (`schematic.yaml`) |
| Runs on | three KVM guests on the Unraid NAS `Tower` (192.168.88.249) |

**Not highly available against host failure.** All three nodes are VMs on one physical host and their disks
live on that host's single unmirrored NVMe. Losing the NAS loses the cluster. Three control planes protect
you against a VM or etcd process dying, nothing more. See *Open items*.

## Prerequisites

Router `Main-Router` (192.168.88.1) - the DHCP pool covers the whole /24 (`.10`-`.254`), so the node
addresses and the VIP have to be held explicitly:

```
/ip dhcp-server lease make-static [find address="192.168.88.120"]
/ip dhcp-server lease make-static [find address="192.168.88.121"]
/ip dhcp-server lease make-static [find address="192.168.88.123"]
/ip dhcp-server lease add address=192.168.88.122 mac-address=00:00:00:00:00:01 \
  server=defconf comment="talos VIP"
```

DNS: an override for `talos.saerlaith.eu` -> 192.168.88.122 (AdGuard Home), needed before the first
bootstrap.

Unraid, per VM (VM Manager):

- enable autostart - none of the three have it
- at least 2 vCPU, ideally 4; `Talos 3` and the VM currently named `Linux` have 1
- a second VirtIO disk for Longhorn
- CPU mode host-passthrough, machine Q35, VirtIO disk and NIC
- don't hand-edit `/etc/libvirt/qemu/*.xml`; Unraid regenerates it from the template

## Applying

```
cd test-cluster

topf schematic-ids --submit-to-factory   # register schematic.yaml with the image factory
topf render                              # write each node's config to output/ and validate it
topf apply --dry-run                     # review the diff
topf apply                               # apply node by node
```

`topf render` validates the documents, so a wrong `kind:` or field shows up before anything reaches a node.

This is a rebuild, not a migration: the endpoint becomes a VIP and the roles change from one control plane
to three. `topf reset` first, then apply. If an install fails on a disk that already holds a Talos install,
either reset the node or set `wipe: true` in `all/00-installation.yml`.

### Adding patches on Talos 1.14+

Talos 1.14 moved most settings out of the monolithic `v1alpha1` document into dedicated configuration
documents, and rejects a config that sets the same thing both ways with
`... is already set in v1alpha1 config`. Use the document form:

| Legacy field | Use instead |
|---|---|
| `.machine.install` | `UnattendedInstallConfig` |
| `.machine.network.hostname` | `HostnameConfig` |
| `.machine.network.interfaces[].vip` | `Layer2VIPConfig` |
| `.machine.nodeAnnotations` | `KubeNodeConfig.annotations` |
| `.cluster.allowSchedulingOnControlPlanes` | no document exists - delete the control-plane taint with `KubeNodeConfig.taints` |

To remove something, use `$patch: delete`. It has to be per key: merging an empty map removes nothing.

```yaml
apiVersion: v1alpha1
kind: KubeNodeConfig
taints:
  node-role.kubernetes.io/control-plane:
    $patch: delete
```

## Verifying after apply

```
talosctl -n 192.168.88.123 service iscsid     # Longhorn needs this running
talosctl -n 192.168.88.123 get addresses      # VIP up on one control plane
talosctl -n 192.168.88.123 read /proc/modules # iscsi_tcp present
talosctl -n 192.168.88.123 get members        # three etcd members
talosctl -n 192.168.88.123 health
kubectl get nodes -o wide                     # no control-plane taint, all Ready
```

`talosctl -n <ip> get` lists every resource a node exposes - check the extension and volume resources
there (the names differ between Talos versions).

If `iscsid` is not running, the `iscsi-tools` extension alone is not enough on this Talos version. Follow
the Longhorn guide for the exact enablement patch and add it under `all/`.

## Open items

- **GPU.** `siderolabs/i915` is in the image but no node is configured for a GPU. The iGPU gets passed to
  one VM on the NAS later, when the workloads move to the bare-metal beelinks.
- **Longhorn `default-data-path`** is a Kubernetes-side setting and belongs with the app manifests, not
  here.
- **NFS.** Talos has no host-level mount config, so the NAS export is consumed as Kubernetes volumes. The
  NAS side still needs work: all four exports are `public`, and `docs/storage.md` in
  `portainer-docker-compose` flags `soft` mounts on the write path.
- **Monitoring.** Talos logs are not shipped anywhere yet; the logging destination needs the Loki endpoint.
- **etcd snapshots.** No scheduled `talosctl etcd snapshot` yet.
- **`talosconfig` is committed in plaintext.** It holds cluster-admin client certificates and `.sops.yaml`
  only covers `secrets.yaml`. Rotate it and keep it out of the repo, or add it to the sops rules.
- **Single points of failure:** one physical host, one unmirrored NVMe for all VM disks, no UPS.
