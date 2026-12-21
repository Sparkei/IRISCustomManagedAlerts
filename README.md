# Managed Alert Worklist for InterSystems IRIS

Filter open Managed Alerts, assign them to an operator, and close selected alerts with an action reason. The worklist is a CSP page backed by ObjectScript and the namespace’s native Managed Alerts. DataTables and ColumnControl are served with the application.

![Worklist filtered to two synthetic timeout alerts](examples/worklist-preview.png)

## Try the browser demo

The [browser demo]([demo/index.html]([https://sparkei.github.io/IRISCustomManagedAlerts/demo/](https://sparkei.github.io/IRISCustomManagedAlerts/demo/))) lets you try the worklist with synthetic alerts. Select **Demo.LabOutbound** above the grid to find two sample alerts. Tick one, choose **Close selected**, and confirm to see the other alert stay in the list. **Reset demo** restores the sample data.

For an Open Exchange demo link, serve the repository on a static host and use the public `/demo/` URL. The demo uses assets from the sibling `web/` directory.

## Run the Docker demo

You need Docker with the Compose plugin and access to the InterSystems Container Registry. The default image is InterSystems IRIS for Health Community Edition 2026.2.

The build enables interoperability in the container’s `USER` namespace and runs 128 synthetic HL7 messages through a local sample production. The examples include ADT, ORM, ORU and SIU messages, negative ACKs, missing fields and simulated delivery failures. Each Managed Alert gets a Session ID from the HL7 exchange. The sample production stops after seeding.

Run these commands from the repository root.

```sh
docker compose --progress plain build iris &&
docker compose up -d
```

Look for `DEMO_TRACE_SESSIONS=128` in the build output. The installer checks that the seeded alerts have 128 distinct sessions in the native message headers. If the build fails, the Dockerfile labels the failed stage and prints the last 100 lines of the IRIS messages log when available.

Once `docker compose ps` shows `iris` is up, open the [local worklist](http://127.0.0.1:52783/csp/alert-worklist/Sites.AlertManager.Home.cls). For the first Community Edition sign-in, use `_SYSTEM` and the initial password `SYS`, then follow the password change prompt. If the worklist does not open the first sign-in page, use the [Management Portal](http://127.0.0.1:52783/csp/sys/%25CSP.Portal.Home.zen), then reopen the worklist.

Search for **Demo.LabOutbound**. The Docker seed includes two ORU alerts with simulated MLLP timeouts. Click a **Session ID** to open Visual Trace. See the [demo walkthrough](examples/README.md) for other examples and expected results.

Compose publishes the web port on loopback. Set `WORKLIST_PORT` in a local `.env` if 52783 is in use. Set `IRIS_IMAGE` there if you need another compatible image tag.

### Run it from GitHub Codespaces

1. Open the repository in a Codespace and run the same build and startup commands in its terminal.
2. In **Ports**, forward **52783** and leave its visibility **Private**. Open the forwarded address.
3. Append `/csp/alert-worklist/Sites.AlertManager.Home.cls` to that address.

If a Session ID opens the wrong Portal path, check the namespace’s Portal URL and set `TRACEPORTALROOT` as described below. For example, a Portal at `/csp/user/` uses `TRACEPORTALROOT = "/csp/"`. The worklist adds the namespace to that prefix.

## Install on an existing IRIS instance

1. Choose an interoperability-enabled namespace and import and compile both classes under [src/](src/). These are the standalone versions of `Sites.AlertManager.Home` and `Sites.AlertManager.Worklist`. If those classes already exist in your target namespace, compare the source before importing.
2. Configure an authenticated CSP web application for the namespace. To serve the static assets through the application, point its physical path at the contents of [web/](web/), enable subdirectories, and enable static file serving. When restricting runnable classes, permit `Sites.AlertManager.Home`. If you serve assets from a separate same-origin path, set `ASSETBASEURL` in `Home.cls` to that path with a trailing slash.
3. Create the custom resource `AlertManager_Access` and grant Use through an application user role. Grant the relevant Managed Alerts privileges below. The login also needs the appropriate namespace data access and permission to select from `Ens_Alerting.ManagedAlert`.
4. Open `Sites.AlertManager.Home.cls` under the configured application URL. The Visual Trace link uses `/csp/healthshare/` by default. If your deployment uses a different URL, set `TRACEPORTALROOT` to the Portal path prefix before the lowercase namespace, such as `/csp/healthshare/` or `/csp/`. An empty value disables the Visual Trace and DTL links. Portal links still use the operator’s Portal permissions.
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
- `examples/` contains the seed class, sample production and demo walkthrough.
- `docker/` contains the ObjectScript installer used by the Docker build.
- `demo/` contains the static browser demo.

See [third-party notices](web/vendor/THIRD-PARTY-NOTICES.txt) for the bundled libraries.
