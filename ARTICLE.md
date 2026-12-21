# A Managed Alerts Worklist for InterSystems IRIS

When an endpoint times out repeatedly, several alerts can describe the same problem. During triage I want to find those alerts, check which ones I’ve investigated, and close them together with a reason. I also want to keep investigating alerts from another source without losing my place in the worklist.

This ObjectScript worklist sits on top of native InterSystems Managed Alerts. It’s a CSP page with a searchable grid, message details and actions for assigning or closing alerts.

![Two synthetic alerts from the same source with one selected](examples/worklist-preview.png)

## Try it with two timeout alerts

The Docker example starts with 128 synthetic alerts. Open the worklist and type `Demo.LabOutbound` into **Search loaded alerts**. Two timeout alerts appear.

Open a message to check the details. Tick one of the two rows and choose **Close selected**. The confirmation shows one selected alert and its ID. Enter a reason such as `Demo timeout reviewed` and confirm. The second timeout stays open and the grid keeps the filter.

To see the all-loaded safeguard, clear the search, choose **Select all matches** and then **Close selected**. After you enter a reason, there’s a second confirmation that gives the count of loaded open alerts. Cancel it to keep the remaining alerts open.

## How the two close actions work

**Close selected** submits the reviewed IDs in batches. The backend checks each alert’s state and ownership before updating it through the native Managed Alerts API. This lets the worklist report alerts that changed while someone was reviewing them.

**Bulk close by criteria** is a separate action. It passes source, owner, age and message criteria to the native bulk-close command. Those criteria can match alerts beyond the loaded grid. In the demo, choose source `Demo.ResultsQueue`, owner **Unassigned**, text `Queue threshold` and Days to keep `-1` to close the single synthetic queue alert.

## Run the demo

From the source repository, run `docker compose up --build -d` and open [the local worklist](http://127.0.0.1:52783/csp/alert-worklist/Sites.AlertManager.Home.cls). The README covers login and manual installation. The demo walkthrough lists the sample filters and expected counts.

The worklist uses the IRIS permissions of the signed-in operator. On an existing test production, a Session ID also opens Visual Trace, and a recognised transform error links to the DTL editor.
