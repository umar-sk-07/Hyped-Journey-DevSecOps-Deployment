#!/bin/bash
set -e

sudo su
# 1. Update system
dnf update -y

# 2. Install Docker
dnf install -y docker
systemctl start docker
systemctl enable docker

# 3. Install Java 21 (required for Jenkins)
dnf install -y fontconfig java-21-amazon-corretto-devel

# 4. Add Jenkins repository and GPG key
wget -O /etc/yum.repos.d/jenkins.repo \
    https://pkg.jenkins.io/redhat-stable/jenkins.repo
rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key

# 5. Install and start Jenkins
dnf install -y jenkins
systemctl enable jenkins
systemctl start jenkins

# 6. Add ec2-user and jenkins to docker group
# (jenkins user needs docker access for pipeline builds)
usermod -aG docker ec2-user
usermod -aG docker jenkins

# 7. Install kubectl
curl -LO "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
mv kubectl /usr/local/bin/kubectl

# 8. Install Trivy (container image vulnerability scanner)
cat <<EOF > /etc/yum.repos.d/trivy.repo
[trivy]
name=Trivy repository
baseurl=https://aquasecurity.github.io/trivy-repo/rpm/releases/\$basearch/
gpgcheck=1
enabled=1
gpgkey=https://aquasecurity.github.io/trivy-repo/rpm/public.key
EOF
dnf install -y trivy

# 9. Restart Docker to apply group changes
systemctl restart docker

sudo dnf install git -y