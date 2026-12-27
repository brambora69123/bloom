#!/bin/sh
# Start (or restart) Bloom.
#
# On NVIDIA systems, glvnd otherwise also loads Mesa (and LLVM) for any other GPU in the
# machine, even though Bloom draws on the NVIDIA card; pinning the EGL vendor roughly
# halves Bloom's idle memory. Set BLOOM_ALL_GPUS=1 to skip this.
NV=/usr/share/glvnd/egl_vendor.d/10_nvidia.json
if [ -z "$BLOOM_ALL_GPUS" ] && [ -f "$NV" ] && [ -e /dev/nvidiactl ]; then
    export __EGL_VENDOR_LIBRARY_FILENAMES="$NV"
fi

qs -c bloom kill >/dev/null 2>&1
exec qs -c bloom -d
