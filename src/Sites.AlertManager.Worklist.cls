Include %occStatus

Class Sites.AlertManager.Worklist Extends %RegisteredObject
{

Parameter SEARCHLIMIT = 1000;
Parameter BATCHSIZE = 50;

/// Called before CSP sends response headers for either the HTML page or its JSON endpoint.
ClassMethod PrepareResponse() As %Boolean
{
    Do %response.SetHeader("Cache-Control", "no-store")
    Do %response.SetHeader("X-Content-Type-Options", "nosniff")
    Do %response.SetHeader("X-Frame-Options", "SAMEORIGIN")

    If %request.Method = "POST" {
        Set %response.ContentType = "application/json"
    }
    If '..CanRead() {
        Set %response.Status = "403 Forbidden"
        Quit 1
    }

    If %request.Method = "GET", $Get(%session.Data("Sites.AlertManager.Worklist","key")) = "" {
        Set key = $SYSTEM.Encryption.GenCryptRand(32, 1)
        If $Length(key) = 32 {
            Set %session.Data("Sites.AlertManager.Worklist","key") = $SYSTEM.Encryption.Base64Encode(key)
        }
    }
    Quit 1
}

ClassMethod CanRead() As %Boolean
{
    If ($Username = "") || ($ZConvert($Username, "U") = "UNKNOWNUSER") {
        Quit 0
    }
    Quit $SYSTEM.Security.Check("AlertManager_Access", "U") && $SYSTEM.Security.Check("%Ens_Alerts", "READ")
}

ClassMethod CsrfToken() As %String
{
    Quit ..Sign("Sites.AlertManager.Worklist CSRF")
}

ClassMethod WriteResponse()
{
    If %request.Method '= "POST" {
        Quit
    }
    Try {
        Set csrf = ..CsrfToken()
        If '..CanRead() {
            Set result = {"error":"You do not have access to Managed Alerts."}
        } ElseIf (csrf = "") || (csrf '= %request.Get("csrf")) {
            Set result = {"code":"stale-worklist-token","error":"The worklist session token is no longer valid."}
        } Else {
            Set operation = %request.Get("operation")
            If operation = "search" {
                Set result = ..Search()
            } ElseIf operation = "owners" {
                Set result = ..ListOpenAlertOwners()
            } ElseIf operation = "assignees" {
                Set result = ..ListAssignees()
            } ElseIf operation = "bulkClose" {
                Set result = ..BulkCloseByCriteria()
            } ElseIf (operation = "close") || (operation = "assign") || (operation = "assignTo") {
                Set result = ..UpdateSelection(operation)
            } Else {
                Set result = {"error":"Unknown worklist operation."}
            }
        }
    } Catch exception {
        Set result = {"error":"The worklist could not complete the request. Refresh the list before retrying."}
    }
    Do result.%ToJSON()
}

