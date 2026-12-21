ARG IRIS_IMAGE=containers.intersystems.com/intersystems/irishealth-community:2026.2
FROM ${IRIS_IMAGE}

COPY --chown=irisowner:irisowner src/ /opt/alert-worklist/src/
COPY --chown=irisowner:irisowner web/ /opt/alert-worklist/web/
COPY --chown=irisowner:irisowner examples/Seed.cls /opt/alert-worklist/examples/Seed.cls
COPY --chown=irisowner:irisowner docker/ /opt/alert-worklist/docker/

RUN iris start IRIS \
    && trap 'iris stop IRIS quietly' 0 \
    && { iris session IRIS -U USER < /opt/alert-worklist/docker/install.iris > /tmp/alert-worklist-install.log 2>&1 \
         || { cat /tmp/alert-worklist-install.log; exit 1; }; } \
    && cat /tmp/alert-worklist-install.log \
    && grep -Fx 'ALERT_WORKLIST_INSTALL_OK' /tmp/alert-worklist-install.log \
    && rm /tmp/alert-worklist-install.log \
    && iris stop IRIS quietly \
    && trap - 0
