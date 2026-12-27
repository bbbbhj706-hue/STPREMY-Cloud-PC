# STPREMY Cloud PC

Ambiente para executar um Windows 10 x64 real, em uma máquina virtual QEMU/KVM hospedada em Linux, acessível por um navegador. O GitHub mantém o código; o Windows roda em um servidor separado. Esta implementação inicial não é um serviço de hospedagem.

## Arquitetura

Navegador → Caddy (autenticação HTTP, HTTPS em domínio público) → noVNC/websockify → QEMU/KVM → Windows. O VNC fica no loopback interno do contêiner. Nenhuma porta VNC é publicada. O disco virtual e o firmware UEFI persistem em `data/`.

## Requisitos

- Servidor Linux **x86_64** com virtualização KVM acessível em `/dev/kvm`.
- Docker Engine e Docker Compose.
- Recomendado: 4 vCPU, 8 GB de RAM no host e 80 GB de espaço disponível.
- ISO Windows 10 x64 de origem autorizada e licença do Windows.
- Para acesso direto pela internet: domínio apontando para o servidor e portas TCP 80 e 443 disponíveis. A opção inicial funciona por túnel SSH sem domínio.

O suporte geral do Windows 10 terminou em 14/10/2025; para utilização com internet use uma edição com atualizações de segurança válidas ou outra versão suportada. Esta configuração não instala nem ativa o Windows automaticamente.

## Instalação no servidor Linux

```bash
git clone https://github.com/bbbbhj706-hue/STPREMY-Cloud-PC.git
cd STPREMY-Cloud-PC
bash scripts/check-host.sh
mkdir -p data iso
chmod 700 data iso
cp .env.example .env
```

Copie a ISO para `iso/windows.iso` no servidor. Gere um hash de senha forte em um terminal interativo:

```bash
docker run --rm -it caddy:2-alpine caddy hash-password
```

Edite `.env`; substitua o marcador de `CLOUD_PC_PASSWORD_HASH` pelo hash gerado, conservando as aspas simples. Defina `VM_INSTALL=1` para a primeira inicialização. Não publique o arquivo `.env`, o disco da VM ou a ISO.

```bash
docker compose config --quiet
docker compose up -d --build
docker compose logs -f pc
```

## Acesso inicial privado

Abra um túnel SSH a partir de um cliente autorizado:

```bash
ssh -N -L 8080:127.0.0.1:8080 usuario@IP_DO_SERVIDOR
```

No mesmo cliente, abra `http://localhost:8080`. Entre com o usuário configurado (padrão: owner) e a senha criada. A área de trabalho aparece pelo noVNC. Complete a instalação do Windows no navegador, usando o próprio instalador.

Após instalar e desligar o Windows normalmente, edite `.env` e altere `VM_INSTALL=0`. Depois execute `docker compose up -d`. O disco já instalado será reutilizado; não apague `data/`.

## Acesso por HTTPS diretamente no navegador do Android

Depois de testar o login pelo túnel SSH, configure o DNS de um domínio sob seu controle para o servidor. Ajuste estes valores em `.env`:

```
CLOUD_PC_SITE=pc.seu-dominio.example
CLOUD_PC_BIND=0.0.0.0
CLOUD_PC_HTTP_PORT=80
CLOUD_PC_HTTPS_PORT=443
```

Abra somente as portas 80/443 no firewall necessárias para o HTTPS e mantenha o acesso SSH restrito. Execute `docker compose up -d`. Caddy tentará obter o certificado TLS automaticamente. Confirme que HTTPS e o login estão operando antes de utilizar a máquina. Não use acesso público sem HTTPS. Nunca publique as portas 5900 ou 6080.

## Operação

- Estado: `docker compose ps`
- Logs: `docker compose logs -f pc gateway`
- Desligar: encerre o Windows pelo menu Iniciar antes de `docker compose down`.
- Reiniciar serviços: `docker compose up -d`.
- Backup: com Windows desligado, copie `data/windows.qcow2`, `data/uefi-vars.fd` e guarde `.env` em local privado.
- Aumentar a RAM/CPU: altere os valores de RAM e núcleos em `.env`, desligue o Windows e recrie o serviço.
- Alterar `VM_DISK_GB` depois de o disco existir não redimensiona o disco; use um procedimento de expansão separado com backup.

Esta versão tem uma única VM e um único proprietário; não oferece áudio remoto, GPU dedicada, transferência de arquivos pelo navegador ou provisionamento automático de servidor. A interface utiliza o noVNC existente. O endpoint de gerenciamento QMP é local ao contêiner e não é acessível pelo navegador. A instalação real exige um servidor com KVM; runners do GitHub Actions não são uma hospedagem permanente.
