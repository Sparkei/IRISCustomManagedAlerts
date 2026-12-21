# Managed Alert Worklist for InterSystems IRIS

Filter open Managed Alerts, assign them to an operator, and close selected alerts with an action reason. The worklist is a CSP page backed by ObjectScript and the namespace’s native Managed Alerts. DataTables and ColumnControl are served with the application.

![Worklist filtered to two synthetic timeout alerts](examples/worklist-preview.png)

## Run the Docker demo

You need Docker with the Compose plugin and access to the InterSystems Container Registry. The default base image is InterSystems IRIS for Health Community Edition 2026.2. The Docker build enables interoperability in the container’s `USER` namespace, compiles the worklist, creates an authenticated web application and inserts 128 synthetic Managed Alerts.

From the repository root, run:

```sh
docker compose up --build -d
docker compose logs -f iris
```

Wait for IRIS to start, then open [the worklist](http://127.0.0.1:52783/csp/alert-worklist/Sites.AlertManager.Home.cls). Use the fresh Community Edition login `_SYSTEM` with the initial password `SYS` and follow the password change prompt. If needed, complete the first login at [the Management Portal](http://127.0.0.1:52783/csp/sys/%25CSP.Portal.Home.zen), then reopen the worklist. Compose publishes only the local web port. Set `WORKLIST_PORT` in a local `.env` file if port 52783 is in use. Set `IRIS_IMAGE` there if your platform needs a different compatible tag.

See [demo walkthrough](examples/README.md) for the exact filters, expected counts and close-confirmation examples. The [in-app guide](web/documentation/alertManager.html) covers the rest of the worklist.

## Install on an existing IRIS instance

1. Choose an interoperability-enabled namespace and import and compile both classes under [src/](src/). These are the standalone versions of `Sites.AlertManager.Home` and `Sites.AlertManager.Worklist`. If those classes already exist in your target namespace, compare the source before importing.
2. Configure an authenticated CSP web application for the namespace. To serve the static assets through the application, point its physical path at the contents of [web/](web/), enable subdirectories, and enable static file serving. When restricting runnable classes, permit `Sites.AlertManager.Home`. If you serve assets from a separate same-origin path, set `ASSETBASEURL` in `Home.cls` to that path with a trailing slash.
3. Create the custom resource `AlertManager_Access` and grant Use through an application user role. Grant the relevant Managed Alerts privileges below. The login also needs the appropriate namespace data access and permission to select from `Ens_Alerting.ManagedAlert`.
4. Open `Sites.AlertManager.Home.cls` under the configured application URL. Set `TRACEPORTALROOT` to the Portal path prefix before the lowercase namespace, such as `/csp/healthshare/` or `/csp/`. An empty value disables the Visual Trace and DTL links. Portal links still use the operator’s Portal permissions.
5. Verify read-only and write access with representative accounts and disposable alerts in a test namespace.

| Permission | Worklist access |
| --- | --- |
| `AlertManager_Access:U` and `%Ens_Alerts:READ` | List alerts assigned to the current user and unassigned alerts |
| `%Ens_Alerts:WRITE` | Assign or close alerts in the user's permitted scope |
| `%Ens_AlertAdministration:USE` | Include alerts assigned to other users |

**Close selected** sends the reviewed alert IDs. It asks twice if every loaded open alert is selected. **Bulk close by criteria** calls the namespace’s native managed-alert operation and can include alerts outside the loaded results. Its separate criteria are shown before submission.

## Source layout

- `src/` contains the two ObjectScript application classes.
- `web/` contains CSS, JavaScript, the icon, the user guide and pinned table libraries.
- `examples/` contains the seed class and demo walkthrough.
- `docker/` contains the ObjectScript installer used by the Docker build.

See [third-party notices](web/vendor/THIRD-PARTY-NOTICES.txt) for the bundled libraries.