ClassMethod Search() As %DynamicObject [ Private ]
{
    Set canSeeAll = $SYSTEM.Security.Check("%Ens_AlertAdministration", "USE")
    Set owner = %request.Get("owner")
    Set ownerName = $ZStrip(%request.Get("ownerName"), "<>W")
    Set due = %request.Get("due")
    Set source = $ZStrip(%request.Get("source"), "<>W")
    Set message = $ZStrip(%request.Get("message"), "<>W")
    Set match = %request.Get("match")
    If ($Length(source) > 128) || ($Length(message) > 256) {
        Quit {"error":"The source or message filter is too long."}
    }
    If canSeeAll, owner = "named", ((ownerName = "") || ($Length(ownerName) > 256)) {
        Quit {"error":"Enter the username to search for."}
    }
    Set now = ##class(Ens.DataType.UTC).timeUTC()
    Set today = +$Horolog
    Set todayStart = ##class(Ens.DataType.UTC).timeLocaltoUTC($ZDate(today, 3)_" 00:00:00")
    Set tomorrowStart = ##class(Ens.DataType.UTC).timeLocaltoUTC($ZDate(today + 1, 3)_" 00:00:00")

    Set sql = "SELECT TOP "_(..#SEARCHLIMIT + 1)_" ID, AlertTime, NextActionTime, LastActionTime, EscalationLevel,"
    Set sql = sql_" SourceConfigName, Production, SessionId, CurrentOwner, AlertText"
    Set sql = sql_" FROM Ens_Alerting.ManagedAlert WHERE IsOpen = 1"
    Set args = 0
    If owner = "mine" {
        Set sql = sql_" AND UPPER(CurrentOwner) = ?"
        Set args($Increment(args)) = $ZConvert($Username, "U")
    } ElseIf owner = "unassigned" {
        Set sql = sql_" AND (CurrentOwner IS NULL OR CurrentOwner = '')"
    } ElseIf canSeeAll, owner = "named" {
        Set sql = sql_" AND UPPER(CurrentOwner) = ?"
        Set args($Increment(args)) = $ZConvert(ownerName, "U")
    } ElseIf ('canSeeAll) || (owner '= "all") {
        Set sql = sql_" AND (CurrentOwner IS NULL OR CurrentOwner = '' OR UPPER(CurrentOwner) = ?)"
        Set args($Increment(args)) = $ZConvert($Username, "U")
    }
    If due = "overdue" {
        Set sql = sql_" AND NextActionTime IS NOT NULL AND NextActionTime < ?"
        Set args($Increment(args)) = now
    } ElseIf due = "today" {
        Set sql = sql_" AND NextActionTime >= ? AND NextActionTime < ?"
        Set args($Increment(args)) = now
        Set args($Increment(args)) = tomorrowStart
    } ElseIf due = "raisedToday" {
        Set sql = sql_" AND AlertTime >= ? AND AlertTime < ?"
        Set args($Increment(args)) = todayStart
        Set args($Increment(args)) = tomorrowStart
    }
    If source '= "" {
        Set sql = sql_" AND CHARINDEX(UPPER(?), UPPER(SourceConfigName)) > 0"
        Set args($Increment(args)) = source
    }
    If message '= "" {
        Set sql = sql_" AND CHARINDEX(UPPER(?), UPPER(AlertText))"
        Set sql = sql_$Select(match = "prefix": " = 1", 1: " > 0")
        Set args($Increment(args)) = message
    }
    Set sql = sql_" ORDER BY AlertTime DESC, ID DESC"

    Set statement = ##class(%SQL.Statement).%New()
    Set statement.%SelectMode = 0
    Set sc = statement.%Prepare(sql)
    If $$$ISERR(sc) {
        Set result = {"error":"The managed-alert query could not be prepared."}
        Set result.detail = $SYSTEM.Status.GetErrorText(sc)
        Quit result
    }
    Set rs = statement.%Execute(args...)
    Set rows = []
    Set truncated = 0
    While rs.%Next() {
        If rows.%Size() = ..#SEARCHLIMIT {
            Set truncated = 1
            Quit
        }
        Set id = rs.%Get("ID")
        Set currentOwner = rs.%Get("CurrentOwner")
        Set raised = rs.%Get("AlertTime")
        Set nextAction = rs.%Get("NextActionTime")
        Set lastAction = rs.%Get("LastActionTime")
        Set escalation = rs.%Get("EscalationLevel")
        Set row = {}
        Do row.%Set("id", id, "string")
        Set row.source = rs.%Get("SourceConfigName")
        Set row.production = rs.%Get("Production")
        Do row.%Set("sessionId", rs.%Get("SessionId"), "string")
        Set row.message = rs.%Get("AlertText")
        Set row.owner = currentOwner
        Set row.raised = ..LocalTime(raised)
        Set row.due = ..LocalTime(nextAction)
        Set row.lastAction = ..LocalTime(lastAction)
        Set row.escalation = escalation
        Set row.overdue = (nextAction '= "") && (now ] nextAction)
        Set row.signature = ..RowSignature(id, currentOwner, raised, nextAction, lastAction, escalation)
        Do rows.%Push(row)
    }
    If rs.%SQLCODE < 0 {
        Set result = {"error":"The managed-alert query failed."}
        Set result.detail = rs.%Message
        Quit result
    }
    Set result = {}
    Set result.rows = rows
    Set result.truncated = truncated
    Set result.canWrite = $SYSTEM.Security.Check("%Ens_Alerts", "WRITE")
    Set result.canSeeAll = canSeeAll
    Set result.user = $Username
    Set result.namespace = $Namespace
    Set result.batchSize = ..#BATCHSIZE
    Set result.sessionTimeoutSeconds = +%session.AppTimeout
    Quit result
}

