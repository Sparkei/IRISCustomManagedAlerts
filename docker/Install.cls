Include %occStatus

/// Install the worklist and synthetic data in a fresh demo container.
Class Sites.AlertManager.DockerInstall Extends %RegisteredObject
{

ClassMethod Run() As %Status
{
    New $Namespace
    Try {
        $$$ThrowOnError(##class(%EnsembleMgr).EnableNamespace("USER", 1))
        Set $Namespace = "USER"
        $$$ThrowOnError($SYSTEM.OBJ.Load("/opt/alert-worklist/src/Sites.AlertManager.Worklist.cls", "ck"))
        $$$ThrowOnError($SYSTEM.OBJ.Load("/opt/alert-worklist/src/Sites.AlertManager.Home.cls", "ck"))
        For fileName = "Scenario", "Operation", "Service", "Production" {
            $$$ThrowOnError($SYSTEM.OBJ.Load("/opt/alert-worklist/examples/production/"_fileName_".cls", "ck"))
        }
        $$$ThrowOnError($SYSTEM.OBJ.Load("/opt/alert-worklist/examples/Seed.cls", "ck"))
        $$$ThrowOnError(..ConfigureWeb())
        $$$ThrowOnError($ClassMethod("Sites.AlertManager.ExampleSeed", "Run"))
    } Catch exception {
        Return exception.AsStatus()
    }
    Quit $$$OK
}

ClassMethod ConfigureWeb() As %Status [ Private ]
{
    New $Namespace
    Set $Namespace = "%SYS"
    If '##class(Security.Resources).Exists("AlertManager_Access") {
        Set sc = ##class(Security.Resources).Create("AlertManager_Access", "Managed Alert Worklist access", "")
        Quit:$$$ISERR(sc) sc
    }

    Set app("NameSpace") = "USER"
    Set app("Description") = "Managed Alert Worklist demo"
    Set app("Enabled") = 1
    Set app("AutheEnabled") = 32
    Set app("UseCookies") = 1
    Set app("Path") = "/opt/alert-worklist/web/"
    Set app("Recurse") = 1
    Set app("ServeFiles") = 1
    Set app("PermittedClasses") = "1""Sites.AlertManager.Home"""
    Quit ##class(Security.Applications).Create("/csp/alert-worklist", .app)
}

}
