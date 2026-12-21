"use strict";

const $ = id => document.getElementById(id);
const filters = $("filters");
const results = $("alert-results");
const jsBuild = "open-exchange-0.1.0";
const headerCheckboxSelector = 'input[id="select-page"]';
const rowCheckboxSelector = 'input[name="selectedAlert"]';
const csrfSelector = 'meta[name="worklist-csrf"]';
let csrf = document.querySelector(csrfSelector).content;
const pageSize = 100;
const selected = new Set();

let alerts = [];
let matches = [];
let page = 0;
let alertTable = null;
let tableState = null;
let busy = false;
let dirty = false;
let truncated = false;
let canWrite = false;
let canSeeAll = false;
let loadingOwners = false;
let user = "";
let namespace = "";
let batchSize = 50;
let pendingSelection = null;

window.alertManagerBuilds = () => {
    const menu = results.querySelector(".dtcc-dropdown");
    const builds = {
        JavaScript: jsBuild,
        CSS: getComputedStyle(results).getPropertyValue("--alert-manager-css-build").trim() || "Missing or unmarked",
        DataTables: window.DataTable?.version || "Not loaded",
        ColumnControl: window.DataTable?.ColumnControl?.version || (window.DataTable?.ColumnControl ? "Loaded" : "Not loaded"),
        Grid: $("alertTable").dataset.tableMode,
        "Open column filter": menu?.hasAttribute("popover") && menu.matches(":popover-open") ? "Floating"
            : menu ? "Inside grid" : "Closed"
    };
    console.table(builds);
    return builds;
};

function enableFloatingColumnFilters() {
    if (typeof window.HTMLElement?.prototype.showPopover !== "function") return;

    let active;
    function position() {
        if (!active?.menu.matches(":popover-open")) return;
        const { menu, button, offset } = active;
        const anchor = button.getBoundingClientRect();
        const { width, height } = menu.getBoundingClientRect();
        const edge = 8;
        const below = anchor.bottom + 3;
        const above = anchor.top - height - 3;
        const top = below + height > window.innerHeight - edge && above >= edge ? above : below;
        menu.style.setProperty("--alert-filter-top", `${Math.max(edge, Math.min(top, window.innerHeight - height - edge))}px`);
        menu.style.setProperty("--alert-filter-left", `${Math.max(edge, Math.min(anchor.left + offset, window.innerWidth - width - edge))}px`);
    }

    // Keep ColumnControl's element and event handlers. A popover can paint outside clipped ancestors.
    new MutationObserver(records => {
        for (const { addedNodes } of records) {
            for (const menu of addedNodes) {
                if (!menu.matches?.(".dtcc-dropdown") || !results.contains(menu) || menu.matches(":popover-open")) continue;
                const button = results.querySelector('button[aria-haspopup="dialog"][aria-expanded="true"]');
                if (!button) continue;
                const offset = menu.getBoundingClientRect().left - button.getBoundingClientRect().left;
                const focus = document.activeElement;
                menu.setAttribute("popover", "manual");
                menu.showPopover();
                if (menu.contains(focus) && document.activeElement !== focus) focus.focus({ preventScroll: true });
                active = { menu, button, offset };
                position();
            }
        }
    }).observe($("scroll"), { childList: true, subtree: true });
    window.addEventListener("resize", position);
    window.addEventListener("scroll", position, true);
}

function make(tag, text, className) {
    const node = document.createElement(tag);
    if (text !== undefined) node.textContent = text;
    if (className) node.className = className;
    return node;
}

