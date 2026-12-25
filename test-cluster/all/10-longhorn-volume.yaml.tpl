# Second disk of each node, provisioned as a user volume for Longhorn and
# mounted at /var/mnt/longhorn.
#
# Add the second VirtIO disk to each VM *before* applying. The selector matches
# the device path exactly: if the disks ever come up in a different order,
# /dev/vdb could be the OS disk. Match on disk.size or disk.system_disk instead
# if you'd rather not rely on ordering.
apiVersion: v1alpha1
kind: UserVolumeConfig
name: longhorn
provisioning:
  diskSelector:
    match: disk.dev_path == "{{ .Data.longhornDevice }}"
  minSize: 10GiB
filesystem:
  type: xfs