/// Use the native criteria command independently of the rows loaded in the grid.
ClassMethod BulkCloseByCriteria() As %DynamicObject [ Private ]
{
    If '$SYSTEM.Security.Check("%Ens_Alerts", "WRITE") {
        Quit {"error":"You do not have write access to Managed Alerts."}
    }

    Set days = $ZStrip(%request.Get("days"), "<>W")
    Set reason = $ZStrip(%request.Get("reason"), "<>W")
    Set source = $ZStrip(%request.Get("source"), "<>W")
    Set text = %request.Get("message")
    Set textMatch = %request.Get("match")
    Set owner = %request.Get("owner")
    Set canSeeAll = $SYSTEM.Security.Check("%Ens_AlertAdministration", "USE")

    If (days '= "-1") && (days '?1.10N) {
        Quit {"error":"Days to keep must be -1 or a non-negative whole number."}
    }
    If (reason = "") || ($Length(reason) > 500) {
        Quit {"error":"Enter a reason of 1 to 500 characters."}
    }
    If ($Length(source) > 128) || ($Length(text) > 2000) {
        Quit {"error":"The source component or alert message filter is too long."}
    }
    If owner = "unassigned" {
        Set currentOwner = ""
    } ElseIf owner = "mine" {
        Set currentOwner = $Username
    } ElseIf canSeeAll, owner = "all" {
        Set currentOwner = -1
    } ElseIf canSeeAll, owner = "named" {
        Set currentOwner = $ZStrip(%request.Get("ownerName"), "<>W")
        If (currentOwner = "") || (currentOwner = "-1") || ($Length(currentOwner) > 256) {
            Quit {"error":"Enter a valid owner username."}
        }
    } Else {
        Quit {"error":"You do not have access to the requested owner scope."}
    }
    If (owner '= "all") && (currentOwner = "-1") {
        Quit {"error":"Select a valid owner."}
    }

    If textMatch = "exact" {
        If text = "" {
            Quit {"error":"Enter the exact alert message to match."}
        }
        Set text = "=" _ text
    } ElseIf textMatch = "contains" {
        If $Extract(text) = "=" {
            Quit {"error":"The native contains filter cannot begin with an equals sign. Use Exact message for a full match."}
        }
    } Else {
        Quit {"error":"Select how to match the alert message."}
    }

    Set closed = 0, errors = 0
    Set sc = ##class(Ens.Alerting.ManagedAlert).BulkClose(.closed, .errors, days, reason, source, currentOwner, text)
    Set result = {}
    Set result.closed = +closed
    Set result.errors = +errors
    If $$$ISERR(sc) {
        Set result.detail = $SYSTEM.Status.GetErrorText(sc)
    }
    Quit result
}

ClassMethod ListOpenAlertOwners() As %DynamicObject [ Private ]
{
    If '$SYSTEM.Security.Check("%Ens_AlertAdministration", "USE") {
        Quit {"error":"You do not have access to filter by another owner."}
    }

    Set statement = ##class(%SQL.Statement).%New()
    Set sc = statement.%Prepare("SELECT DISTINCT CurrentOwner FROM Ens_Alerting.ManagedAlert WHERE IsOpen = 1 AND CurrentOwner IS NOT NULL AND CurrentOwner <> '' ORDER BY CurrentOwner")
    If $$$ISERR(sc) {
        Set result = {"error":"Could not load the alert owners."}
        Set result.detail = $SYSTEM.Status.GetErrorText(sc)
        Quit result
    }

    Set rs = statement.%Execute()
    Set owners = []
    While rs.%Next() {
        Do owners.%Push(rs.%Get("CurrentOwner"), "string")
    }
    If rs.%SQLCODE < 0 {
        Set result = {"error":"Could not load the alert owners."}
        Set result.detail = rs.%Message
        Quit result
    }

    Set result = {}
    Set result.owners = owners
    Quit result
}

