Include %occStatus

/// Review, assign and close managed alerts in the current interoperability namespace.
Class Sites.AlertManager.Home Extends %CSP.Page
{

Parameter CONTENTTYPE = "text/html";
Parameter CHARSET = "UTF-8";
Parameter RESOURCE = "AlertManager_Access:U";
Parameter PAGETITLE = "Managed Alert Worklist";
/// Same-origin URL prefix, including a trailing slash.
Parameter ASSETBASEURL = "./";

/// Portal prefix before the lowercase namespace. Set to "" to disable deep links.
Parameter TRACEPORTALROOT = "/csp/healthshare/";

Parameter FAVICONURL As COSEXPRESSION = "..#ASSETBASEURL_""images/alert-manager.svg""";
Parameter CSSURL As COSEXPRESSION = "..#ASSETBASEURL_""css/alertManager.css""";
Parameter JSURL As COSEXPRESSION = "..#ASSETBASEURL_""scripts/alertManager.js""";
Parameter DOCUMENTATIONURL As COSEXPRESSION = "..#ASSETBASEURL_""documentation/alertManager.html""";
Parameter DATATABLESCSSURL As COSEXPRESSION = "..#ASSETBASEURL_""vendor/dataTables.dataTables.min.css""";
Parameter DATATABLESJSURL As COSEXPRESSION = "..#ASSETBASEURL_""vendor/dataTables.min.js""";
Parameter COLUMNCONTROLCSSURL As COSEXPRESSION = "..#ASSETBASEURL_""vendor/columnControl.dataTables.min.css""";
Parameter COLUMNCONTROLJSURL As COSEXPRESSION = "..#ASSETBASEURL_""vendor/dataTables.columnControl.min.js""";

ClassMethod OnPreHTTP() As %Boolean
{
    Quit ##class(Sites.AlertManager.Worklist).PrepareResponse()
}

ClassMethod OnPage() As %Status
{
    If %request.Method = "POST" {
        Do ##class(Sites.AlertManager.Worklist).WriteResponse()
        Quit $$$OK
    }

    If '##class(Sites.AlertManager.Worklist).CanRead() {
        Write "<!doctype html><html lang='en'><head><title>Alert Manager</title></head>"
        Write "<body><h1>Alert Manager</h1><p>You need Alert Manager access and permission to read Managed Alerts.</p></body></html>"
        Quit $$$OK
    }

    Set csrf = ##class(Sites.AlertManager.Worklist).CsrfToken()
    &html<<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Managed Alert Worklist</title>
  <link rel="icon" type="image/svg+xml" href="#(..#FAVICONURL)#">
  <meta name="worklist-csrf" content="#(csrf)#">
  <meta name="worklist-trace-root" content="#($ZConvert(..#TRACEPORTALROOT,"O","HTML"))#">
  <link rel="stylesheet" href="#(..#DATATABLESCSSURL)#">
  <link rel="stylesheet" href="#(..#COLUMNCONTROLCSSURL)#">
  <link rel="stylesheet" href="#(..#CSSURL)#">
  <style>
    /* Keep the worklist legible when shared table assets are unavailable. */
    #alert-results { background: var(--panel, #fff); border: 1px solid var(--border, #d5d9df); }
    #alert-results .panel-header { padding: 10px 14px; border-bottom: 1px solid var(--border, #d5d9df); }
    #alert-results h2 { font-size: 16px; }
    #alert-results .alert-counts { font-size: 13px; }
    #alertTable { width: 100% !important; min-width: 660px; table-layout: fixed; border-spacing: 0; font-size: 13px; line-height: 1.4; }
    #alertTable thead th, #alertTable tbody td { padding: 8px 10px; text-align: left; border-bottom: 1px solid var(--border, #d5d9df); vertical-align: middle; }
    #alertTable thead th { background: var(--background, #f3f5f7); font-weight: 700; white-space: normal; }
    #alertTable tbody td { background: var(--panel, #fff); }
    #alertTable tbody tr:nth-child(even) td { background: var(--background, #f3f5f7); }
    #alertTable tbody tr:hover td, #alertTable tbody tr.selected td { background: var(--primary-light, #e8f5f5); }
    #alertTable .select-cell { width: 36px; text-align: center; padding-inline: 5px; }
    #alertTable .id-cell { width: 85px; }
    #alertTable .alert-time-cell { width: 151px; font-variant-numeric: tabular-nums; }
    #alertTable td.alert-time-cell { white-space: nowrap; }
    #alertTable .session-cell { width: 112px; font-variant-numeric: tabular-nums; }
    #alertTable .source-cell { width: 21%; }
    #alertTable .owner-cell { width: 15%; }
    #alertTable .cell-clip, #alertTable .message-preview { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    #alertTable .message-type { color: var(--text, #182230); }
    #alertTable .message-button { display: block; box-sizing: border-box; width: 100%; min-height: 0; padding: 0; border: 0; background: transparent; color: var(--primary-dark, #00636a); font: inherit; text-align: left; }
    #alertTable .message-button:hover { text-decoration: underline; }
    #alertTable td.empty { text-align: center; padding: 16px; }
  </style>
</head>
<body>
<header class="topbar">
  <h1>#(..#PAGETITLE)#</h1>
  <a href="#(..#DOCUMENTATIONURL)#">Documentation</a>
</header>
<main class="page-layout alert-worklist" id="alert-worklist">
  <aside class="sidebar alert-filters" id="alert-filters" aria-labelledby="filter-heading" hidden>
    <div class="sidebar-header"><h2 id="filter-heading">Filter alerts</h2></div>
    <form id="filters" method="post" autocomplete="off">
      <div class="field">
        <label for="owner">Owner</label>
        <select id="owner" name="owner">
          <option value="all">All available</option>
          <option value="mine">Assigned to me</option>
          <option value="unassigned">Unassigned</option>
        </select>
      </div>
      <div class="field" id="owner-name" hidden>
        <label for="filter-ownerName">Choose an owner</label>
        <select id="filter-ownerName" name="ownerName" aria-describedby="owner-list-status" required disabled>
          <option value="">Select an owner</option>
        </select>
        <div id="owner-list-status" class="field-help" role="status"></div>
      </div>
      <div class="field">
        <label for="filter-due">When</label>
        <select id="filter-due" name="due">
          <option value="">Any time</option>
          <option value="overdue">Overdue</option>
          <option value="today">Due today</option>
          <option value="raisedToday">Raised today</option>
        </select>
      </div>
      <div class="field">
        <label for="filter-source">Source component</label>
        <input id="filter-source" name="source" maxlength="128" type="search">
      </div>
      <div class="field">
        <label for="filter-message">Alert message</label>
        <input id="filter-message" name="message" maxlength="256" type="search">
      </div>
      <div class="field">
        <label for="filter-match">Message match</label>
        <select id="filter-match" name="match">
          <option value="contains">Contains</option>
          <option value="prefix">Starts with</option>
        </select>
      </div>
      <div class="field">
        <label for="message-type">Message type</label>
        <select id="message-type" title="Grouped by the first token or error code in the alert message">
          <option value="">All types</option>
        </select>
      </div>
      <div class="panel-tools">
        <button type="submit" class="button-primary">Search</button>
        <button type="button" id="reset">Reset</button>
      </div>
    </form>
  </aside>

  <div class="content-area">

  <p id="search-status" class="message alert-status" role="status" hidden></p>
  <section id="outcome" class="message alert-status" aria-live="polite" hidden>
    <span id="outcome-text"></span>
    <ul id="outcome-list" hidden></ul>
  </section>
  <section class="panel" id="alert-results" aria-labelledby="results-title">
    <div class="panel-header">
      <div class="alert-counts">
        <h2 id="results-title">Open alerts</h2>
        <span class="muted" id="result-count"></span>
        <strong id="selected-count" aria-live="polite"></strong>
        <span class="muted" id="session-timeout" hidden></span>
      </div>
      <div class="panel-tools">
        <button type="button" id="toggle-filters" aria-controls="alert-filters" aria-expanded="false">Show filters</button>
        <button type="button" id="bulk-close" hidden>Bulk close by criteria</button>
        <div class="panel-tools" id="selection-actions" hidden>
          <button type="button" id="select-matches">Select all matches</button>
          <button type="button" id="clear-selection">Clear selection</button>
          <button type="button" id="assign">Assign to me</button>
          <button type="button" id="assign-to">Assign to…</button>
          <button type="button" class="button-danger" id="close-alerts">Close selected</button>
        </div>
      </div>
    </div>
    <div class="panel-tools alert-table-tools" id="table-tools" hidden>
      <input type="search" id="table-search" placeholder="Search loaded alerts..." aria-label="Search loaded alerts" autocomplete="off">
    </div>
    <p class="alert-table-status" id="table-status" role="status">Waiting for the Alert Manager script to start.</p>
    <div class="table-container alert-scroll" id="scroll">
      <table id="alertTable" class="display" data-table-mode="starting">
        <thead><tr>
          <th scope="col" id="selection-header" class="select-cell" hidden><input id="select-page" type="checkbox" aria-label="Select all filtered alerts in the loaded results" title="Select all filtered alerts in the loaded results"></th>
          <th scope="col" class="id-cell">Alert ID</th>
          <th scope="col" class="alert-time-cell">Alert time</th>
          <th scope="col" class="session-cell">Session ID</th>
          <th scope="col" class="message-cell">Alert message</th>
          <th scope="col" class="source-cell">Source</th>
          <th scope="col" class="owner-cell">Owner</th>
        </tr></thead>
        <tbody id="rows"></tbody>
      </table>
    </div>
    <div class="alert-pagination" id="fallback-pagination">
      <span class="muted" id="page-info"></span>
      <div class="panel-tools">
        <button type="button" id="previous">Previous</button>
        <button type="button" id="next">Next</button>
      </div>
    </div>
  </section>

  <noscript><p class="message alert-status">JavaScript is required to use the worklist.</p></noscript>
  </div>
</main>
<dialog class="alert-dialog" id="details" aria-labelledby="details-title">
  <div class="modal-header"><h2 id="details-title"></h2></div>
  <div class="modal-body">
    <dl id="detail-fields"></dl>
    <pre id="detail-message" tabindex="0" aria-label="Full alert text"></pre>
  </div>
  <div class="modal-footer"><button type="button" id="dismiss-details">Done</button></div>
</dialog>
<dialog class="alert-dialog" id="confirm" aria-labelledby="confirm-title" aria-describedby="confirm-summary">
  <div class="modal-header"><h2 id="confirm-title"></h2></div>
  <div class="modal-body">
    <p id="confirm-summary"></p>
    <div class="field" id="assign-to-field" hidden>
      <label for="assignee">Assign to</label>
      <select id="assignee" aria-describedby="assignee-status" disabled>
        <option value="">Select an alert owner</option>
      </select>
      <div id="assignee-status" class="field-help" role="status"></div>
    </div>
    <div class="field">
      <label for="reason">Reason</label>
      <textarea id="reason" maxlength="500" required></textarea>
    </div>
  </div>
  <div class="modal-footer">
    <button type="button" id="cancel" autofocus>Cancel</button>
    <button type="button" id="confirm-action"></button>
  </div>
</dialog>
<dialog class="alert-dialog" id="bulk-close-dialog" aria-labelledby="bulk-close-title">
  <form id="bulk-close-form">
    <div class="modal-header"><h2 id="bulk-close-title">Bulk close by criteria</h2></div>
    <div class="modal-body">
      <p>Close every open alert that matches these criteria, including alerts outside the loaded grid.</p>
      <div class="field">
        <label for="bulk-source">Source component (exact name)</label>
        <input id="bulk-source" name="source" type="text" maxlength="128">
      </div>
      <div class="field">
        <label for="bulk-owner">Current owner</label>
        <select id="bulk-owner" name="owner">
          <option value="unassigned">Unassigned</option>
          <option value="mine">Assigned to me</option>
          <option id="bulk-owner-all" value="all" hidden disabled>Any owner</option>
          <option id="bulk-owner-specific" value="named" hidden disabled>Specific owner</option>
        </select>
      </div>
      <div class="field" id="bulk-owner-name-field" hidden>
        <label for="bulk-owner-name">Owner username</label>
        <input id="bulk-owner-name" name="ownerName" type="text" maxlength="256">
      </div>
      <div class="field">
        <label for="bulk-message">Alert message</label>
        <textarea id="bulk-message" name="message" maxlength="2000" rows="2"></textarea>
      </div>
      <div class="field">
        <label for="bulk-match">Message match</label>
        <select id="bulk-match" name="match">
          <option value="contains">Contains</option>
          <option value="exact">Exact message</option>
        </select>
      </div>
      <div class="field">
        <label for="bulk-days">Days to keep</label>
        <input id="bulk-days" name="days" type="number" min="-1" max="9999999999" step="1" value="-1" required aria-describedby="bulk-days-help">
        <div id="bulk-days-help" class="field-help">Enter -1 for any age, including alerts raised today. Otherwise close only alerts older than the number of days entered.</div>
      </div>
      <div class="field">
        <label for="bulk-reason">Reason</label>
        <textarea id="bulk-reason" name="reason" maxlength="500" required></textarea>
      </div>
    </div>
    <div class="modal-footer">
      <button type="button" id="cancel-bulk-close">Cancel</button>
      <button type="submit" class="button-danger">Close matching alerts</button>
    </div>
  </form>
</dialog>
<script src="#(..#DATATABLESJSURL)#" defer></script>
<script src="#(..#COLUMNCONTROLJSURL)#" defer></script>
<script src="#(..#JSURL)#" defer></script>
</body>
</html>>
    Quit $$$OK
}

}
