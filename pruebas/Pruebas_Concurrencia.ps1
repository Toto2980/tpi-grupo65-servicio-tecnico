param(
    [Parameter(Mandatory=$true)]
    [string]$Database
)

$ErrorActionPreference = "Stop"

# No ejecutar sobre una base normal.
if ($Database -notmatch '^TPIGrupo65_C10_\d{8}_\d{6}$') {
    throw "Las pruebas requieren una base descartable C10."
}

$cs = "Server=.\SQLEXPRESS;Database=$Database;Integrated Security=True;TrustServerCertificate=True;"

function Get-SqlErrorNumber($exception) {
    while ($null -ne $exception) {
        if ($exception -is [System.Data.SqlClient.SqlException]) {
            return $exception.Number
        }

        $exception = $exception.InnerException
    }

    return -1
}

function Probar-Concurrencia {
    param(
        [string]$Nombre,
        [string]$PrimeraOperacion,
        [string]$SegundaOperacion,
        [int]$ErrorEsperado,
        [string]$Verificacion
    )

    $a = New-Object System.Data.SqlClient.SqlConnection($cs)
    $b = New-Object System.Data.SqlClient.SqlConnection($cs)
    $tx = $null
    $cmd1 = $null
    $cmd2 = $null
    $check = $null

    try {
        $a.Open()
        $b.Open()

        $tx = $a.BeginTransaction(
            [System.Data.IsolationLevel]::ReadCommitted
        )

        $cmd1 = $a.CreateCommand()
        $cmd1.Transaction = $tx
        $cmd1.CommandText = $PrimeraOperacion
        $cmd1.CommandTimeout = 30

        [void]$cmd1.ExecuteNonQuery()

        # La primera operacion sigue sin confirmar.

        $cmd2 = $b.CreateCommand()
        $cmd2.CommandText = $SegundaOperacion
        $cmd2.CommandTimeout = 30

        $task = $cmd2.ExecuteNonQueryAsync()

        Start-Sleep -Milliseconds 700

        if ($task.IsCompleted) {
            throw "La segunda operacion termino antes de liberar el bloqueo."
        }

        # Liberar el bloqueo confirmando la primera operacion.

        $tx.Commit()
        $tx.Dispose()
        $tx = $null

        $numero = 0

        try {
            [void]$task.GetAwaiter().GetResult()
        }
        catch {
            $numero = Get-SqlErrorNumber $_.Exception
        }

        if ($numero -ne $ErrorEsperado) {
            throw "Error esperado: $ErrorEsperado. Obtenido: $numero"
        }

        # Comprobar el resultado final.

        $check = $a.CreateCommand()
        $check.CommandText = $Verificacion

        if ([int]$check.ExecuteScalar() -ne 1) {
            throw "El resultado final es incorrecto."
        }

        Write-Host "OK CONCURRENCIA: $Nombre" -ForegroundColor Green

    }
    finally {
        if ($null -ne $tx) {
            try {
                $tx.Rollback()
            } catch {}
            $tx.Dispose()
        }

        if ($null -ne $cmd1) { $cmd1.Dispose() }
        if ($null -ne $cmd2) { $cmd2.Dispose() }
        if ($null -ne $check) { $check.Dispose() }

        $a.Dispose()
        $b.Dispose()
    }
}

# Dos cobros mediante procedimiento almacenado.

Probar-Concurrencia `
    -Nombre "Dos pagos simultaneos por SP" `
    -PrimeraOperacion "EXEC dbo.SP_RegistrarPago 4,20000,1;" `
    -SegundaOperacion "EXEC dbo.SP_RegistrarPago 4,20000,1;" `
    -ErrorEsperado 51007 `
    -Verificacion "SELECT COUNT(*) FROM dbo.VW_SaldoOrdenes WHERE idOrden=4 AND totalPagado=40000 AND saldoPendiente=14000 AND idEstado=3;"

# Dos cobros directos mediante INSERT.

Probar-Concurrencia `
    -Nombre "Dos pagos simultaneos por INSERT directo" `
    -PrimeraOperacion "INSERT INTO dbo.Pagos (idOrden,monto,idFormaPago) VALUES (5,30000,1);" `
    -SegundaOperacion "INSERT INTO dbo.Pagos (idOrden,monto,idFormaPago) VALUES (5,20000,1);" `
    -ErrorEsperado 51007 `
    -Verificacion "SELECT COUNT(*) FROM dbo.VW_SaldoOrdenes WHERE idOrden=5 AND totalPagado=50000 AND saldoPendiente=10000 AND idEstado=2;"

# Dos ordenes intentan consumir la ultima unidad de un repuesto.

Probar-Concurrencia `
    -Nombre "Dos ordenes compiten por la ultima unidad de stock" `
    -PrimeraOperacion "INSERT INTO dbo.DetalleReparacion (idOrden,idRepuesto,cantidad,precioUnitario) VALUES (7,9,1,55000);" `
    -SegundaOperacion "INSERT INTO dbo.DetalleReparacion (idOrden,idRepuesto,cantidad,precioUnitario) VALUES (8,9,1,55000);" `
    -ErrorEsperado 51001 `
    -Verificacion "SELECT CASE WHEN (SELECT stock FROM dbo.Repuestos WHERE idRepuesto=9)=0 AND EXISTS (SELECT 1 FROM dbo.DetalleReparacion WHERE idOrden=7 AND idRepuesto=9 AND cantidad=1) AND NOT EXISTS (SELECT 1 FROM dbo.DetalleReparacion WHERE idOrden=8 AND idRepuesto=9) THEN 1 ELSE 0 END;"

Write-Host "TODAS LAS PRUEBAS DE CONCURRENCIA CORRECTAS" -ForegroundColor Green
