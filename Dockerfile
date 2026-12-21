ARG IRIS_IMAGE=containers.intersystems.com/intersystems/irishealth-community:2026.2
FROM ${IRIS_IMAGE}

COPY --chown=irisowner:irisowner src/ /opt/alert-worklist/src/
COPY --chown=irisowner:irisowner web/ /opt/alert-worklist/web/
COPY --chown=irisowner:irisowner examples/production/ /opt/alert-worklist/examples/production/
COPY --chown=irisowner:irisowner examples/Seed.cls /opt/alert-worklist/examples/Seed.cls
COPY --chown=irisowner:irisowner docker/ /opt/alert-worklist/docker/

RUN set -eu; \
    install_log=/tmp/alert-worklist-install.log; \
    messages_log="${ISC_PACKAGE_INSTALLDIR:-/usr/irissys}/mgr/messages.log"; \
    show_iris_log() { \
        if [ -r "$messages_log" ]; then \
            printf '\n--- IRIS messages.log (last 100 lines) ---\n'; \
            tail -n 100 "$messages_log"; \
        else \
            printf '\nIRIS messages log unavailable at %s\n' "$messages_log"; \
        fi; \
    }; \
    fail_stage() { \
        status="$1"; shift; \
        printf '\nFAILED: %s (exit %s)\n' "$*" "$status" >&2; \
        show_iris_log; \
        exit "$status"; \
    }; \
    printf '\n[1/4] Start IRIS\n'; \
    iris start IRIS || fail_stage "$?" 'iris start IRIS'; \
    trap 'iris stop IRIS quietly >/dev/null 2>&1 || true' 0; \
    printf '\n[2/4] Compile and seed the worklist\n'; \
    iris session IRIS -U USER < /opt/alert-worklist/docker/install.iris > "$install_log" 2>&1 \
        || { status="$?"; cat "$install_log"; fail_stage "$status" 'iris session IRIS -U USER'; }; \
    cat "$install_log"; \
    printf '\n[3/4] Check the installer completion marker\n'; \
    grep -Fxq 'ALERT_WORKLIST_INSTALL_OK' "$install_log" \
        || fail_stage "$?" 'installer did not report ALERT_WORKLIST_INSTALL_OK'; \
    printf '\n[4/4] Stop IRIS cleanly\n'; \
    iris stop IRIS quietly || fail_stage "$?" 'iris stop IRIS quietly'; \
    trap - 0; \
    rm "$install_log"
