
#!/bin/bash

set -e

echo "=================================="
echo " Docker Installation Script"
echo "=================================="

# Check root privileges
if [ "$EUID" -ne 0 ]; then
    echo "Please run this script using sudo."
    exit 1
fi

# Load operating system details
source /etc/os-release

echo "Detected OS: $PRETTY_NAME"
echo "Architecture: $(uname -m)"

case "$ID" in

    amzn)
        if [[ "$VERSION_ID" == "2023" ]]; then
            echo "Installing Docker on Amazon Linux 2023..."

            dnf update -y
            dnf install -y docker

        else
            echo "Unsupported Amazon Linux version: $VERSION_ID"
            exit 1
        fi
        ;;

    ubuntu)
        echo "Installing Docker on Ubuntu..."

        apt-get update
        apt-get install -y ca-certificates curl

        install -m 0755 -d /etc/apt/keyrings

        curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
            -o /etc/apt/keyrings/docker.asc

        chmod a+r /etc/apt/keyrings/docker.asc

        CODENAME="${UBUNTU_CODENAME:-$VERSION_CODENAME}"

        cat > /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $CODENAME
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

        apt-get update

        apt-get install -y docker-ce docker-ce-cli \
            containerd.io docker-buildx-plugin docker-compose-plugin
        ;;

    debian)
        echo "Installing Docker on Debian..."

        apt-get update
        apt-get install -y ca-certificates curl

        install -m 0755 -d /etc/apt/keyrings

        curl -fsSL https://download.docker.com/linux/debian/gpg \
            -o /etc/apt/keyrings/docker.asc

        chmod a+r /etc/apt/keyrings/docker.asc

        cat > /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $VERSION_CODENAME
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

        apt-get update

        apt-get install -y docker-ce docker-ce-cli \
            containerd.io docker-buildx-plugin docker-compose-plugin
        ;;

    *)
        echo "Unsupported Linux distribution: $ID"
        echo "Currently supported: Amazon Linux 2023, Ubuntu and Debian."
        exit 1
        ;;
esac

# Start and enable Docker
systemctl enable docker
systemctl start docker

echo "=================================="
echo " Docker Installation Completed!"
echo "=================================="

# Verify installation
docker --version
systemctl is-active docker

echo "Running Docker test container..."
docker run hello-world

echo "Docker setup completed successfully!"
