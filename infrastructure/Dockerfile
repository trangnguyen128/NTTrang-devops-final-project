FROM debian:trixie-slim

ARG TERRAFORM_VERSION=1.17.2
ARG AWS_CLI_VERSION=2.42.5

ENV DEBIAN_FRONTEND=noninteractive
ENV AWS_PAGER=""

# Install dependencies and Ansible
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    unzip \
    git \
    jq \
    openssh-client \
    python3 \
    ansible-core \
    less \
    && rm -rf /var/lib/apt/lists/*

# Install Terraform
RUN cd /tmp && \
    curl -fsSLO https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip && \
    curl -fsSLO https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_SHA256SUMS && \
    grep "terraform_${TERRAFORM_VERSION}_linux_amd64.zip$" terraform_${TERRAFORM_VERSION}_SHA256SUMS | sha256sum -c - && \
    unzip terraform_${TERRAFORM_VERSION}_linux_amd64.zip terraform -d /usr/local/bin && \
    rm -f terraform_*

# Install AWS CLI
RUN curl -fsSL \
    "https://awscli.amazonaws.com/awscli-exe-linux-x86_64-${AWS_CLI_VERSION}.zip" \
    -o /tmp/awscliv2.zip && \
    unzip -q /tmp/awscliv2.zip -d /tmp && \
    /tmp/aws/install && \
    rm -rf /tmp/aws /tmp/awscliv2.zip

# Verify installation
RUN terraform version && \
    aws --version && \
    ansible --version

WORKDIR /workspace

CMD ["sleep", "infinity"]