Include %occStatus

/// Create example Managed Alerts in the empty USER namespace of the demo.
Class Sites.AlertManager.ExampleSeed Extends %RegisteredObject
{

ClassMethod Run() As %Status
{
    Quit:$Namespace'="USER" $$$ERROR($$$GeneralError, "The example requires the demo USER namespace.")
    Set existing = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 ID FROM Ens_Alerting.ManagedAlert")
    Quit:existing.%SQLCODE<0 $$$ERROR($$$GeneralError, existing.%Message)
    Quit:existing.%Next() $$$ERROR($$$GeneralError, "The example requires an empty Managed Alerts table.")

    Set now = ##class(Ens.DataType.UTC).timeUTC()
    Set yesterday = ##class(Ens.DataType.UTC).timeLocaltoUTC($ZDate(+$Horolog - 1, 3)_" 12:00:00")
    Set tomorrow = ##class(Ens.DataType.UTC).timeLocaltoUTC($ZDate(+$Horolog + 1, 3)_" 12:00:00")
    TStart
    Try {
        For index = 1:1:128 {
            Set alert = ##class(Ens.Alerting.ManagedAlert).%New()
            Set alert.Production = "Demo.Production"
            Set alert.IsOpen = 1
            Set alert.AlertTime = $Select(index=4:yesterday, 1:now)
            Set alert.NextActionTime = $Select(index=4:yesterday, 1:tomorrow)
            Set alert.SourceConfigName = $Select(index<3:"Demo.LabOutbound", index=3:"Demo.ImagingInbound", index=4:"Demo.ResultsQueue", 1:"Demo.Heartbeat")
            Set alert.AlertText = $Select(index<3:"Timeout waiting for a simulated laboratory endpoint", index=3:"Validation failed for a synthetic imaging message", index=4:"Queue threshold exceeded for synthetic results", 1:"Heartbeat missed on simulated endpoint "_index)
            $$$ThrowOnError(alert.%Save())
        }
        TCommit
    } Catch exception {
        TRollback 1
        Return exception.AsStatus()
    }
    Quit $$$OK
}

}
