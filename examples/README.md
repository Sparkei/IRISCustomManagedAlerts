# Worklist demo

Start from a freshly built demo container. The worklist opens with 128 open alerts, with 100 entries on the first page. Each alert is a synthetic record in the container’s native Managed Alerts table.

| Example | Steps | Expected result |
| --- | --- | --- |
| Search and review | Enter `Demo.LabOutbound` in **Search loaded alerts**. Click an alert’s message. | Two timeout alerts. The details show the source, message and times. |
| Close one filtered alert | With that search active, tick one row and choose **Close selected**. Check the ID and count in the dialog. Enter `Demo timeout reviewed` and confirm. | One closed. The other timeout remains visible in the same filter. Clear the search to see the remaining open alerts. |
| Assign to yourself | Search for `Demo.ImagingInbound`. Select its row and choose **Assign to me**. | One assigned to the signed-in user. |
| Preview the all-loaded confirmation | Clear the search and selection. Choose **Select all matches**, then **Close selected**. Enter `Demo confirmation check` and click the close button. Cancel the second prompt. | Both prompts identify the loaded-alert scope. Cancelling the second keeps the open alerts in the worklist. |
| Close by criteria | Clear the search and selection. Open **Bulk close by criteria**, use source `Demo.ResultsQueue`, owner **Unassigned**, message match **Contains**, text `Queue threshold`, Days to keep `-1`, and reason `Demo queue reviewed`. | One closed. This uses the native criteria command. |

The seed rows have no message sessions or DTL classes. To try those links, use a test namespace with Managed Alerts from a real test production. To exercise **Assign to**, set up an additional eligible IRIS alert owner using the native Managed Alerts configuration.

To discard the container and restore the seeded rows, run `docker compose down` and then `docker compose up -d` from this demo checkout. The demo keeps changes in the container’s writable layer.