ClassMethod ListAssignees() As %DynamicObject [ Private ]
{
    If '$SYSTEM.Security.Check("%Ens_Alerts", "WRITE") {
        Quit {"error":"You do not have write access to Managed Alerts."}
    }
    Set sc = ..GetAssignees(.assignees)
    If $$$ISERR(sc) {
        Set result = {"error":"Could not load the Managed Alerts owner list."}
        Set result.detail = $SYSTEM.Status.GetErrorText(sc)
        Quit result
    }

    Set names = []
    Set key = ""
    For {
        Set key = $Order(assignees(key))
        Quit:key=""
        Do names.%Push(assignees(key), "string")
    }
    Set result = {}
    Set result.assignees = names
    Quit result
}

ClassMethod GetAssignees(Output assignees) As %Status [ Private ]
{
    Kill assignees
    Set sc = ##class(%SYS.Ensemble).ListAlertingUsers(.users, $Namespace)
    Quit:$$$ISERR(sc) sc

    // The native owner list is scoped to Managed Alerts in this namespace.
    Set key = ""
    For {
        Set key = $Order(users(key))
        Quit:key=""
        Set username = key
        If key?1.N, $Get(users(key)) '?1.N {
            Set username = $Get(users(key))
        }
        If username '= "", $ZConvert(username, "U") '= "UNKNOWNUSER" {
            Set assignees($ZConvert(username, "U")) = username
        }
    }

    Set userList = $Get(users)
    If userList '= "", $Data(users) = 1 {
        If '$ListValid(userList) {
            Set userList = $ListFromString(userList, ",")
        }
        Set position = 0
        While $ListNext(userList, position, username) {
            If username '= "", $ZConvert(username, "U") '= "UNKNOWNUSER" {
                Set assignees($ZConvert(username, "U")) = username
            }
        }
    }

    // Where account status is already readable, exclude disabled accounts.
    If $SYSTEM.Security.Check("%Admin_Secure", "USE"), $SYSTEM.Security.Check("%DB_IRISSYS", "READ") {
        Do ..RemoveDisabledAssignees(.assignees)
    }
    Quit $$$OK
}

ClassMethod RemoveDisabledAssignees(ByRef assignees) [ Private ]
{
    New $Namespace
    Set $Namespace = "%SYS"
    Set key = ""
    For {
        Set key = $Order(assignees(key))
        Quit:key=""
        Kill properties
        Set sc = ##class(Security.Users).Get(assignees(key), .properties)
        If $$$ISOK(sc), $Get(properties("Enabled"), 1) = 0 {
            Kill assignees(key)
        }
    }
}

ClassMethod UpdateSelection(operation As %String) As %DynamicObject [ Private ]
{
    If '$SYSTEM.Security.Check("%Ens_Alerts", "WRITE") {
        Quit {"error":"You do not have write access to Managed Alerts."}
    }
    Set assignee = $Username
    If operation = "assignTo" {
        Set assignee = $ZStrip(%request.Get("assignee"), "<>W")
        If (assignee = "") || ($Length(assignee) > 128) || ($ZConvert(assignee, "U") = "UNKNOWNUSER") {
            Quit {"code":"invalid-assignee","error":"Select a recipient from the Managed Alerts owner list."}
        }
        Set sc = ..GetAssignees(.assignees)
        If $$$ISERR(sc) {
            Quit {"code":"invalid-assignee","error":"Could not verify the selected alert owner. Reopen the assignment to reload the owner list."}
        }
        Set assignee = $Get(assignees($ZConvert(assignee, "U")))
        If assignee = "" {
            Quit {"code":"invalid-assignee","error":"That user is no longer in the Managed Alerts owner list. Choose another owner."}
        }
    }
    Set reason = $ZStrip(%request.Get("reason"), "<>W")
    If (reason = "") || ($Length(reason) > 500) {
        Quit {"error":"Enter a reason of 1 to 500 characters."}
    }
    Set count = %request.Count("row")
    If (count < 1) || (count > ..#BATCHSIZE) {
        Quit {"error":"The number of selected alerts is invalid."}
    }

    Set invalid = 0
    For index = 1:1:count {
        Set item = %request.Get("row", "", index)
        Set id = $Piece(item, ".", 1)
        Set signature = $Piece(item, ".", 2)
        If (id '?1.19N) || (+id < 1) || ($Length(signature) '= 44) || ($Length(item, ".") '= 2) {
            Set invalid = 1
            Quit
        }
        Set selected(id) = signature
    }
    If invalid {
        Quit {"error":"The selection contains an invalid alert reference. Refresh the list."}
    }

    Set canSeeAll = $SYSTEM.Security.Check("%Ens_AlertAdministration", "USE")
    Set outcomes = []
    Set id = ""
    For {
        Set id = $Order(selected(id))
        Quit:id=""
        Set outcome = ..UpdateOne(id, selected(id), operation, reason, canSeeAll, assignee)
        Do outcomes.%Push(outcome)
    }
    Set result = {}
    Set result.outcomes = outcomes
    Quit result
}

