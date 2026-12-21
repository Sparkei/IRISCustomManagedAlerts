# Triage and close Managed Alerts in InterSystems IRIS

As part of managing and IRIS / Healthconnect instance we often use "Managed Alerts" to help us manage this. 
We used to use some inbuilt "bulk close" functions via terminal or a simple csp page. 

Instead recently we have had more time and built a more fledged page to manage the alerts to see more information than the default page, autoassign filter and close more to focus on the key alerts. 


![Managed Alert Worklist showing two synthetic timeout alerts and one selected alert](https://raw.githubusercontent.com/Sparkei/IRISCustomManagedAlerts/8c36469/examples/worklist-preview.png)

## A quick example

Search for `Demo.LabOutbound` in the demo. It has two synthetic alerts for the same simulated lab result timeout.

1. Open one of the alerts to check the message and the source. In the IRIS demo, follow its Session ID to inspect the HL7 exchange.
2. Tick one row and choose **Close selected**. The confirmation shows how many alerts you are closing and lists the alert IDs.
3. Enter a reason and confirm. You can still see the other alert under the same filter.

You can also use **Assign to me** to pick up an alert, or **Assign to** to hand it to another eligible operator.

## Two ways to close alerts

**Close selected** sends the IDs you reviewed. The server checks that an alert is still open and that it can be updated in your scope. If the selection covers every loaded open alert, the page asks for a second confirmation with the count.

**Bulk close by criteria** uses the native Managed Alerts bulk-close operation. It uses the source, owner, age and message criteria you enter in the dialog. Those criteria can match alerts beyond the rows loaded in the grid, so the dialog shows the scope before you confirm.

## Try it in IRIS

The repository includes a Docker Compose setup for IRIS for Health Community Edition. The example production sends synthetic ADT, ORM, ORU and SIU messages to local simulators. The examples include negative ACKs, missing HL7 fields, duplicate orders and simulated MLLP failures. The installer checks that the 128 seeded alerts are backed by distinct message sessions. The sample production stops after seeding.

From the repository root, run `docker compose up --build -d`. On your Docker host, open `http://127.0.0.1:52783/csp/alert-worklist/Sites.AlertManager.Home.cls`. The README covers login and installation on an existing IRIS instance. [Source and setup on GitHub](https://github.com/Sparkei/IRISCustomManagedAlerts)

