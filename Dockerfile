ARG BASE=ghcr.io/we-promise/sure:2026.12.9
FROM ${BASE}
COPY --chown=1000:1000 extension/ /tmp/paperless-extension/
RUN ruby /tmp/paperless-extension/install.rb && ruby /tmp/paperless-extension/test.rb
