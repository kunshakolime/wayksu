#!/bin/bash
# waydroid-apparmor-toggle.sh: turn AppArmor confinement of the Waydroid
# container on or off.
#
# Why this exists:
#   Kernels >= 6.17 (AppArmor 5.0, rewritten AF_UNIX mediation) can hit a NULL
#   pointer dereference in aa_unix_file_perm() -> aa_label_is_subset() ->
#   __aa_label_next_not_in_set() when a confined process inside the container
#   passes file descriptors over a UNIX socket (e.g. zygote <-> Zygisk Next).
#   The oops leaves a spinlock held and the whole host soft-locks.
#   Running the container with the "unconfined" profile skips that code path.
#   AppArmor keeps confining everything else on the host.
#
# Usage:
#   sudo ./waydroid-apparmor-toggle.sh            # toggle
#   sudo ./waydroid-apparmor-toggle.sh off        # unconfine (workaround on)
#   sudo ./waydroid-apparmor-toggle.sh on         # confine (stock behaviour)
#   sudo ./waydroid-apparmor-toggle.sh status     # show current value
#
# The change is applied to the LXC config and takes effect the next time the
# container starts. Waydroid may regenerate this file on `waydroid init -f`
# or a package upgrade; re-run this script afterwards.

set -euo pipefail

CONFIG="/var/lib/waydroid/lxc/waydroid/config"
CONFINED_PROFILE="lxc-waydroid"
UNCONFINED_PROFILE="unconfined"

PROG="${0##*/}"

die() {
  echo "${PROG}: $*" >&2
  exit 1
}

usage() {
  cat <<EOF
Usage: sudo ${PROG} [on|off|status|toggle]

  on       apply the '${CONFINED_PROFILE}' profile (stock Waydroid behaviour)
  off      apply '${UNCONFINED_PROFILE}' (workaround for the AppArmor AF_UNIX
           NULL-deref that freezes the host; needed for Zygisk Next)
  status   print the profile currently configured
  toggle   flip between the two (default when no argument is given)
EOF
}

# Value currently set in the LXC config (empty when the line is missing).
current_profile() {
  sed -n 's/^[[:space:]]*lxc\.apparmor\.profile[[:space:]]*=[[:space:]]*//p' \
    "$CONFIG" | head -n1 | tr -d '[:space:]'
}

set_profile() {
  local value="$1"
  if grep -qE '^[[:space:]]*lxc\.apparmor\.profile[[:space:]]*=' "$CONFIG"; then
    sed -i -E "s|^[[:space:]]*lxc\.apparmor\.profile[[:space:]]*=.*|lxc.apparmor.profile = ${value}|" "$CONFIG"
  else
    printf '\nlxc.apparmor.profile = %s\n' "$value" >>"$CONFIG"
  fi
}

container_running() {
  # The container is an LXC instance started by Waydroid's session.
  pgrep -f 'lxc-start.*waydroid' >/dev/null 2>&1
}

show_status() {
  local value
  value="$(current_profile)"
  case "$value" in
    "$UNCONFINED_PROFILE")
      echo "Waydroid container AppArmor profile: ${UNCONFINED_PROFILE} (confinement OFF)"
      ;;
    "$CONFINED_PROFILE")
      echo "Waydroid container AppArmor profile: ${CONFINED_PROFILE} (confinement ON)"
      ;;
    "")
      echo "Waydroid container AppArmor profile: not set (LXC default applies)"
      ;;
    *)
      echo "Waydroid container AppArmor profile: ${value}"
      ;;
  esac
  if container_running; then
    echo "Container state: RUNNING (changes take effect on the next start)"
  else
    echo "Container state: stopped"
  fi
}

apply() {
  local value="$1" label="$2"

  [[ -f "$CONFIG" ]] || die "config not found: ${CONFIG} (is Waydroid installed?)"

  if [[ "$(current_profile)" == "$value" ]]; then
    echo "${PROG}: already ${label}"
  else
    set_profile "$value"
    echo "${PROG}: AppArmor confinement for Waydroid is now ${label}"
  fi

  show_status
  if container_running; then
    echo
    echo "Restart the container for this to apply:"
    echo "  waydroid session stop"
    echo "  sudo load-kernelsu        # only needed if you want KernelSU loaded"
    echo "  waydroid show-full-ui"
  fi
}

[[ ${EUID} -eq 0 ]] || die "run as root (sudo ${PROG} $*)"

action="${1:-toggle}"
case "$action" in
  on | confine | enable)
    apply "$CONFINED_PROFILE" "ON (profile: ${CONFINED_PROFILE})"
    ;;
  off | unconfine | disable)
    apply "$UNCONFINED_PROFILE" "OFF (profile: ${UNCONFINED_PROFILE})"
    ;;
  status)
    show_status
    ;;
  toggle)
    if [[ "$(current_profile)" == "$UNCONFINED_PROFILE" ]]; then
      apply "$CONFINED_PROFILE" "ON (profile: ${CONFINED_PROFILE})"
    else
      apply "$UNCONFINED_PROFILE" "OFF (profile: ${UNCONFINED_PROFILE})"
    fi
    ;;
  -h | --help | help)
    usage
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