ClassMethod UpdateOne(id As %String, signature As %String, operation As %String, reason As %String, canSeeAll As %Boolean, assignee As %String) As %DynamicObject [ Private ]
{
    Set result = {}
    Do result.%Set("id", id, "string")
    Set result.state = "skipped"

    Try {
        // Keep an exclusive object lock from the stale check through the update.
        Set alert = ##class(Ens.Alerting.ManagedAlert).%OpenId(id, 4, .sc)
        If '$IsObject(alert) {
            Set result.message = "Alert unavailable or locked. Refresh and try again."
        } ElseIf 'alert.IsOpen {
            Set result.message = "Alert is already closed."
        } ElseIf ('canSeeAll) && (alert.CurrentOwner '= "") && ($ZConvert(alert.CurrentOwner, "U") '= $ZConvert($Username, "U")) {
            Set result.message = "Alert now belongs to another user."
        } ElseIf signature '= ..RowSignature(id, alert.CurrentOwner, alert.AlertTime, alert.NextActionTime, alert.LastActionTime, alert.EscalationLevel) {
            Set result.message = "Alert changed since it was loaded."
        } ElseIf (operation '= "close") && ($ZConvert(alert.CurrentOwner, "U") = $ZConvert(assignee, "U")) {
            Set result.message = "Alert is already assigned to "_assignee_"."
        } Else {
            If operation = "close" {
                Set action = 2, newValues("IsOpen") = 0
            } Else {
                Set action = 1, newValues("CurrentOwner") = assignee
            }
            Set sc = alert.UpdateAlert(action, .newValues, reason)
            If $$$ISERR(sc) {
                Set result.state = "failed"
                Set result.message = $SYSTEM.Status.GetErrorText(sc)
            } Else {
                Set result.state = "updated"
            }
        }
    } Catch exception {
        Set result.state = "failed"
        Set result.message = "InterSystems could not update this alert."
    }
    Kill alert
    Quit result
}

ClassMethod LocalTime(utc As %String) As %String [ Private ]
{
    Quit:utc="" ""
    Quit $Extract(##class(Ens.DataType.UTC).timeUTCtoLocal(utc), 1, 19)
}

ClassMethod RowSignature(id As %String, owner As %String, raised As %String, due As %String, lastAction As %String, escalation As %String) As %String [ Private ]
{
    Set raised = ##class(Ens.DataType.UTC).Normalize(raised)
    Set due = ##class(Ens.DataType.UTC).Normalize(due)
    Set lastAction = ##class(Ens.DataType.UTC).Normalize(lastAction)
    Quit ..Sign($ListBuild("row", id_"", owner_"", raised, due, lastAction, escalation_""))
}

ClassMethod Sign(value As %String) As %String [ Private ]
{
    Set key = $Get(%session.Data("Sites.AlertManager.Worklist","key"))
    Quit:key="" ""
    Set text = $ZConvert($ListBuild($Namespace, $Username, value), "O", "UTF8")
    Quit $SYSTEM.Encryption.Base64Encode($SYSTEM.Encryption.HMACSHA(256, text, key))
}

}
