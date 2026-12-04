FROM ubuntu:22.04

# Install required packages without interactive prompts
#RUN apt-get update && \
#    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
#    fortune-mod \
#    cowsay \
#    netcat-openbsd && \
#    rm -rf /var/lib/apt/lists/*


RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    fortune-mod \
    fortunes-min \
    cowsay \
    netcat-openbsd && \
    rm -rf /var/lib/apt/lists/*

# Add /usr/games to PATH so cowsay and fortune can be found by the script
ENV PATH="/usr/games:${PATH}"

# Set working directory
WORKDIR /app

# Copy the application script
COPY wisecow.sh .

# Ensure the script is executable
RUN chmod +x wisecow.sh

# Expose the application port
EXPOSE 4499

# Run the application
CMD ["./wisecow.sh"]
