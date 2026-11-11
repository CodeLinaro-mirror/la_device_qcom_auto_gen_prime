#!/vendor/bin/sh
# Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause-Clear
#
# Detect V4L2 codec nodes by sysfs name and set media permissions.
# The virtio-video kernel driver exposes device names via sysfs:
#   /sys/class/video4linux/videoX/name
# Typical names:
#   stateful-decoder  -> decoder node
#   stateful-encoder  -> encoder node

# Verify required groups exist
for _grp in media mediadrm; do
    if ! id -g "$_grp" > /dev/null 2>&1; then
        echo "ERROR: required group '${_grp}' does not exist, aborting." >&2
        exit 1
    fi
done

for sysfs_dev in /sys/class/video4linux/video*; do
    [ -d "$sysfs_dev" ] || continue

    node=$(basename "$sysfs_dev")
    dev="/dev/$node"

    # Skip if the device node does not exist
    [ -c "$dev" ] || continue

    name=$(cat "$sysfs_dev/name" 2>/dev/null)

    case "$name" in
        *dec* | *decoder* | *enc* | *encoder*)
            chmod 0660 "$dev"
            chown media:mediadrm "$dev"
            ;;
    esac
done
