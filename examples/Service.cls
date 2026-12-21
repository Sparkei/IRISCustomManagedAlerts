Include %occStatus

/// Send one HL7 message and record its failure as a managed alert on that session.
Class Sites.AlertManager.ExampleService Extends Ens.BusinessService
{

Method OnProcessInput(input As %RegisteredObject, Output result As %RegisteredObject, ByRef hint As %String) As %Status
{
    Set scenario = ##class(Sites.AlertManager.ExampleScenario).ForIndex(##class(Sites.AlertManager.ExampleScenario).ControlIndex(input))
    Set target = $ListGet(scenario, 1)
    Set code = $ListGet(scenario, 3)
    Set detail = $ListGet(scenario, 4)
    Set age = $ListGet(scenario, 5)

    Set ..%SessionId = ""
    Set sc = ..SendRequestSync(target, input, .reply, 15)
    Set session = ..%SessionId
    If session < 1 {
        Return $$$ERROR($$$GeneralError, "The demo send did not create a trace session.")
    }

    If code = "" {
        If $$$ISOK(sc) {
            Return $$$ERROR($$$GeneralError, "The simulated "_target_" failure did not return an error.")
        }
        If $System.Status.GetErrorText(sc)'[detail {
            Return sc
        }
    } Else {
        If $$$ISERR(sc) {
            Return sc
        }
        If '$IsObject(reply) {
            Return $$$ERROR($$$GeneralError, "The demo endpoint did not return an HL7 ACK.")
        }
        If reply.GetValueAt("2:1") '= code {
            Return $$$ERROR($$$GeneralError, "The demo endpoint returned an unexpected ACK code.")
        }
    }

    Set alert = ##class(Ens.Alerting.ManagedAlert).%New()
    Set alert.Production = "Sites.AlertManager.ExampleProduction"
    Set alert.SessionId = session
    Set alert.SourceConfigName = target
    Set alert.AlertText = detail_" Control ID="_input.GetValueAt("1:10")
    Set alert.IsOpen = 1
    Set alert.AlertTime = ##class(Ens.DataType.UTC).timeLocaltoUTC($ZDate(+$Horolog-age,3)_" 08:00:00")
    If age = 0 {
        Set alert.AlertTime = ##class(Ens.DataType.UTC).timeUTC()
    }
    Set alert.NextActionTime = ##class(Ens.DataType.UTC).timeLocaltoUTC($ZDate(+$Horolog+1-age,3)_" 12:00:00")
    Quit alert.%Save()
}

}
