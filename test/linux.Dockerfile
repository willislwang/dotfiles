# A fresh Linux machine with nothing but sudo and a user who can use it.
ARG IMAGE
FROM ${IMAGE}
COPY extra-ca/ /tmp/extra-ca/
RUN set -e; \
  if command -v apt-get >/dev/null; then \
    apt-get update && apt-get install -y --no-install-recommends ca-certificates sudo && rm -rf /var/lib/apt/lists/*; \
  elif command -v dnf >/dev/null; then \
    dnf install -y sudo && dnf clean all; \
  elif command -v apk >/dev/null; then \
    apk add --no-cache ca-certificates sudo; \
  fi; \
  if ls /tmp/extra-ca/*.crt >/dev/null 2>&1; then \
    if [ -d /etc/pki/ca-trust/source/anchors ]; then \
      cp /tmp/extra-ca/*.crt /etc/pki/ca-trust/source/anchors/ && update-ca-trust; \
    else \
      cp /tmp/extra-ca/*.crt /usr/local/share/ca-certificates/ && update-ca-certificates; \
    fi; \
  fi; \
  if command -v useradd >/dev/null; then useradd -m -s /bin/sh tester; else adduser -D -s /bin/sh tester; fi; \
  echo 'tester ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/tester
USER tester
WORKDIR /home/tester
