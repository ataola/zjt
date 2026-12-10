# zjt container image.
#
# Build:  docker build -t zjt:latest .
# Run:    docker run --rm -it -v "$PWD/zjt-data:/data" zjt:latest
# Web:    docker run --rm -p 8787:8787 zjt:latest serve --demo --bind 0.0.0.0

# Build the optional web view first (static Go, no cgo).
FROM golang:1.19-alpine AS serve
WORKDIR /src
COPY extensions/serve/go.mod ./
COPY extensions/serve/*.go ./
COPY extensions/serve/static ./static
RUN CGO_ENABLED=0 go build -trimpath -ldflags "-s -w" -o /out/zjt-serve .

FROM alpine:3.25

RUN apk add --no-cache \
      bash coreutils git openssh-client tmux screen jq python3 tzdata \
    && rm -rf /var/cache/apk/*

WORKDIR /opt/zjt
COPY . .
COPY --from=serve /out/zjt-serve /opt/zjt/extensions/serve/zjt-serve-bin
RUN chmod +x bin/zjt libexec/* scripts/install.sh tests/run.sh extensions/serve/zjt-serve \
    && ln -sf /opt/zjt/bin/zjt /usr/local/bin/zjt

# One volume holds config, state and data. SSH keys for peers are expected at
# /root/.ssh (mount them read-only). The extension path exposes `zjt serve`.
ENV ZJT_CONFIG_DIR=/data/config \
    ZJT_STATE_DIR=/data/state \
    ZJT_DATA_DIR=/data/data \
    ZJT_EXTRA_PATH=/opt/zjt/extensions/serve \
    ZJT_LANG=en

VOLUME ["/data"]

ENTRYPOINT ["zjt"]
CMD ["-h"]