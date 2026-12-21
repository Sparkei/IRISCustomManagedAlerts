# Open Exchange listing draft

**Name**  
Managed Alert Worklist for InterSystems IRIS

**Short description**  
Search, assign and close Managed Alerts from a single worklist, with a Docker demo and synthetic alerts.

**Full description**  
Investigating a recurring integration error often starts with finding the right alerts. Managed Alert Worklist lets you search by source or message, review alert details, assign selected alerts, and close the ones you’ve resolved with a reason. The worklist remembers the grid filters when it refreshes and asks for a second confirmation when a selection covers every loaded open alert.

The application is written in ObjectScript and uses native InterSystems Managed Alerts. It runs as an authenticated CSP application. The repository includes a Docker Compose demo for IRIS for Health Community Edition and a walkthrough using synthetic alerts.

**InterSystems technology**  
InterSystems IRIS for Health. For the Docker demo, use an interoperability-capable image.

**Suggested tags**  
ObjectScript, Interoperability, Managed Alerts, Docker

**Repository fields**  
Use the GitHub or GitLab repo URL. Link the README as documentation, add the Community article URL if you publish one and set the licence URL once the source owner has approved the licence. The app icon is in `web/images/alert-manager.svg`. The screenshot in `examples/worklist-preview.png` uses synthetic data.

The [InterSystems submission guide](https://docs.openexchange.intersystems.com/apps/submit/) explains the repository fields and approval workflow.
