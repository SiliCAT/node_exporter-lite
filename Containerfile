FROM docker.io/nimlang/nim:2.2.14 AS builder
RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y \
      musl musl-dev musl-tools --no-install-recommends

WORKDIR /app
ARG RECIPE=minimal
ARG TARGET_ARCH=native
COPY toolchains/ toolchains/
RUN if [ "$TARGET_ARCH" = armv5 ]; then \
      DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends curl ca-certificates xz-utils && \
      sh toolchains/armv5.sh; \
    fi
COPY core/ core/
COPY collectors/ collectors/
COPY recipes/ recipes/

# A recipe owns its compiler entry point and output.
RUN case "$RECIPE" in ''|*[!a-zA-Z0-9_-]*) exit 1 ;; esac && \
    test -f "recipes/$RECIPE/recipe.sh" && \
    sh "recipes/$RECIPE/recipe.sh" /out && \
    test -x /out/node_exporter

FROM scratch AS binary
COPY --from=builder /out/node_exporter /node_exporter

FROM scratch
COPY --from=binary /node_exporter /node_exporter
COPY LICENSE /LICENSE
ENTRYPOINT ["/node_exporter"]
