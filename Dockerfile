FROM ubuntu:26.04 AS base

RUN apt-get update && \
    apt-get install -y --no-install-recommends sudo && \
    useradd -G sudo judge0 && \
    echo 'judge0 ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/judge0 && \
    chmod 0440 /etc/sudoers.d/judge0 && \
    rm -rf /var/lib/apt/lists/*

FROM base AS build-base

RUN apt-get update && \
    apt-get install -y --no-install-recommends ca-certificates git gcc libc6-dev \
        libcap-dev libseccomp-dev make nix-bin pkg-config xz-utils && \
    rm -rf /var/lib/apt/lists/*

# Pin a commit from upstream master so every image uses the same sandbox.
ARG ISOLATE_REV=ab9bd12ab3679e6e9bd7cd9997a874c1511ff31d
RUN git init -q /tmp/isolate && \
    git -C /tmp/isolate fetch --depth 1 https://github.com/ioi/isolate "$ISOLATE_REV" && \
    git -C /tmp/isolate checkout --detach FETCH_HEAD && \
    test "$(git -C /tmp/isolate rev-parse HEAD)" = "$ISOLATE_REV" && \
    make -C /tmp/isolate -j4 isolate default.cf && \
    install -Dm4755 /tmp/isolate/isolate /image/usr/local/bin/isolate && \
    install -Dm644 /tmp/isolate/default.cf /image/usr/local/etc/isolate && \
    sed -i -e '/^subid_user =/d' -e 's/^# first_uid/first_uid/' -e 's/^# first_gid/first_gid/' \
        -e 's/^# num_boxes/num_boxes/' /image/usr/local/etc/isolate

ENV NIX_REMOTE=local
RUN mkdir -p /etc/nix && printf 'sandbox = false\nbuild-users-group =\nexperimental-features = nix-command\n' > /etc/nix/nix.conf && nix-store --init

FROM build-base AS recipes
ENV XDG_CACHE_HOME=/nix/var/cache
RUN apt-get update && apt-get install -y --no-install-recommends jq && rm -rf /var/lib/apt/lists/*
RUN getent group nixbld > /dev/null || groupadd --system nixbld
RUN for n in 1 2 3 4; do useradd -M -r -g nixbld -G nixbld -s /usr/sbin/nologin "judge0-build$n"; done && \
    sed -i 's/^build-users-group =$/build-users-group = nixbld/' /etc/nix/nix.conf
WORKDIR /build
COPY languages.json default.nix ./
COPY nix ./nix
COPY bin/install-languages /usr/local/bin/install-languages

FROM recipes AS cached
ARG LANGUAGE=all
RUN --mount=type=cache,target=/nix,sharing=locked \
    nix-store --init && install-languages "$LANGUAGE"

FROM recipes AS uncached
ARG LANGUAGE=all
RUN nix-store --init && install-languages "$LANGUAGE" && rm -rf /nix/store /nix/var

FROM base AS runtime
RUN apt-get update && \
    apt-get install -y --no-install-recommends libcap2 libseccomp2 unzip && \
    rm -rf /var/lib/apt/lists/* && mkdir -p /var/local/lib/isolate
USER judge0
CMD ["/bin/bash"]

FROM runtime AS test-image
COPY --from=uncached /image/ /

FROM runtime
COPY --from=cached /image/ /
