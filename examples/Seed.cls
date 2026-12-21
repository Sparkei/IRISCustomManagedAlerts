Include %occStatus

/// Populate the fresh demo namespace with native alerts and trace sessions.
Class Sites.AlertManager.ExampleSeed Extends %RegisteredObject
{

Parameter ALERTCOUNT = 128;

ClassMethod Run() As %Status
{
    Quit:$Namespace'="USER" $$$ERROR($$$GeneralError, "The example requires the demo USER namespace.")
    Set existing = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 ID FROM Ens_Alerting.ManagedAlert")
    Quit:existing.%SQLCODE<0 $$$ERROR($$$GeneralError, existing.%Message)
    Quit:existing.%Next() $$$ERROR($$$GeneralError, "The example requires an empty Managed Alerts table.")

    Set sc = ##class(Ens.Director).StartProduction("Sites.AlertManager.ExampleProduction")
    Quit:$$$ISERR(sc) sc
    Try {
        $$$ThrowOnError(##class(Ens.Director).CreateBusinessService("Demo.HL7Inbound", .service))
        For index = 1:1:..#ALERTCOUNT {
            Set message = ##class(EnsLib.HL7.Message).ImportFromString(..HL7(index), .sc)
            $$$ThrowOnError(sc)
            $$$ThrowOnError(service.ProcessInput(message, .output))
        }
        $$$ThrowOnError(..CheckTraceLinks())
    } Catch exception {
        Set sc = exception.AsStatus()
    }
    Kill service
    Set stopStatus = ##class(Ens.Director).StopProduction()
    Quit:$$$ISERR(sc) sc
    Quit stopStatus
}

ClassMethod HL7(index As %Integer) As %String [ Private ]
{
    Set scenario = ##class(Sites.AlertManager.ExampleScenario).ForIndex(index)
    Set target = $ListGet(scenario, 1)
    Set trigger = $ListGet(scenario, 2)
    Set age = $ListGet(scenario, 5)
    Set date = $Translate($ZDate(+$Horolog-age,3),"-")_"080000"
    Set control = "DEMO-"_index
    Set version = $Select(target="Demo.LabOrdersOutbound":"2.5", 1:"2.4")
    Set cr = $Char(13)
    Set msh = "MSH|^~\&|Demo.Inbound|DEMO|"_target_"|DEMO|"_date_"||"_trigger_"|"_control_"|T|"_version_cr
    Set pid = "PID|1||SYNTH"_index_"^^^DEMO^MR||Sample^Pat||19800101|U"_cr

    If $Piece(trigger,"^") = "ADT" {
        Return msh_"EVN|"_$Piece(trigger,"^",2)_"|"_date_cr_pid_"PV1|1|O|DEMOCLINIC"_cr
    }
    If $Piece(trigger,"^") = "SIU" {
        Return msh_"SCH|APPT"_index_"|||||ROUTINE^Routine|CHECK^Check-up|30|min"_cr_pid_"RGS|1"_cr
    }

    Set order = "ORDER"_index
    Set obr = "OBR|1|"_order_"|FILL"_index_"|PANEL^Demo panel^L|||"_date_cr
    If $Piece(trigger,"^") = "ORM" {
        Return msh_pid_"ORC|NW|"_order_cr_obr
    }

    Set valueType = $Select(target="Demo.ResultsRouter":"RP", 1:"NM")
    Set observation = $Select(target="Demo.ResultsValidation":"", 1:"DEMO-OBS^Demo observation^L")
    Set value = $Select(valueType="RP":"DOCUMENT^DEMO^AP^PDF", 1:"4.4")
    Return msh_pid_obr_"OBX|1|"_valueType_"|"_observation_"||"_value_"|mmol/L|||||F"_cr
}

ClassMethod CheckTraceLinks() As %Status [ Private ]
{
    Set sql = "SELECT COUNT(DISTINCT a.SessionId) AS SessionCount FROM Ens_Alerting.ManagedAlert a "
    Set sql = sql_"WHERE a.IsOpen = 1 AND a.Production = 'Sites.AlertManager.ExampleProduction' "
    Set sql = sql_"AND EXISTS (SELECT 1 FROM Ens.MessageHeader h WHERE h.SessionId = a.SessionId)"
    Set rows = ##class(%SQL.Statement).%ExecDirect(,sql)
    If rows.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, rows.%Message)
    }
    If 'rows.%Next() {
        Return $$$ERROR($$$GeneralError, "The demo session check returned no result.")
    }
    If rows.%Get("SessionCount") '= ..#ALERTCOUNT {
        Return $$$ERROR($$$GeneralError, "Expected "_..#ALERTCOUNT_" distinct trace sessions. Found "_rows.%Get("SessionCount")_".")
    }
    Write !,"DEMO_TRACE_SESSIONS=",rows.%Get("SessionCount"),!
    Quit $$$OK
}

}
