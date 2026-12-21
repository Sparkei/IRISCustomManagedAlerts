"use strict";

(() => {
    const user = "Demo operator";
    const assignees = ["Demo analyst", "Demo engineer", user];
    const today = new Date();
    const dateAt = (offset, hour) => {
        const date = new Date(today);
        date.setDate(date.getDate() + offset);
        date.setHours(hour, 0, 0, 0);
        return date;
    };
    const timestamp = date => {
        const parts = [date.getFullYear(), date.getMonth() + 1, date.getDate(), date.getHours()];
        const [year, month, day, hour] = parts.map(part => String(part).padStart(2, "0"));
        return `${year}-${month}-${day} ${hour}:00:00`;
    };
    const alertRows = new Map();
    const examples = [
        ["Demo.LabOutbound", "MLLPTimeout: No application ACK within 30 seconds for the outbound lab result.", 0],
        ["Demo.LabOutbound", "MLLPTimeout: No application ACK within 30 seconds for the outbound lab result.", 0],
        ["Demo.ImagingInbound", "NegativeACK: Imaging rejected the order because the requested procedure code is unknown.", 0],
        ["Demo.ResultsQueue", "QueueBacklog: Results delivery paused after the outbound queue exceeded 500 messages.", 2],
        ["Demo.PASOutbound", "PatientIdentifierRejected: Receiving EPR could not match the assigning authority in PID-3.", 0],
        ["Demo.LabOrdersOutbound", "UnsupportedMessage: Destination does not accept this HL7 version for laboratory orders.", 1],
        ["Demo.ResultsRouter", "TransformFailure: OBX-2 has no configured value type mapping for the outbound result.", 2],
        ["Demo.AppointmentsOutbound", "ConnectionRefused: Scheduling endpoint refused the outbound MLLP connection.", 0],
        ["Demo.ResultsValidation", "HL7Validation: OBX-3 observation identifier is missing from the result message.", 1],
        ["Demo.PASInbound", "RoutingFailure: No destination is configured for the sending facility.", 0],
        ["Demo.ResultsDelivery", "RetryExhausted: Connection reset during outbound delivery and the retry limit was reached.", 3],
        ["Demo.OrdersValidation", "DuplicateOrder: An order already exists for the placer order number in ORC-2.", 0]
    ];
    for (let number = 1; number <= 128; number++) {
        const scenarioIndex = number <= 4 ? number - 1 : 4 + (number - 5) % 8;
        const [source, detail, age] = examples[scenarioIndex];
        const id = String(number);
        const message = `${detail} Control ID=DEMO-${id}`;
        const raisedAt = dateAt(-age, 8);
        const dueAt = dateAt(1 - age, 12);
        alertRows.set(id, {
            id, source, message, production: "Demo.HL7Production", sessionId: String(50000 + number),
            owner: number > 4 && number % 5 === 0 ? "Demo analyst" : "",
            raised: timestamp(raisedAt), due: timestamp(dueAt), lastAction: "",
            overdue: dueAt < today, escalation: number === 4 ? 1 : 0,
            raisedAt, dueAt, signature: "0", closed: false
        });
    }

    function matchesOwner(row, params) {
        switch (params.get("owner")) {
            case "mine": return row.owner === user;
            case "unassigned": return row.owner === "";
            case "named": return row.owner.toLowerCase() === params.get("ownerName")?.trim().toLowerCase();
            default: return true;
        }
    }

    function searchMatches(row, params) {
        if (!matchesOwner(row, params)) return false;
        const source = params.get("source")?.trim().toLowerCase() || "";
        const message = params.get("message")?.trim().toLowerCase() || "";
        const text = row.message.toLowerCase();
        if (!row.source.toLowerCase().includes(source)) return false;
        if (params.get("match") === "prefix" ? !text.startsWith(message) : !text.includes(message)) return false;
        switch (params.get("due")) {
            case "overdue": return row.overdue;
            case "today": return row.dueAt.toDateString() === today.toDateString();
            case "raisedToday": return row.raisedAt.toDateString() === today.toDateString();
            default: return true;
        }
    }

    function updateSelection(operation, params) {
        const recipient = operation === "assignTo" ? params.get("assignee") : user;
        if (operation === "assignTo" && !assignees.includes(recipient)) {
            return { error: "Choose a demo alert owner.", code: "invalid-assignee" };
        }
        const outcomes = params.getAll("row").map(value => {
            const [id, signature] = value.split(".");
            const row = alertRows.get(id);
            if (!row || row.closed || row.signature !== signature) {
                return { id, state: "skipped", message: "This sample alert has already changed." };
            }
            if (operation === "close") row.closed = true;
            else row.owner = recipient;
            row.lastAction = timestamp(today);
            row.signature = String(Number(row.signature) + 1);
            return { id, state: "updated" };
        });
        return { outcomes };
    }

    function bulkClose(open, params) {
        const days = Number(params.get("days"));
        const source = params.get("source")?.trim() || "";
        const message = params.get("message")?.toLowerCase() || "";
        const qualifying = open.filter(row => matchesOwner(row, params) &&
            (!source || row.source === source) && (days === -1 || row.raisedAt < dateAt(-days, 0)) &&
            (params.get("match") === "exact" ? row.message.toLowerCase() === message : row.message.toLowerCase().includes(message)));
        for (const row of qualifying) row.closed = true;
        return { closed: qualifying.length, errors: 0 };
    }

    function respond(params) {
        const open = [...alertRows.values()].filter(row => !row.closed);
        const operation = params.get("operation");
        switch (operation) {
            case "search": return {
                rows: open.filter(row => searchMatches(row, params)),
                canWrite: true, canSeeAll: true, truncated: false, batchSize: 50,
                user, namespace: "DEMO"
            };
            case "owners": return { owners: [...new Set(open.map(row => row.owner).filter(Boolean))].sort() };
            case "assignees": return { assignees };
            case "close":
            case "assign":
            case "assignTo": return updateSelection(operation, params);
            case "bulkClose": return bulkClose(open, params);
            default: return { error: "That action is unavailable in the demo." };
        }
    }

    // This adapter exists only on the static demo page. It never calls the network.
    window.fetch = async (_url, request) => new Response(JSON.stringify(
        request?.method === "POST" ? respond(request.body) : { error: "The demo runs in this browser." }
    ), { headers: { "Content-Type": "application/json" } });

    document.querySelector("#try-timeouts").addEventListener("click", () => {
        const search = document.querySelector("#table-search");
        search.value = "Demo.LabOutbound";
        search.dispatchEvent(new Event("input"));
        search.focus();
    });
    document.querySelector("#restart-demo").addEventListener("click", () => location.reload());
})();
