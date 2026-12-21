Include %occStatus

/// Local endpoint simulator. No adapter or network connection is used.
Class Sites.AlertManager.ExampleOperation Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

Method Receive(message As EnsLib.HL7.Message, Output reply As EnsLib.HL7.Message) As %Status
{
    Set scenario = ##class(Sites.AlertManager.ExampleScenario).ForIndex(##class(Sites.AlertManager.ExampleScenario).ControlIndex(message))
    Set code = $ListGet(scenario, 3)
    Set detail = $ListGet(scenario, 4)
    If code = "" {
        Return $$$ERROR($$$GeneralError, detail)
    }

    Set sender = message.GetValueAt("1:5")
    Set control = message.GetValueAt("1:10")
    Set ack = "MSH|^~\&|"_sender_"|DEMO|Demo.Inbound|DEMO|"_message.GetValueAt("1:7")_"||ACK|ACK-"_control_"|T|"_message.GetValueAt("1:12")_$Char(13)
    Set ack = ack_"MSA|"_code_"|"_control_"|"_detail_$Char(13)
    Set reply = ##class(EnsLib.HL7.Message).ImportFromString(ack, .sc)
    Return sc
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="EnsLib.HL7.Message">
    <Method>Receive</Method>
  </MapItem>
</MapItems>
}

}
