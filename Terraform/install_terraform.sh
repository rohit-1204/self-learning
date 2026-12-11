
#!/bin/bash

set -e

echo "=================================="
echo " Terraform Installation Script"
echo "=================================="

# Check root privileges
if [ "$EUID" -ne 0 ]; then
    echo "Please run using sudo."
    exit 1
fi

# Detect Linux OS
source /etc/os-release

echo "Detected OS: $PRETTY_NAME"
echo "Architecture: $(uname -m)"

case "$ID" in

    amzn)
        if [[ "$VERSION_ID" != "2023" ]]; then
            echo "Unsupported Amazon Linux version."
            exit 1
        fi

        echo "Installing Terraform on Amazon Linux 2023..."

        dnf install -y dnf-plugins-core

        dnf config-manager --add-repo \
          https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo

        dnf install -y terraform
        ;;

    ubuntu)
        echo "Installing Terraform on Ubuntu..."

        apt-get update
        apt-get install -y gnupg software-properties-common

        wget -O- https://apt.releases.hashicorp.com/gpg \
          | gpg --dearmor \
          -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

        gpg --no-default-keyring \
          --keyring /usr/share/keyrings/hashicorp-archive-keyring.gpg \
          --fingerprint

        echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(. /etc/os-release && echo "$VERSION_CODENAME") main" \
          > /etc/apt/sources.list.d/hashicorp.list

        apt-get update
        apt-get install -y terraform
        ;;

    debian)
        echo "Installing Terraform on Debian..."

        apt-get update
        apt-get install -y gnupg wget

        wget -O- https://apt.releases.hashicorp.com/gpg \
          | gpg --dearmor \
          -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

        echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(. /etc/os-release && echo "$VERSION_CODENAME") main" \
          > /etc/apt/sources.list.d/hashicorp.list

        apt-get update
        apt-get install -y terraform
        ;;

    *)
        echo "Unsupported Linux distribution: $ID"
        exit 1
        ;;
esac

echo "=================================="
echo " Terraform Installation Complete"
echo "=================================="

terraform version
