# zjt container image.
#
# Build:  docker build -t zjt:latest .
# Run:    docker run --rm -it -v "$PWD/zjt-data:/data" zjt:latest
#
# Everything the CLI needs at runtime is installed here: bash, coreutils, git
# (event sync), ssh (peers), tmux and screen (layout).
FROM alpine:3.20

RUN apk add --no-cache \
      bash coreutils git openssh-client tmux screen jq python3 tzdata \
    && rm -rf /var/cache/apk/*

WORKDIR /opt/zjt
COPY . .
RUN chmod +x bin/zjt libexec/* scripts/install.sh tests/run.sh \
    && ln -sf /opt/zjt/bin/zjt /usr/local/bin/zjt

# One volume holds config, state and data. SSH keys for peers are expected at
# /root/.ssh (mount them read-only).
ENV ZJT_CONFIG_DIR=/data/config \
    ZJT_STATE_DIR=/data/state \
    ZJT_DATA_DIR=/data/data \
    ZJT_LANG=en

VOLUME ["/data"]

ENTRYPOINT ["zjt"]
CMD ["-h"]