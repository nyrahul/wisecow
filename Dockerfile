FROM debian:bookworm-slim

ENV PATH="/usr/games:${PATH}"

RUN apt-get update \
    && apt-get install -y --no-install-recommends bash cowsay fortune-mod netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY wisecow.sh ./wisecow.sh
RUN chmod 0555 ./wisecow.sh

USER 10001:10001
EXPOSE 4499
ENTRYPOINT ["./wisecow.sh"]
