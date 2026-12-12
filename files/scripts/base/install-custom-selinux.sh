#!/usr/bin/env bash
# Install custom SELinux CIL policies in one semodule transaction (macro-only krw-00 file needs the deny files in the same build)
# Filenames start with krw- so semodule accepts the module name; krw-NN- prefixes keep install order readable.

set -euo pipefail

POLICY_DIR="/etc/selinux/targeted/custom"
if [[ ! -d "$POLICY_DIR" ]]; then
  echo "No custom policy directory at $POLICY_DIR"
  exit 0
fi

cd "$POLICY_DIR"
echo "Installing SELinux policies..."

shopt -s nullglob
modules=(*.cil)
if ((${#modules[@]} > 0)); then
  semodule -i "${modules[@]}"
fi

echo "Custom SELinux policies installed"
