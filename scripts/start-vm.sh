#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
fail() { printf 'STPREMY: %s\n' "$*" >&2; exit 1; }
RAM=${VM_RAM_MB:-4096}
CORES=${VM_CORES:-2}
DISK=${VM_DISK_GB:-64}
INSTALL=${VM_INSTALL:-0}
[[ "$RAM" =~ ^[1-9][0-9]{0,4}$ ]] && ((RAM >= 2048 && RAM <= 65536)) || fail "VM_RAM_MB deve estar entre 2048 e 65536"
[[ "$CORES" =~ ^[1-9][0-9]?$ ]] && ((CORES <= 32)) || fail "VM_CORES deve estar entre 1 e 32"
[[ "$DISK" =~ ^[1-9][0-9]{0,3}$ ]] && ((DISK >= 32 && DISK <= 4096)) || fail "VM_DISK_GB deve estar entre 32 e 4096"
[[ "$INSTALL" == 0 || "$INSTALL" == 1 ]] || fail "VM_INSTALL deve ser 0 ou 1"
[[ -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]] || fail "KVM indisponível; use um host Linux x86_64 com virtualização"
[[ "$(uname -m)" == x86_64 ]] || fail "Esta edição requer host Linux x86_64"
CODE=/usr/share/OVMF/OVMF_CODE_4M.fd
VARS=/usr/share/OVMF/OVMF_VARS_4M.fd
[[ -r "$CODE" && -r "$VARS" ]] || fail "Firmware UEFI OVMF ausente"
mkdir -p /data
if [[ "$INSTALL" == 1 ]]; then
    [[ -s /iso/windows.iso ]] || fail "Coloque a sua ISO do Windows em iso/windows.iso"
fi
if [[ ! -s /data/windows.qcow2 ]]; then
    [[ "$INSTALL" == 1 ]] || fail "Disco não inicializado; configure VM_INSTALL=1"
    qemu-img create -f qcow2 /data/windows.qcow2 "${DISK}G"
fi
[[ -s /data/uefi-vars.fd ]] || cp "$VARS" /data/uefi-vars.fd
args=(
    -name STPREMY-Cloud-PC
    -machine q35,accel=kvm
    -cpu host -smp "$CORES" -m "$RAM"
    -drive "if=pflash,format=raw,readonly=on,file=$CODE"
    -drive if=pflash,format=raw,file=/data/uefi-vars.fd
    -drive if=none,id=osdisk,format=qcow2,file=/data/windows.qcow2
    -device ide-hd,drive=osdisk,bus=ide.0
    -netdev user,id=net0
    -device e1000e,netdev=net0
    -vga std -usb -device usb-tablet
    -display none -vnc 127.0.0.1:0
    -monitor none -serial none
    -qmp unix:/tmp/stpremy-qmp.sock,server=on,wait=off
)
if [[ "$INSTALL" == 1 ]]; then
    args+=(-drive if=none,id=installcd,format=raw,media=cdrom,readonly=on,file=/iso/windows.iso
           -device ide-cd,drive=installcd,bus=ide.1 -boot order=c,once=d,menu=on)
else
    args+=(-boot order=c)
fi

qemu-system-x86_64 "${args[@]}" &
vm_pid=$!
websockify --web=/usr/share/novnc 6080 127.0.0.1:5900 &
web_pid=$!
shutdown() {
    trap - TERM INT
    # Pede desligamento ACPI ao Windows antes de encerrar o processo.
    python3 - <<'PY' || true
import socket,json
with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as s:
    s.settimeout(3)
    s.connect('/tmp/stpremy-qmp.sock')
    f=s.makefile('rwb')
    f.readline()
    for command in ('qmp_capabilities','system_powerdown'):
        f.write((json.dumps({'execute':command})+'\n').encode());f.flush()
        while True:
            line=f.readline()
            if not line: break
            reply=json.loads(line)
            if 'return' in reply or 'error' in reply: break
PY
    for _ in $(seq 1 60); do
        kill -0 "$vm_pid" 2>/dev/null || break
        sleep 1
    done
    kill -TERM "$vm_pid" "$web_pid" 2>/dev/null || true
    wait "$vm_pid" "$web_pid" 2>/dev/null || true
}
trap 'shutdown; exit 0' TERM INT
status=0
wait -n "$vm_pid" "$web_pid" || status=$?
shutdown
exit "$status"
