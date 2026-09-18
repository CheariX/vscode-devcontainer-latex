# syntax=docker/dockerfile:1

# Muss zur Version passen, die die installierte LTeX+ Extension erwartet.
# LTeX+ 15.7.1 -> ltex-ls-plus 18.7.0
# siehe DependencyManager._toBeDownloadedLtexLsVersion in vscode-ltex-plus
ARG LTEX_LS_VERSION=18.7.0

FROM alpine:latest AS downloader
ARG TARGETARCH
ARG LTEX_LS_VERSION

RUN apk add --no-cache curl

RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) ARCH=x64 ;; \
      arm64) ARCH=aarch64 ;; \
      *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o /tmp/ltex.tar.gz \
      "https://github.com/ltex-plus/ltex-ls-plus/releases/download/${LTEX_LS_VERSION}/ltex-ls-plus-${LTEX_LS_VERSION}-linux-${ARCH}.tar.gz"; \
    mkdir -p /opt/ltex; \
    tar -xzf /tmp/ltex.tar.gz -C /opt/ltex --strip-components=2 --no-same-owner; \
    rm /tmp/ltex.tar.gz; \
    test -x /opt/ltex/bin/ltex-ls-plus


FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

RUN apt-get update \
    && export DEBIAN_FRONTEND=noninteractive \
    && apt-get -y install --no-install-recommends \
        biber \
        curl \
        git \
        git-lfs \
        hunspell \
        hunspell-de-de \
        hunspell-en-us \
        hunspell-tools \
        inkscape \
        latexmk \
        libhunspell-dev \
        lmodern \
        locales \
        make \
        neovim \
        pandoc \
        procps \
        python3-pip \
        python3-pygments \
        texlive \
        texlive-bibtex-extra \
        texlive-extra-utils \
        texlive-fonts-extra \
        texlive-lang-english \
        texlive-lang-german \
        texlive-latex-extra \
        texlive-science \
        texlive-xetex \
    && rm -rf /var/lib/apt/lists/*

# ltex-ls-plus inkl. gebuendeltem JDK 21 und allen LanguageTool-Sprachen
COPY --from=downloader --chown=root:root /opt/ltex /opt/ltex
ENV PATH="/opt/ltex/bin:${PATH}"
RUN ltex-ls-plus --version

# Machine-Settings des VS Code Servers vorbelegen, damit die LTeX+ Extension
# den Server im Image findet und nicht selbst ~300 MB nachlaedt - auch dann,
# wenn ein Projekt nur das fertige Image nutzt und die Einstellung nicht in
# seiner devcontainer.json stehen hat.
RUN set -eux; \
    for d in .vscode-server .vscode-server-insiders; do \
      mkdir -p "/home/vscode/${d}/data/Machine"; \
      printf '%s\n' '{' '  "ltex.ltex-ls.path": "/opt/ltex"' '}' \
        > "/home/vscode/${d}/data/Machine/settings.json"; \
    done; \
    chown -R vscode:vscode /home/vscode/.vscode-server /home/vscode/.vscode-server-insiders

WORKDIR /workspaces