#!/usr/bin/env bash
# Download the latest kernel-kierownik RPM for one machine from the
# kierownik-kernels GitHub Release, verify it against the release's combined
# SHA256SUMS, install it, and remove the stock Fedora kernels so the image
# ships a single kernel. Usage: install-kernel-rpm.sh <machine>
set -oue pipefail

mkdir -p /var/tmp

machine="${1:?machine, e.g. 5290}"
repo_url=https://github.com/lgranie/kierownik-kernels
api_url=https://api.github.com/repos/lgranie/kierownik-kernels
release="$(curl --silent --retry 3 -L --fail "${api_url}/releases/latest")"
tag="$(printf '%s' "${release}" | jq -er '.tag_name' || true)"
[[ -n "${tag}" ]] || {
  echo "kernel-kierownik: no tag_name in latest release response" >&2
  exit 1
}
rpm_url="$(printf '%s' "${release}" |
  jq -er --arg machine "${machine}" \
    '.assets[] | select(.name | test("^kernel-kierownik-" + $machine + "-")) | .browser_download_url' |
  head -n 1 || true)"
[[ -n "${rpm_url}" ]] || {
  echo "kernel-kierownik: no RPM asset for machine ${machine} in ${tag}" >&2
  exit 1
}
rpm="${rpm_url##*/}"
echo "kernel-kierownik: ${tag} ${rpm}"

work=/tmp/kernels
mkdir -p "${work}"
curl --silent --retry 3 -L --fail -o "${work}/${rpm}" "${rpm_url}"
curl --silent --retry 3 -L --fail -o "${work}/SHA256SUMS" \
  "${repo_url}/releases/download/${tag}/SHA256SUMS"
cd "${work}"
grep -F "${rpm}" SHA256SUMS | sha256sum -c -

dnf -y install "${work}/${rpm}"

# The stock packages are removed one at a time (a single rpm -e with a missing
# name aborts the whole transaction), then any modules dir that is not ours is
# dropped, since the base image ships an unowned initramfs.img that would
# otherwise keep the stock kernel bootable.
for p in kernel kernel-core kernel-modules kernel-modules-core \
  kernel-modules-extra; do rpm -q "$p" >/dev/null 2>&1 &&
    rpm -e --nodeps --noscripts "$p" || true; done
for d in /usr/lib/modules/*; do case "${d##*/}" in
  *-kierownik) ;; *) rm -rf "$d" ;; esac done

rm -rf "${work}"
