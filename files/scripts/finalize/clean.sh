#!/usr/bin/env bash
set -oue pipefail

# Clean skel (mozilla-filesystem ships empty dirs; we run no Mozilla browser)
rm -rf /etc/skel/.config/mozilla

# Clean dangling services
for dir in /etc/systemd/system /etc/systemd/user /usr/lib/systemd/system /usr/lib/systemd/user; do
  if [[ -d "$dir" ]]; then
    find "$dir" -xtype l -print -delete || true
  fi
done
