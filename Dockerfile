# Use Ubuntu as the base image
FROM ubuntu:24.04

# Prevent interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Add /usr/games to PATH for cowsay and fortune
ENV PATH="/usr/games:${PATH}"

# Install required dependencies and apply base-image security updates
RUN apt-get update && \
    apt-get upgrade -y --no-install-recommends && \
    apt-get install -y --no-install-recommends \
        bash \
        netcat-openbsd \
        cowsay \
        fortune-mod \
        fortunes \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root application user with an explicit numeric UID/GID
RUN groupadd --gid 10001 appgroup && \
    useradd --uid 10001 --gid 10001 --create-home --shell /usr/sbin/nologin appuser

# Set working directory
WORKDIR /app

# Copy the shell script into the container
COPY wisecow.sh /app/wisecow.sh

RUN sed -i 's/\r$//' /app/wisecow.sh

# Give execution permission
RUN chmod +x /app/wisecow.sh && \
    chown appuser:appgroup /app/wisecow.sh /app

# Switch to the numeric non-root user
USER 10001:10001

# Document the application port
EXPOSE 4499

# Start the application
CMD ["/app/wisecow.sh"]
