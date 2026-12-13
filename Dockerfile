FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    cowsay fortune-mod fortunes-min socat \
    && rm -rf /var/lib/apt/lists/*
ENV PATH="/usr/games:${PATH}"
COPY --chmod=0555 wisecow.sh /app/wisecow.sh
WORKDIR /tmp
USER 10001:10001
EXPOSE 4499
CMD ["bash", "/app/wisecow.sh"]
