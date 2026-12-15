#!/bin/bash
# Sourced by build and release scripts from the repository root. Always unpack
# a checksum-verified upstream archive into a new staging directory.
extract_sparkle() {
    local dest="$1" version=2.11.0 archive=.build/sparkle.zip
    # Pinned by https://github.com/sparkle-project/Sparkle/blob/2.11.0/Package.swift
    local digest=f5328479d1cc4474e22ee872b4bba05f1db736490aedf9edfa50cf07f98a6c15
    if [[ ! -f "$archive" ]] || [[ "$(shasum -a 256 "$archive" | cut -d ' ' -f1)" != "$digest" ]]; then
        curl --fail --show-error --location --proto '=https' --retry 3 \
            "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-for-Swift-Package-Manager.zip" \
            --output "$dest.zip"
        echo "$digest  $dest.zip" | shasum -a 256 -c -
        mv "$dest.zip" "$archive"
    fi
    ditto -x -k "$archive" "$dest"
}
