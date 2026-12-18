#!/usr/bin/env bash
set -uo pipefail

# Steer RX softirq (RPS) and TX queue selection (XPS) across all CPUs so the
# 4 i226 ports do not pile work onto CPU0. All queues of all non-loopback
# interfaces get the full CPU mask; the scheduler/RSS hash does the rest.
cpus="$(nproc)"
mask="$(printf '%x' $(((1 << cpus) - 1)))"

for dev in /sys/class/net/*; do
  [[ "${dev##*/}" != "lo" ]] || continue
  for queue in "${dev}"/queues/rx-*; do
    [[ -e "${queue}/rps_cpus" ]] || continue
    printf '%s' "${mask}" >"${queue}/rps_cpus" || true
  done
  for queue in "${dev}"/queues/tx-*; do
    [[ -e "${queue}/xps_cpus" ]] || continue
    printf '%s' "${mask}" >"${queue}/xps_cpus" || true
  done
done
