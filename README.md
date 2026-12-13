# LSD_OS — Perfis de ISO (`profile-new`)

Repositório responsável pela construção das imagens LiveISO da **LSD_OS** (baseada em **Artix Linux / OpenRC**, bootloader **Limine**, initramfs **Booster** no sistema instalado e instalador **Calamares**).

## Arquitetura em Camadas

Para evitar duplicação entre sabores, o pipeline usa uma estrutura em duas camadas mescladas em tempo de build pelo script [`tools/stage_profile.sh`](tools/stage_profile.sh):

- **`base/`**: camada comum a todos os perfis (`airootfs/`, `packages.x86_64`, `pacman.conf`, `limine/limine.conf`, `profiledef.sh` e `run_before_squashfs.sh`).
- **`profiles/<perfil>/`**: apenas os pacotes, arquivos de configuração, overrides e `hook.sh` específicos de cada Desktop Environment.

Durante o build, `tools/stage_profile.sh` combina `base/` + `profiles/<perfil>/` em um diretório temporário isolado e passa o resultado ao [`tools/mkarchiso`](tools/mkarchiso) (com suporte a UEFI + Legacy BIOS híbrido via Limine).

## Perfis Disponíveis

| Perfil | Desktop Environment | Display Manager | Sessão | Kernels na ISO | Status |
|---|---|---|---|---|---|
| `plasma` *(padrão)* | KDE Plasma | SDDM | Wayland (`startplasma-wayland`) | `linux-cachyos` + `linux-cachyos-lts` | Principal |
| `cosmic` | COSMIC | `cosmic-greeter` (`greetd`) | Wayland (`start-cosmic`) | `linux-cachyos` + `linux-cachyos-lts` | Principal |
| `experimental/mate` | MATE *(legado/enxuto)* | LightDM | X11 (`mate-session`) | `linux-cachyos-lts` | Experimental |

## Pré-requisitos

- **Docker** instalado e em execução no host (com permissão `sudo`).
- Conexão com a internet para baixar os pacotes dos repositórios `[lsd]`, Artix (`[system]`, `[world]`, `[galaxy]`, `[lib32]`), Arch (`[extra]`) e `[chaotic-aur]`.

## Como Compilar uma ISO

A partir da raiz deste repositório:

```bash
# Compila o perfil padrão (plasma)
./build.sh

# Ou informe explicitamente o perfil desejado:
./build.sh plasma
./build.sh cosmic
./build.sh experimental/mate
```

### O que o build faz automaticamente

1. Constrói/atualiza a imagem Docker `lsd-builder` a partir de [`tools/docker/Dockerfile`](tools/docker/Dockerfile) (`archlinux:base` + keyrings `archlinux`, `artix`, `chaotic` e `lsd` validados por fingerprint fixo sob `SigLevel = Required DatabaseOptional`).
2. Reutiliza dois volumes Docker persistentes:
   - `lsd-pacman-cache` (`/var/cache/pacman/pkg`): evita baixar novamente os pacotes a cada build.
   - `lsd-build-work` (`/work`): diretório temporário de staging/trabalho fora da camada `overlay2` do container (limpo automaticamente ao encerrar).
3. Gera a imagem `.iso` final em `out/`.

### Limpeza de cache Docker (opcional)

```bash
sudo docker volume rm lsd-pacman-cache lsd-build-work
```

## Estrutura do Repositório

```text
profile-new/
├── build.sh                     # Launcher principal (chama tools/docker/build.sh)
├── base/                        # Camada base compartilhada por todos os perfis
│   ├── airootfs/                # Arquivos base (/etc, initcpio, lsd-pacman-init, skel, etc.)
│   ├── limine/limine.conf       # Configuração Limine padrão da LiveISO
│   ├── packages.x86_64          # Pacotes comuns a todos os perfis
│   ├── pacman.conf              # Repositórios e SigLevel usados no pacstrap
│   ├── profiledef.sh            # Metadados e permissões base da ISO
│   └── run_before_squashfs.sh   # Pós-configuração em chroot (locales, serviços, Flathub, hook)
├── profiles/                    # Camadas específicas por Desktop Environment
│   ├── plasma/
│   ├── cosmic/
│   └── experimental/
│       └── mate/
└── tools/
    ├── mkarchiso                # mkarchiso adaptado com bootmode uefi.limine (UEFI + BIOS)
    ├── stage_profile.sh         # Mescla base/ + profiles/<perfil>/ em um staging dir
    └── docker/
        ├── Dockerfile           # Imagem lsd-builder
        ├── build.sh             # Orquestração do build em container
        └── lsd.key              # Chave GPG pública do repositório [lsd]
```

## Adicionando um Novo Perfil

1. Crie `profiles/<nome>/` com:
   - `profiledef.sh` (definindo `iso_version` e eventuais `file_permissions+=(...)`)
   - `packages.x86_64` (apenas os pacotes extras em relação a `base/packages.x86_64`)
   - `hook.sh` *(opcional)* — executado em chroot por `base/run_before_squashfs.sh`
   - `airootfs/` *(opcional)* — arquivos específicos da DE (ex.: `etc/lsd-de/profile.conf`, autologin do DM, `post-install.sh`)
   - `limine/limine.conf` *(opcional)* — caso o perfil use um conjunto diferente de kernels
2. Execute `./build.sh <nome>`.
