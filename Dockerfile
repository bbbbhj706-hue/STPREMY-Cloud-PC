FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    qemu-system-x86 qemu-utils ovmf novnc websockify python3 ca-certificates \
    && rm -rf /var/lib/apt/lists/*
COPY scripts/start-vm.sh /usr/local/bin/start-vm
RUN chmod 0755 /usr/local/bin/start-vm
ENTRYPOINT ["/usr/local/bin/start-vm"]
