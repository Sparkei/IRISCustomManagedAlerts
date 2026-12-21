/// Synthetic HL7 route, trigger, outcome, alert text and age for each demo case.
Class Sites.AlertManager.ExampleScenario Extends %RegisteredObject
{

ClassMethod ForIndex(index As %Integer) As %List
{
    If index > 4 {
        Set index = 5 + ((index - 5) # 8)
    }
    If index < 3 {
        Return $ListBuild("Demo.LabOutbound","ORU^R01","","MLLPTimeout: No application ACK within 30 seconds for the outbound lab result.",0)
    }
    If index = 3 {
        Return $ListBuild("Demo.ImagingInbound","ORM^O01","AE","NegativeACK: Imaging rejected the order because the requested procedure code is unknown.",0)
    }
    If index = 4 {
        Return $ListBuild("Demo.ResultsQueue","ORU^R01","","QueueBacklog: Results delivery paused after the outbound queue exceeded 500 messages.",2)
    }
    If index = 5 {
        Return $ListBuild("Demo.PASOutbound","ADT^A08","AE","PatientIdentifierRejected: Receiving EPR could not match the assigning authority in PID-3.",0)
    }
    If index = 6 {
        Return $ListBuild("Demo.LabOrdersOutbound","ORM^O01","AR","UnsupportedMessage: Destination does not accept this HL7 version for laboratory orders.",1)
    }
    If index = 7 {
        Return $ListBuild("Demo.ResultsRouter","ORU^R01","","TransformFailure: OBX-2 has no configured value type mapping for the outbound result.",2)
    }
    If index = 8 {
        Return $ListBuild("Demo.AppointmentsOutbound","SIU^S12","","ConnectionRefused: Scheduling endpoint refused the outbound MLLP connection.",0)
    }
    If index = 9 {
        Return $ListBuild("Demo.ResultsValidation","ORU^R01","AE","HL7Validation: OBX-3 observation identifier is missing from the result message.",1)
    }
    If index = 10 {
        Return $ListBuild("Demo.PASInbound","ADT^A01","","RoutingFailure: No destination is configured for the sending facility.",0)
    }
    If index = 11 {
        Return $ListBuild("Demo.ResultsDelivery","ORU^R01","","RetryExhausted: Connection reset during outbound delivery and the retry limit was reached.",3)
    }
    Quit $ListBuild("Demo.OrdersValidation","ORM^O01","AE","DuplicateOrder: An order already exists for the placer order number in ORC-2.",0)
}

ClassMethod ControlIndex(message As EnsLib.HL7.Message) As %Integer
{
    Quit +$Extract(message.GetValueAt("1:10"), 6, *)
}

}
