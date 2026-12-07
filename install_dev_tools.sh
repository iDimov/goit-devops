#!/usr/bin/env bash
#
# Installs Docker, Docker Compose, Python 3.9+ and Django on Ubuntu / Debian.
# Tools that are already present are skipped.

set -euo pipefail

SUDO=""
PYTHON=""

log() {
  printf '[%s] %s\n' "$1" "$2"
}

die() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

apt_install() {
  $SUDO apt-get update -qq
  $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$@"
}

check_system() {
  [[ -r /etc/os-release ]] || die "/etc/os-release not found"
  # shellcheck source=/dev/null
  . /etc/os-release

  case "${ID:-}" in
    ubuntu | debian) ;;
    *) die "only Ubuntu and Debian are supported" ;;
  esac

  if [[ $EUID -ne 0 ]]; then
    command -v sudo >/dev/null || die "run as root or install sudo"
    SUDO="sudo"
  fi
}

add_docker_repo() {
  local url="https://download.docker.com/linux/${ID}"
  local key="/etc/apt/keyrings/docker.asc"

  # Keep a Docker repository that is already configured
  if grep -rqs "download.docker.com" /etc/apt/sources.list /etc/apt/sources.list.d; then
    return
  fi

  apt_install ca-certificates curl
  $SUDO install -m 0755 -d /etc/apt/keyrings
  $SUDO curl -fsSL "${url}/gpg" -o "$key"
  $SUDO chmod a+r "$key"

  echo "deb [arch=$(dpkg --print-architecture) signed-by=${key}] ${url} ${VERSION_CODENAME} stable" |
    $SUDO tee /etc/apt/sources.list.d/docker.list >/dev/null
}

install_docker() {
  if command -v docker >/dev/null; then
    log "Docker" "already installed, skipping"
    return
  fi

  log "Docker" "installing..."
  add_docker_repo
  apt_install docker-ce docker-ce-cli containerd.io
}

compose_version() {
  docker compose version 2>/dev/null || docker-compose --version 2>/dev/null
}

install_compose() {
  if compose_version >/dev/null; then
    log "Docker Compose" "already installed, skipping"
    return
  fi

  log "Docker Compose" "installing..."
  add_docker_repo
  apt_install docker-compose-plugin
}

find_python() {
  local name
  for name in python3 python3.9; do
    if "$name" -c 'import sys; sys.exit(sys.version_info < (3, 9))' 2>/dev/null; then
      PYTHON="$(command -v "$name")"
      return 0
    fi
  done
  return 1
}

install_python() {
  if find_python; then
    log "Python" "already installed, skipping"
    return
  fi

  log "Python" "installing..."
  apt_install python3

  # Ubuntu 20.04 ships Python 3.8 by default
  if ! find_python; then
    apt_install python3.9
    find_python || die "Python 3.9+ is not available for this release"
  fi
}

install_django() {
  if "$PYTHON" -m django --version >/dev/null 2>&1; then
    log "Django" "already installed, skipping"
    return
  fi

  log "Django" "installing..."
  if ! "$PYTHON" -m pip --version >/dev/null 2>&1; then
    apt_install --no-install-recommends python3-pip
  fi

  # Newer releases block system-wide pip installs (PEP 668)
  $SUDO env PIP_BREAK_SYSTEM_PACKAGES=1 PIP_ROOT_USER_ACTION=ignore \
    "$PYTHON" -m pip install --quiet django
}

print_versions() {
  echo
  echo "Installed versions:"
  docker --version
  compose_version
  "$PYTHON" --version
  echo "Django $("$PYTHON" -m django --version)"
}

main() {
  check_system
  install_docker
  install_compose
  install_python
  install_django
  print_versions
}

main "$@"
