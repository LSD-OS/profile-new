# Container de compilação da ISO do LSD_OS
FROM archlinux:base-20260823.0.578598

RUN pacman -Sy --noconfirm \
        arch-install-scripts \
        squashfs-tools \
        xorriso \
        dosfstools \
        e2fsprogs \
        erofs-utils \
        mtools \
        libisoburn \
        limine \
        git \
        pv && \
    rm -rf /var/cache/pacman/pkg/*

# Inicializa o keyring do builder e popula as chaves (archlinux, artix, chaotic, lsd)
COPY lsd.key /tmp/lsd.key
RUN pacman-key --init && \
    pacman-key --populate archlinux && \
    pacman-key --recv-key 3056513887B78AEB --keyserver keyserver.ubuntu.com && \
    pacman-key --lsign-key 3056513887B78AEB && \
    pacman -U --noconfirm 'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-keyring.pkg.tar.zst' && \
    pacman-key --populate chaotic && \
    printf '[options]\nArchitecture = auto\nSigLevel = Optional TrustAll\n[system]\nServer = https://mirrors.dotsrc.org/artix-linux/repos/$repo/os/$arch\nServer = https://mirror.pascalpuffke.de/artix-linux/$repo/os/$arch\n' > /tmp/artix-bootstrap.conf && \
    pacman --config /tmp/artix-bootstrap.conf -Sy --noconfirm artix-keyring && \
    rm -f /tmp/artix-bootstrap.conf && \
    pacman-key --populate artix && \
    pacman-key --add /tmp/lsd.key && \
    pacman-key --lsign-key ACED28D796B1606F89CCB0C71BE789704B4B4D36 && \
    rm -f /tmp/lsd.key && \
    rm -rf /var/cache/pacman/pkg/*

WORKDIR /build

ENTRYPOINT ["/bin/bash"]
