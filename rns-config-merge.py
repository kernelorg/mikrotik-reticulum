#!/usr/bin/env python3
"""Merge Reticulum config files: rns-config-merge OUT BASE [OVERRIDE ...]

Each OVERRIDE is deep-merged on top of BASE in the given order, using the
ConfigObj parser bundled with RNS, so sections and keys are combined the same
way Reticulum reads them:
  - a key in an override replaces the same key from the base;
  - a new [[interface]] section is added, an existing one is updated key by key;
  - "enabled = no" in an override switches off an interface from the base.
"""
import sys

from RNS.vendor.configobj import ConfigObj


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    out, base, overrides = sys.argv[1], sys.argv[2], sys.argv[3:]
    merged = ConfigObj(base, interpolation=False)
    for path in overrides:
        try:
            merged.merge(ConfigObj(path, interpolation=False))
        except Exception as e:
            sys.exit(f"cannot parse {path}: {e}")
        print(f"entrypoint: merged {path}")
    merged.initial_comment = [
        "# Generated on every start from the environment and config.d/*.conf.",
        "# Do not edit: put your changes into config.d/ instead.",
    ]
    merged.filename = out
    merged.write()


if __name__ == "__main__":
    main()