function messageType(text) {
    const prefix = text.trim().match(/^(?:ERROR\s*<?(?:Ens>)?\s*(#[0-9]+|[\w.-]+)|([\w.-]+))/i);
    return prefix ? (prefix[1] || prefix[2]).slice(0, 80) : "Other";
}

async function request(operation, params) {
    const body = new URLSearchParams(params);
    body.set("operation", operation);
    body.set("csrf", csrf);
    const response = await fetch(location.pathname, {
        method: "POST", body, cache: "no-store", credentials: "same-origin", redirect: "manual"
    });
    if (response.type === "opaqueredirect" || response.status === 401) {
        throw new Error("Reload Alert Manager and sign in again.");
    }
    if (!(response.headers.get("content-type") || "").includes("application/json")) {
        throw new Error("The server did not return worklist data. Reload Alert Manager and check your sign-in.");
    }
    const data = await response.json();
    if (data.error) {
        const error = new Error([data.error, data.detail].filter(Boolean).join(" "));
        // Recognise the earlier server response during deployment as well.
        error.code = data.code || (data.error === "Your page session has expired. Reload the page and try again."
            ? "stale-worklist-token" : "");
        throw error;
    }
    if (!response.ok) throw new Error("The worklist request failed.");
    return data;
}

async function renewWorklistToken() {
    // Fetch the existing authenticated page and read only its token. No login or
    // action redirects are followed, and the returned document is never inserted.
    const response = await fetch(location.pathname, {
        cache: "no-store", credentials: "same-origin", mode: "same-origin", redirect: "manual"
    });
    if (response.type === "opaqueredirect" || response.status === 401) {
        throw new Error("Reload Alert Manager and sign in again.");
    }
    if (!response.ok) throw new Error("Could not refresh Alert Manager. Reload the page.");
    const page = new DOMParser().parseFromString(await response.text(), "text/html");
    const token = page.querySelector(csrfSelector)?.content;
    if (!token) throw new Error("Could not renew the worklist session. Reload Alert Manager and check your sign-in.");
    csrf = token;
}

async function readWorklist(operation, params) {
    try {
        return await request(operation, params);
    } catch (error) {
        if (error.code !== "stale-worklist-token") throw error;
    }
    await renewWorklistToken();
    try {
        return await request(operation, params);
    } catch (error) {
        if (error.code === "stale-worklist-token") {
            throw new Error("Alert Manager could not verify the refreshed session. Reload the page.");
        }
        throw error;
    }
}

function searchNotice(message, warning = false) {
    const status = $("search-status");
    status.textContent = message;
    status.hidden = !message;
    status.classList.toggle("warning", warning);
}

function showOutcome(summary, details = []) {
    $("outcome-text").textContent = summary;
    $("outcome-list").replaceChildren(...details.map(text => make("li", text)));
    $("outcome-list").hidden = !details.length;
    $("outcome").hidden = !summary;
    $("outcome").classList.toggle("warning", details.length > 0);
}

function rebuildTypes(preferredType) {
    const types = new Map();
    for (const row of alerts) {
        const group = types.get(row.typeKey) || { label: row.type, count: 0 };
        group.count++;
        types.set(row.typeKey, group);
    }
    const typeSelect = $("message-type");
    typeSelect.replaceChildren(new Option("All types", ""));
    // Keep the active type visible after closing its final row.
    if (preferredType && !types.has(preferredType.key)) {
        types.set(preferredType.key, { label: preferredType.label, count: 0 });
    }
    for (const [key, group] of [...types].sort((a, b) => a[1].label.localeCompare(b[1].label))) {
        typeSelect.add(new Option(`${group.label} (${group.count})`, key));
    }
    typeSelect.value = preferredType ? preferredType.key : "";
}

function applyType(resetTable = false) {
    const type = $("message-type").value;
    matches = type ? alerts.filter(row => row.typeKey === type) : alerts;
    selected.clear();
    page = 0;
    rebuildTable(resetTable);
}

function tableRows(modifier) {
    return alertTable.rows(modifier).indexes().toArray().map(index => matches[index]);
}

function filteredRows() {
    return alertTable ? tableRows({ search: "applied", page: "all" }) : matches;
}

function currentPage() {
    if (alertTable) return tableRows({ page: "current" });
    return matches.slice(page * pageSize, (page + 1) * pageSize);
}

function gridSearchIsApplied() {
    const query = $("table-search").value;
    return alertTable ? alertTable.search() === query : !query;
}

function criteriaCloseAvailable() {
    return canWrite && !busy && !dirty && !selected.size && !$("table-search").value &&
        filteredRows().length === matches.length;
}

function refreshControls() {
    const filtered = filteredRows();
    const filteredCount = filtered.length;
    $("result-count").textContent = truncated
        ? `${filteredCount} loaded matches`
        : `${filteredCount} ${filteredCount === 1 ? "match" : "matches"}`;
    const selectedFiltered = filtered.filter(row => selected.has(row.id)).length;
    const inactive = busy || dirty || !canWrite || !gridSearchIsApplied();
    for (const checkbox of results.querySelectorAll(headerCheckboxSelector)) {
        checkbox.checked = filteredCount > 0 && selectedFiltered === filteredCount;
        checkbox.indeterminate = selectedFiltered > 0 && selectedFiltered < filteredCount;
        checkbox.disabled = inactive || !filteredCount;
    }
    for (const checkbox of results.querySelectorAll(rowCheckboxSelector)) {
        checkbox.checked = selected.has(checkbox.value);
        checkbox.disabled = inactive;
        checkbox.closest("tr").classList.toggle("selected", checkbox.checked);
    }
    $("selection-actions").hidden = !canWrite;
    $("bulk-close").hidden = !canWrite;
    $("bulk-close").disabled = !criteriaCloseAvailable();
    $("bulk-close").title = $("bulk-close").disabled && !busy
        ? "Clear the grid search, column filters and selection before using separate bulk close criteria." : "";
    if (!alertTable) $("selection-header").hidden = !canWrite;
    $("selected-count").textContent = canWrite ? `${selected.size} selected` : "";
    $("select-matches").disabled = inactive || truncated || !filteredCount || selected.size === filteredCount;
    $("select-matches").title = truncated ? "Narrow the search to select all matches" : "";
    $("clear-selection").disabled = inactive || !selected.size;
    $("assign").disabled = inactive || !selected.size;
    $("assign-to").disabled = inactive || !selected.size;
    $("close-alerts").disabled = inactive || !selected.size;
    $("previous").disabled = busy || page === 0;
    $("next").disabled = busy || (page + 1) * pageSize >= matches.length;
    filters.inert = busy;
    $("table-search").disabled = busy;
}

function showDetails(row) {
    $("details-title").textContent = `Alert ${row.id}`;
    $("detail-message").textContent = row.message || "No alert text";
    const fields = [
        ["Source", row.source], ["Production", row.production], ["Session ID", row.sessionId],
        ["Owner", row.owner || "Unassigned"], ["Raised", row.raised], ["Next action", row.due],
        ["Last action", row.lastAction], ["Escalation level", row.escalation]
    ];
    const terms = fields.flatMap(([name, value]) => {
        const detail = name === "Session ID"
            ? makeSessionCell("dd", value)
            : make("dd", value || value === 0 ? value : "—");
        return [make("dt", name), detail];
    });
    const transform = makeTransformLink(row.message);
    if (transform) {
        const field = make("dd");
        field.append(transform);
        terms.push(make("dt", "Transform"), field);
    }
    $("detail-fields").replaceChildren(...terms);
    $("details").showModal();
}

function makeSessionCell(tag, value, className) {
    const id = String(value ?? "").trim();
    const cell = make(tag, undefined, className);
    if (!/^[1-9]\d*$/.test(id)) {
        cell.textContent = "—";
        return cell;
    }

    const link = makePortalLink(id, "EnsPortal.VisualTrace.zen", { SESSIONID: id }, "cell-clip");
    if (!link) {
        cell.textContent = id;
        return cell;
    }

    link.title = id;
    link.setAttribute("aria-label", `Open Visual Trace for session ${id} in a new tab`);
    cell.append(link);
    return cell;
}

function makePortalLink(text, page, params, className) {
    const portalRoot = document.querySelector('meta[name="worklist-trace-root"]')?.content;
    if (!portalRoot || !namespace) return null;

    const link = make("a", text, className);
    const query = new URLSearchParams(params);
    link.href = `${portalRoot}${encodeURIComponent(namespace.toLowerCase())}/${page}?${query}`;
    link.target = "_blank";
    link.rel = "noopener";
    return link;
}

function makeTransformLink(message) {
    const match = (message || "").match(/\berror\s+in\s+transform\b\*{0,2}\s+(['"])([%A-Za-z][A-Za-z0-9_]*(?:\.[%A-Za-z][A-Za-z0-9_]*)+)\1/i);
    if (!match) return null;

    const className = match[2];
    const link = makePortalLink("Open transform", "EnsPortal.DTLEditor.zen", { DT: `${className}.dtl` }, "alert-transform-link");
    if (!link) return null;

    link.title = className;
    link.setAttribute("aria-label", `Open transform ${className} in a new tab`);
    return link;
}

function makeSelectionCheckbox(row) {
    const checkbox = make("input");
    checkbox.type = "checkbox";
    checkbox.name = "selectedAlert";
    checkbox.value = row.id;
    checkbox.setAttribute("aria-label", `Select alert ${row.id}`);
    return checkbox;
}

function clippedCell(value, className) {
    const td = make("td", undefined, className);
    const text = make("span", value, "cell-clip");
    text.title = value;
    td.append(text);
    return td;
}

function makeAlertTimeCell(value) {
    const timestamp = (value || "").match(/^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2}):(\d{2})$/);
    const cell = make("td", "—", "alert-time-cell");
    cell.dataset.order = "0";
    if (timestamp) {
        const [, year, month, day, hour, minute, second] = timestamp;
        cell.textContent = `${day}/${month}/${year} ${hour}:${minute}:${second}`;
        cell.dataset.order = year + month + day + hour + minute + second;
    }
    return cell;
}

function makeRow(row, includeSelection) {
    const tr = make("tr");
    if (includeSelection) {
        const td = make("td", undefined, "select-cell");
        if (canWrite) td.append(makeSelectionCheckbox(row));
        tr.append(td);
    }
    const messageCell = make("td", undefined, "message-cell");
    const detailButton = make("button", undefined, "message-button");
    detailButton.type = "button";
    detailButton.append(make("span", row.message || "No alert text", "message-preview"));
    detailButton.addEventListener("click", () => showDetails(row));
    messageCell.append(make("strong", row.type, "message-type cell-clip"), detailButton);
    const transform = makeTransformLink(row.message);
    if (transform) messageCell.append(transform);
    tr.append(
        make("td", row.id, "id-cell"), makeAlertTimeCell(row.raised),
        makeSessionCell("td", row.sessionId, "session-cell"), messageCell,
        clippedCell(row.source || "—", "source-cell"), clippedCell(row.owner || "Unassigned", "owner-cell")
    );
    return tr;
}

function render() {
    const tbody = $("rows");
    const shown = currentPage();
    tbody.replaceChildren();
    for (const row of shown) tbody.append(makeRow(row, canWrite));
    if (!shown.length) {
        const tr = make("tr");
        const td = make("td", busy ? "Loading alerts…" : "No alerts to display.", "empty");
        td.colSpan = canWrite ? 7 : 6;
        tr.append(td);
        tbody.append(tr);
    }
    const first = page * pageSize + 1;
    $("page-info").textContent = shown.length ? `${first}–${first + shown.length - 1} of ${matches.length}` : "";
    $("scroll").scrollTop = 0;
    refreshControls();
}

function setTableMode(enhanced, notice = "") {
    $("alertTable").dataset.tableMode = enhanced ? "datatables" : "fallback";
    $("table-tools").hidden = !enhanced;
    $("fallback-pagination").hidden = enhanced;
    $("scroll").classList.toggle("alert-datatables", enhanced);
    const status = $("table-status");
    status.textContent = notice;
    status.hidden = !notice;
}

function rebuildTable(resetTable) {
    // Save the current view before destroy can change any of its controls.
    const previousState = resetTable ? null : tableState;
    const table = $("alertTable");
    const tbody = $("rows");
    if (alertTable) {
        alertTable.destroy();
        alertTable = null;
    }
    tableState = null;

    if (typeof DataTable !== "function") {
        setTableMode(false, "DataTables did not load. Check the shared DataTables script on this site's asset host.");
        render();
        return;
    }

    tbody.replaceChildren(...matches.map(row => makeRow(row, true)));
    $("selection-header").hidden = false;

    const hasColumnControl = Boolean(DataTable.ColumnControl);
    const columnDefs = [
        { targets: 0, visible: canWrite, orderable: false, searchable: false }
    ];
    if (hasColumnControl) {
        columnDefs[0].columnControl = [];
        columnDefs.push(
            { targets: 1, columnControl: ["order"] },
            { targets: [2, 3, 4], columnControl: ["order", ["searchText"]] }
        );
    }

    try {
        alertTable = new DataTable(table, {
            order: [[5, "asc"], [2, "desc"]], // Source, then Alert time
            stateSave: true,
            stateDuration: 0,
            stateSaveParams: (_settings, state) => {
                // The current response determines whether the selection column is visible.
                for (const column of state.columns) delete column.visible;
            },
            stateSaveCallback: (_settings, state) => {
                tableState = structuredClone(state);
            },
            stateLoadCallback: () => previousState ? { ...previousState, start: 0 } : null,
            pageLength: pageSize,
            autoWidth: false,
            // Keep horizontal scrolling inside the grid so column filters can float above it.
            scrollX: true,
            lengthMenu: [10, 25, 50, 100, 250, 500],
            searching: true,
            ordering: hasColumnControl ? { indicators: false, handler: false } : true,
            ...(hasColumnControl ? { columnControl: ["order", ["searchList"]] } : {}),
            columnDefs,
            search: { search: $("table-search").value },
            layout: { topStart: null, topEnd: null, bottomStart: ["pageLength", "info"], bottomEnd: "paging" },
            language: { emptyTable: "No alerts to display." }
        });
    } catch (error) {
        console.error("Alert Manager DataTables initialisation failed", error);
        if (DataTable.isDataTable(table)) new DataTable.Api(table).destroy();
        alertTable = null;
        setTableMode(false, "DataTables could not start. See the browser console for details.");
        render();
        return;
    }
    setTableMode(true, hasColumnControl ? "" : "Column filters are unavailable. Check the shared ColumnControl script.");
    alertTable.on("draw", () => {
        // A table filter must never leave hidden alerts selected for an action.
        const visibleIds = new Set(filteredRows().map(row => row.id));
        for (const id of selected) {
            if (!visibleIds.has(id)) selected.delete(id);
        }
        refreshControls();
    });
    refreshControls();
}

function showSessionTimeout(seconds) {
    const status = $("session-timeout");
    status.hidden = !Number.isInteger(seconds) || seconds < 0;
    if (status.hidden) return;
    const minutes = Math.floor(seconds / 60);
    const leftover = seconds % 60;
    const duration = [minutes ? `${minutes} min` : "", leftover ? `${leftover} sec` : ""].filter(Boolean).join(" ");
    status.textContent = seconds ? `IRIS session: ${duration} idle timeout` : "IRIS session: no idle timeout";
}

async function loadAlerts({ keepOutcome = false, keepType = false, resetTable = false } = {}) {
    if (busy) return;
    const typeSelect = $("message-type");
    const preferredType = keepType && typeSelect.value
        ? { key: typeSelect.value, label: typeSelect.selectedOptions[0].text.replace(/ \(\d+\)$/, "") }
        : null;
    const params = new FormData(filters);
    busy = true;
    dirty = false;
    selected.clear();
    if (!keepOutcome) showOutcome("");
    searchNotice("Searching open alerts…");
    refreshControls();
    try {
        const data = await readWorklist("search", params);
        alerts = data.rows.map(row => {
            const type = messageType(row.message || "");
            return { ...row, type, typeKey: type.toLowerCase() };
        });
        truncated = Boolean(data.truncated);
        canWrite = Boolean(data.canWrite);
        canSeeAll = Boolean(data.canSeeAll);
        user = data.user;
        namespace = data.namespace;
        batchSize = data.batchSize;
        showSessionTimeout(data.sessionTimeoutSeconds);
        const owner = $("owner");
        owner.options[0].textContent = data.canSeeAll ? "All owners" : "Mine and unassigned";
        const namedOwner = [...owner.options].find(option => option.value === "named");
        if (data.canSeeAll && !namedOwner) owner.add(new Option("Specific owner", "named"));
        if (!data.canSeeAll && namedOwner) namedOwner.remove();
        if (owner.value !== "named") {
            $("owner-name").hidden = true;
            $("filter-ownerName").disabled = true;
        }
        rebuildTypes(preferredType);
        searchNotice(truncated ? "Showing the newest 1,000 alerts. Narrow the search to review all matches." : "", truncated);
    } catch (error) {
        alerts = [];
        truncated = false;
        canWrite = false;
        showSessionTimeout();
        rebuildTypes(null);
        searchNotice(error.message, true);
    } finally {
        busy = false;
        applyType(resetTable);
    }
}

async function loadSpecificOwners() {
    const named = $("owner").value === "named";
    const field = $("owner-name");
    const select = $("filter-ownerName");
    const status = $("owner-list-status");
    field.hidden = !named;
    select.disabled = true;
    if (!named || loadingOwners) return;

    const previousOwner = select.value;
    loadingOwners = true;
    status.textContent = "Loading alert owners…";
    try {
        const data = await readWorklist("owners");
        if ($("owner").value !== "named" || !canSeeAll) return;
        select.replaceChildren(
            new Option("Select an owner", ""),
            ...data.owners.map(owner => new Option(owner, owner))
        );
        select.value = data.owners.includes(previousOwner) ? previousOwner : "";
        select.disabled = !data.owners.length;
        status.textContent = data.owners.length ? "" : "No open alerts currently have an owner.";
    } catch (error) {
        if ($("owner").value === "named") status.textContent = error.message;
    } finally {
        loadingOwners = false;
    }
}

function updateBulkOwnerField() {
    const named = $("bulk-owner").value === "named";
    $("bulk-owner-name-field").hidden = !named;
    $("bulk-owner-name").required = named;
}

function openBulkClose() {
    if (!criteriaCloseAvailable()) return;
    for (const id of ["bulk-owner-all", "bulk-owner-specific"]) {
        $(id).hidden = !canSeeAll;
        $(id).disabled = !canSeeAll;
    }
    if (!canSeeAll && ["all", "named"].includes($("bulk-owner").value)) {
        $("bulk-owner").value = "unassigned";
    }
    updateBulkOwnerField();
    $("bulk-close-dialog").showModal();
}

async function closeByCriteria(event) {
    event.preventDefault();
    if (!criteriaCloseAvailable() || !$("bulk-close-dialog").open) return;

    const params = new URLSearchParams(new FormData(event.currentTarget));
    const days = params.get("days");
    const owner = params.get("owner");
    const ownerLabel = owner === "named" ? params.get("ownerName").trim()
        : { unassigned: "Unassigned", mine: user, all: "Any owner" }[owner];
    const message = params.get("message");
    const messageLabel = message
        ? `${params.get("match") === "exact" ? "Exact message" : "Message contains"}: ${message}`
        : "Any alert message";
    const summary = [
        "Close all open alerts matching these criteria?",
        `Source: ${params.get("source").trim() || "Any component"}`,
        `Owner: ${ownerLabel}`,
        days === "-1" ? "Age: any, including today" : `Age: older than ${days} day(s)`,
        messageLabel,
        `Reason: ${params.get("reason").trim()}`,
        "This includes matching alerts outside the loaded grid."
    ];
    if (!window.confirm(summary.join("\n"))) return;

    $("bulk-close-dialog").close();
    busy = true;
    selected.clear();
    refreshControls();
    showOutcome("Closing alerts by criteria…");
    try {
        const outcome = await request("bulkClose", params);
        showOutcome(`${outcome.closed} closed · ${outcome.errors} errors`, outcome.detail ? [outcome.detail] : []);
    } catch (error) {
        if (error.code === "stale-worklist-token") {
            showOutcome("Bulk close was stopped before any alerts were closed.", ["Review the criteria and confirm again after the list refreshes."]);
        } else {
            showOutcome("Bulk close result could not be confirmed.", [error.message]);
        }
    } finally {
        busy = false;
        await loadAlerts({ keepOutcome: true, keepType: true });
    }
}

async function populateAssignees() {
    const confirmation = pendingSelection;
    const select = $("assignee");
    const status = $("assignee-status");
    const submit = $("confirm-action");
    select.replaceChildren(new Option("Select an alert owner", ""));
    select.disabled = true;
    submit.disabled = true;
    status.textContent = "Loading alert owners…";

    try {
        const data = await request("assignees");
        if (!$("confirm").open || pendingSelection !== confirmation) return;
        const owners = data.assignees.filter(owner => owner.toUpperCase() !== user.toUpperCase())
            .sort((a, b) => a.localeCompare(b));
        select.replaceChildren(new Option("Select an alert owner", ""), ...owners.map(owner => new Option(owner, owner)));

        select.disabled = !owners.length;
        status.textContent = owners.length ? "" : "No other alert owners are available in this namespace.";
        if (owners.length) select.focus();
    } catch (error) {
        if (!$("confirm").open || pendingSelection !== confirmation) return;
        if (error.code === "stale-worklist-token") {
            $("confirm").close();
            showOutcome("The worklist session changed.", ["Reselect the alerts after the list refreshes."]);
            await loadAlerts({ keepOutcome: true, keepType: true });
        } else {
            status.textContent = error.message;
        }
    }
}

function openConfirmation(operation) {
    if (!canWrite || busy || dirty || !gridSearchIsApplied()) return;
    const work = filteredRows().filter(row => selected.has(row.id));
    if (!work.length || work.length !== selected.size) return;
    pendingSelection = { operation, work };
    const count = work.length;
    const close = operation === "close";
    const named = operation === "assignTo";
    const allLoaded = close && count === alerts.length;
    $("confirm-title").textContent = allLoaded ? `Close all ${count} loaded open alerts?`
        : close ? `Close ${count} selected` : `Assign ${count} selected`;
    const ownedByOthers = close ? 0 : work.filter(row =>
        row.owner && row.owner.toUpperCase() !== user.toUpperCase()).length;
    const assignment = named ? "Choose the owner who should receive the selected alerts."
        : `The selected alerts will be assigned to ${user}.`;
    const shownIds = work.slice(0, 8).map(row => row.id).join(", ");
    const moreIds = count > 8 ? ` and ${count - 8} more` : "";
    const scope = allLoaded ? "This will clear every open alert loaded by the current worklist search. "
        : `${count} of ${alerts.length} loaded open alerts are selected. `;
    $("confirm-summary").textContent = close
        ? `${scope}Selected alert IDs: ${shownIds}${moreIds}. The reason will be recorded in each alert’s history.`
        : assignment + (ownedByOthers ? ` Alerts currently owned by someone else: ${ownedByOthers}.` : "");
    $("confirm-action").textContent = allLoaded ? `Close all ${count} loaded`
        : close ? `Close ${count} ${count === 1 ? "alert" : "alerts"}` : named ? "Assign alerts" : "Assign to me";
    $("confirm-action").className = close ? "button-danger" : "button-primary";
    $("confirm-action").disabled = named;
    $("assign-to-field").hidden = !named;
    const assignee = $("assignee");
    assignee.value = "";
    assignee.setCustomValidity("");
    $("reason").value = close ? "" : named ? "Reassigned from Managed Alert Worklist" : "Assigned to myself from Managed Alert Worklist";
    $("reason").setCustomValidity("");
    $("confirm").showModal();
    if (named) populateAssignees();
}

async function applySelection() {
    if (!canWrite || busy || !$("confirm").open || !pendingSelection) return;
    const { operation, work } = pendingSelection;
    const filtered = new Map(filteredRows().map(row => [row.id, row.signature]));
    if (dirty || !gridSearchIsApplied() || work.length !== selected.size ||
        work.some(row => !selected.has(row.id) || filtered.get(row.id) !== row.signature)) {
        pendingSelection = null;
        $("confirm").close();
        showOutcome("The selection changed. Review the grid and confirm again.");
        return;
    }
    const reason = $("reason").value.trim();
    $("reason").setCustomValidity(reason ? "" : "Enter a reason for this update.");
    if (!$("reason").reportValidity()) return;
    const assignee = $("assignee");
    const recipient = operation === "assignTo" ? assignee.value.trim() : "";
    if (operation === "assignTo") {
        if (assignee.disabled || !recipient) return;
    }
    if (operation === "close" && work.length === alerts.length &&
        !window.confirm(`Close all ${work.length} open alerts loaded by the current worklist search?`)) return;
    $("confirm").close();
    busy = true;
    refreshControls();

    const counts = { updated: 0, skipped: 0, failed: 0 };
    const details = [];
    for (let offset = 0; offset < work.length; offset += batchSize) {
        const batch = work.slice(offset, offset + batchSize);
        const params = new URLSearchParams({ reason });
        if (operation === "assignTo") params.set("assignee", recipient);
        for (const row of batch) params.append("row", `${row.id}.${row.signature}`);
        showOutcome(`Updating alerts ${offset + 1}–${offset + batch.length} of ${work.length}…`);
        try {
            const data = await request(operation, params);
            for (const outcome of data.outcomes) {
                counts[outcome.state]++;
                if (outcome.state !== "updated") details.push(`Alert ${outcome.id} · ${outcome.message}`);
            }
        } catch (error) {
            const remaining = work.length - offset - batch.length;
            if (offset === 0 && error.code === "invalid-assignee") {
                busy = false;
                refreshControls();
                showOutcome("");
                $("confirm").showModal();
                await populateAssignees();
                if (!$("assignee").disabled) $("assignee-status").textContent = error.message;
                return;
            }
            if (error.code === "stale-worklist-token") {
                details.push(`The session changed before this batch of ${batch.length} could run. Reselect the alerts after the list refreshes.`);
            } else {
                details.push(`The result for ${batch.length} alerts could not be confirmed. ${error.message}`);
            }
            if (remaining) details.push(`${remaining} alerts were not submitted.`);
            break;
        }
    }

    const verb = operation === "close" ? "closed" : `assigned to ${recipient || "you"}`;
    pendingSelection = null;
    showOutcome(`${counts.updated} ${verb} · ${counts.skipped} skipped · ${counts.failed} failed`, details);
    busy = false;
    await loadAlerts({ keepOutcome: true, keepType: true });
}

$("toggle-filters").addEventListener("click", () => {
    const sidebar = $("alert-filters");
    const expanded = sidebar.hidden;
    const toggle = $("toggle-filters");
    sidebar.hidden = !expanded;
    $("alert-worklist").classList.toggle("filters-open", expanded);
    toggle.setAttribute("aria-expanded", String(expanded));
    toggle.textContent = expanded ? "Hide filters" : "Show filters";
});

filters.addEventListener("submit", event => {
    event.preventDefault();
    const specificOwner = $("filter-ownerName");
    if ($("owner").value === "named" && (specificOwner.disabled || !specificOwner.value)) {
        if (specificOwner.disabled) loadSpecificOwners();
        else specificOwner.reportValidity();
        return;
    }
    loadAlerts();
});
const markFiltersDirty = event => {
    if (event.target.id === "message-type") return;
    dirty = true;
    selected.clear();
    searchNotice("Select Search to apply the edited filters.");
    refreshControls();
};
filters.addEventListener("input", markFiltersDirty);
filters.addEventListener("change", markFiltersDirty);
$("reset").addEventListener("click", () => {
    filters.reset();
    $("table-search").value = "";
    $("owner-name").hidden = true;
    $("filter-ownerName").disabled = true;
    loadAlerts({ resetTable: true });
});
$("owner").addEventListener("change", loadSpecificOwners);
$("message-type").addEventListener("change", () => applyType());
// DataTables can replace table controls while the surrounding panel stays mounted.
results.addEventListener("change", event => {
    const checkbox = event.target;
    if (!checkbox.matches(`${headerCheckboxSelector}, ${rowCheckboxSelector}`)) return;
    if (busy || dirty || !canWrite || !gridSearchIsApplied()) {
        refreshControls();
        return;
    }
    if (checkbox.matches(headerCheckboxSelector)) {
        selected.clear();
        if (checkbox.checked) {
            for (const row of filteredRows()) selected.add(row.id);
        }
    } else if (checkbox.checked) {
        selected.add(checkbox.value);
    } else {
        selected.delete(checkbox.value);
    }
    refreshControls();
}, true);
$("select-matches").addEventListener("click", () => {
    if (busy || dirty || !canWrite || truncated || !gridSearchIsApplied()) return;
    for (const row of filteredRows()) selected.add(row.id);
    refreshControls();
});
$("clear-selection").addEventListener("click", () => {
    selected.clear();
    refreshControls();
});
$("table-search").addEventListener("input", () => {
    if (alertTable) alertTable.search($("table-search").value).draw();
});
$("previous").addEventListener("click", () => { page--; render(); });
$("next").addEventListener("click", () => { page++; render(); });
$("assign").addEventListener("click", () => openConfirmation("assign"));
$("assign-to").addEventListener("click", () => openConfirmation("assignTo"));
$("assignee").addEventListener("change", () => {
    $("confirm-action").disabled = !$("assignee").value;
    $("assignee-status").textContent = "";
});
$("bulk-close").addEventListener("click", openBulkClose);
$("bulk-owner").addEventListener("change", updateBulkOwnerField);
$("cancel-bulk-close").addEventListener("click", () => $("bulk-close-dialog").close());
$("bulk-close-form").addEventListener("submit", closeByCriteria);
$("close-alerts").addEventListener("click", () => openConfirmation("close"));
$("cancel").addEventListener("click", () => $("confirm").close());
$("confirm-action").addEventListener("click", applySelection);
$("reason").addEventListener("input", () => $("reason").setCustomValidity(""));
$("dismiss-details").addEventListener("click", () => $("details").close());

enableFloatingColumnFilters();
loadAlerts();
