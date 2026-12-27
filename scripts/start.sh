#!/bin/sh
# Start (or restart) Bloom.
#
#   start.sh               restart Bloom (through systemd when it is your desktop shell)
#   start.sh --foreground  run in the foreground; used by bloom.service
#
# On NVIDIA systems, glvnd otherwise also loads Mesa (and LLVM) for any other GPU in the
# machine, even though Bloom draws on the NVIDIA card; pinning the EGL vendor roughly
# halves Bloom's idle memory. Set BLOOM_ALL_GPUS=1 to skip this.
NV=/usr/share/glvnd/egl_vendor.d/10_nvidia.json
if [ -z "$BLOOM_ALL_GPUS" ] && [ -f "$NV" ] && [ -e /dev/nvidiactl ]; then
    export __EGL_VENDOR_LIBRARY_FILENAMES="$NV"
fi

if [ "$1" = "--foreground" ]; then
    exec qs -c bloom
fi
if systemctl --user -q is-enabled bloom.service 2>/dev/null; then
    systemctl --user reset-failed bloom.service 2>/dev/null
    exec systemctl --user restart bloom.service
fi
qs -c bloom kill >/dev/null 2>&1
exec qs -c bloom -d
