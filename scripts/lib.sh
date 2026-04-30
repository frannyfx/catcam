#!/usr/bin/env bash

set -euo pipefail

repo_root() {
  cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

warn() {
  printf 'warning: %s\n' "$*" >&2
}

info() {
  printf '%s\n' "$*"
}

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

load_versions() {
  local root
  root="$(repo_root)"
  # shellcheck source=/dev/null
  . "$root/versions.lock"

  : "${RPI_IMAGE_GEN_REPO:?missing RPI_IMAGE_GEN_REPO}"
  : "${RPI_IMAGE_GEN_REF:?missing RPI_IMAGE_GEN_REF}"
  : "${MEDIAMTX_ASSET_NAME:?missing MEDIAMTX_ASSET_NAME}"
  : "${MEDIAMTX_ASSET_URL:?missing MEDIAMTX_ASSET_URL}"
  : "${MEDIAMTX_ASSET_SHA256:?missing MEDIAMTX_ASSET_SHA256}"
}

load_env_file() {
  local file=$1
  [ -f "$file" ] || die "missing config file: $file"
  set -a
  # shellcheck source=/dev/null
  . "$file"
  set +a
}

load_optional_env_file() {
  local file=$1
  [ -f "$file" ] || return 0
  load_env_file "$file"
}

set_default_mirrors() {
  CATCAM_DEBIAN_MIRROR=${CATCAM_DEBIAN_MIRROR:-http://ftp.uk.debian.org/debian}
  CATCAM_DEBIAN_SECURITY_MIRROR=${CATCAM_DEBIAN_SECURITY_MIRROR:-http://deb.debian.org/debian-security}
  CATCAM_RPI_MIRROR=${CATCAM_RPI_MIRROR:-http://archive.raspberrypi.com/debian}
}

is_http_url() {
  local url=$1
  case "$url" in
    http://* | https://*) ;;
    *) return 1 ;;
  esac
  case "$url" in
    *[[:space:]]* | "") return 1 ;;
    *) return 0 ;;
  esac
}

validate_mirrors() {
  set_default_mirrors
  is_http_url "$CATCAM_DEBIAN_MIRROR" || die "CATCAM_DEBIAN_MIRROR must be an http(s) URL"
  is_http_url "$CATCAM_DEBIAN_SECURITY_MIRROR" || die "CATCAM_DEBIAN_SECURITY_MIRROR must be an http(s) URL"
  is_http_url "$CATCAM_RPI_MIRROR" || die "CATCAM_RPI_MIRROR must be an http(s) URL"
}

is_ipv4() {
  local ip=$1 part old_ifs
  case "$ip" in
    *[!0-9.]* | "" | *.*.*.*.* | .* | *. ) return 1 ;;
  esac
  old_ifs=$IFS
  IFS=.
  set -- $ip
  IFS=$old_ifs
  [ "$#" -eq 4 ] || return 1
  for part in "$@"; do
    [ -n "$part" ] || return 1
    [ "$part" -ge 0 ] 2>/dev/null || return 1
    [ "$part" -le 255 ] 2>/dev/null || return 1
  done
}

is_ipv4_cidr() {
  local cidr=$1 ip prefix
  case "$cidr" in
    */*) ;;
    *) return 1 ;;
  esac
  ip=${cidr%/*}
  prefix=${cidr#*/}
  is_ipv4 "$ip" || return 1
  [ "$prefix" -ge 0 ] 2>/dev/null || return 1
  [ "$prefix" -le 32 ] 2>/dev/null || return 1
}

validate_hostname() {
  local hostname=$1
  case "$hostname" in
    "" | -* | *- | *[!a-z0-9-]* ) return 1 ;;
    *) return 0 ;;
  esac
}

validate_site_config() {
  local file=${1:-site/catcam.env}
  shift || true
  local check_key=0 allow_missing_key=0 dns_item old_ifs

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --check-key) check_key=1 ;;
      --allow-missing-key) allow_missing_key=1 ;;
      *) die "unknown validate_site_config option: $1" ;;
    esac
    shift
  done

  load_env_file "$file"

  CATCAM_HOSTNAME=${CATCAM_HOSTNAME:-catcam}
  CATCAM_USER=${CATCAM_USER:-catcam}
  validate_mirrors

  : "${CATCAM_SSH_PUBKEY:?missing CATCAM_SSH_PUBKEY}"
  : "${CATCAM_IPV4_CIDR:?missing CATCAM_IPV4_CIDR}"
  : "${CATCAM_GATEWAY:?missing CATCAM_GATEWAY}"
  : "${CATCAM_DNS:?missing CATCAM_DNS}"

  validate_hostname "$CATCAM_HOSTNAME" || die "CATCAM_HOSTNAME must contain only lowercase letters, digits, and hyphens"
  validate_hostname "$CATCAM_USER" || die "CATCAM_USER must contain only lowercase letters, digits, and hyphens"
  is_ipv4_cidr "$CATCAM_IPV4_CIDR" || die "CATCAM_IPV4_CIDR must look like 192.168.1.50/24"
  is_ipv4 "$CATCAM_GATEWAY" || die "CATCAM_GATEWAY must be an IPv4 address"

  old_ifs=$IFS
  IFS=,
  set -- $CATCAM_DNS
  IFS=$old_ifs
  [ "$#" -gt 0 ] || die "CATCAM_DNS must contain at least one DNS server"
  for dns_item in "$@"; do
    is_ipv4 "$dns_item" || die "CATCAM_DNS contains invalid IPv4 address: $dns_item"
  done

  if [ "$check_key" -eq 1 ] && [ ! -r "$CATCAM_SSH_PUBKEY" ]; then
    [ "$allow_missing_key" -eq 1 ] || die "CATCAM_SSH_PUBKEY is not readable: $CATCAM_SSH_PUBKEY"
  fi
}
