ARG BASE
FROM ${BASE}
COPY --chown=1000:1000 extension/ /tmp/paperless-extension/
RUN ruby /tmp/paperless-extension/install.rb && ruby /tmp/paperless-extension/test.rb
