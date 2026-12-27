#!/usr/bin/env bash
set -eu
[[ "$(uname -s)" == Linux && "$(uname -m)" == x86_64 ]] || { echo "É necessário Linux x86_64."; exit 1; }
[[ -c /dev/kvm ]] || { echo "KVM ausente. Ative virtualização no host ou solicite um servidor com KVM."; exit 1; }
command -v docker >/dev/null || { echo "Instale Docker Engine."; exit 1; }
docker compose version
docker info >/dev/null
echo "Host básico OK: Linux x86_64, /dev/kvm, Docker e Compose."
echo "RAM disponível:"
free -h
echo "Disco disponível:"
df -h .
