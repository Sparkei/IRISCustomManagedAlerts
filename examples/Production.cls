/// An isolated HL7 example with one inbound service and local endpoint simulations.
Class Sites.AlertManager.ExampleProduction Extends Ens.Production
{

XData ProductionDefinition
{
<Production Name="Sites.AlertManager.ExampleProduction" TestingEnabled="false" LogGeneralTraceEvents="false">
  <Description>Local HL7 Managed Alerts example</Description>
  <ActorPoolSize>2</ActorPoolSize>
  <Item Name="Demo.HL7Inbound" ClassName="Sites.AlertManager.ExampleService" PoolSize="0" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
  </Item>
  <Item Name="Demo.LabOutbound" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.ImagingInbound" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.ResultsQueue" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.PASOutbound" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.LabOrdersOutbound" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.ResultsRouter" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.AppointmentsOutbound" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.ResultsValidation" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.PASInbound" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.ResultsDelivery" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
  <Item Name="Demo.OrdersValidation" ClassName="Sites.AlertManager.ExampleOperation" PoolSize="1" Enabled="true">
    <Setting Target="Host" Name="AlertOnError">0</Setting>
    <Setting Target="Host" Name="ReplyCodeActions">E=F</Setting>
  </Item>
</Production>
}

}
