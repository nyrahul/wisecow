
# Use Ubuntu as the base image
FROM ubuntu:24.04

# Prevent interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Add /usr/games to PATH for cowsay and fortune
ENV PATH="/usr/games:${PATH}"

# Install required dependencies
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        bash \
        netcat-openbsd \
        cowsay \
        fortune-mod \
        fortunes \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root application user
RUN useradd --create-home --shell /usr/sbin/nologin appuser

# Set working directory
WORKDIR /app

# Copy the shell script into the container
COPY wisecow.sh /app/wisecow.sh

RUN sed -i 's/\r$//' /app/wisecow.sh

# Give execution permission
RUN chmod +x /app/wisecow.sh && \
    chown appuser:appuser /app/wisecow.sh /app

# Switch to non-root user
USER appuser

# Document the application port
EXPOSE 4499

# Start the application
CMD ["/app/wisecow.sh"]
