# Container de compilação da ISO do LSD_OS
FROM archlinux:base

RUN pacman -Syu --noconfirm \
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
# Todos os repositórios externos são validados com fingerprints fixos e SigLevel = Required DatabaseOptional.
COPY lsd.key /tmp/lsd.key
RUN pacman-key --init && \
    pacman-key --populate archlinux && \
    pacman-key --recv-keys \
        EF925EA60F33D0CB85C44AD13056513887B78AEB \
        0A3EB6BB142C56653300420C1247D995F165BBAC \
        --keyserver hkps://keyserver.ubuntu.com && \
    pacman-key --lsign-key EF925EA60F33D0CB85C44AD13056513887B78AEB && \
    pacman-key --lsign-key 0A3EB6BB142C56653300420C1247D995F165BBAC && \
    printf '[options]\nArchitecture = auto\nSigLevel = Required DatabaseOptional\n[system]\nServer = https://mirrors.dotsrc.org/artix-linux/repos/$repo/os/$arch\nServer = https://mirror.pascalpuffke.de/artix-linux/$repo/os/$arch\n[chaotic-aur]\nServer = https://cdn-mirror.chaotic.cx/$repo/$arch\nServer = https://geo-mirror.chaotic.cx/$repo/$arch\n' > /tmp/bootstrap-repos.conf && \
    pacman --config /tmp/bootstrap-repos.conf -Sy --noconfirm artix-keyring chaotic-keyring && \
    rm -f /tmp/bootstrap-repos.conf && \
    pacman-key --populate artix chaotic && \
    pacman-key --add /tmp/lsd.key && \
    pacman-key --lsign-key ACED28D796B1606F89CCB0C71BE789704B4B4D36 && \
    rm -f /tmp/lsd.key && \
    gpgconf --homedir /etc/pacman.d/gnupg --kill all || true && \
    rm -rf /var/cache/pacman/pkg/*

WORKDIR /build

ENTRYPOINT ["/bin/bash"]
