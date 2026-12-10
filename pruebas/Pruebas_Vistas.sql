USE TPIGrupo65_ServicioTecnico;
GO

SET NOCOUNT ON;

-- Consultas de ejemplo.

SELECT *
FROM dbo.VW_OrdenesPendientes
ORDER BY DiasEnTaller DESC;

SELECT *
FROM dbo.VW_SaldoOrdenes
ORDER BY idOrden;

SELECT *
FROM dbo.VW_SaldoOrdenes
WHERE saldoPendiente > 0
ORDER BY saldoPendiente DESC;

SELECT *
FROM dbo.VW_RepuestosBajoStock
ORDER BY stock;
GO

-- Pruebas automaticas.

BEGIN TRY

    -- Comprobar ordenes pendientes.

    IF (SELECT COUNT(*) FROM dbo.VW_OrdenesPendientes) <> 6
        THROW 51000, 'Cantidad incorrecta de ordenes pendientes', 1;

    IF EXISTS (
        SELECT 1 FROM dbo.VW_OrdenesPendientes
        WHERE idOrden IN (1, 2, 3, 9)
    )
        THROW 51000, 'Se incluyeron ordenes finalizadas', 1;

    PRINT 'OK: ordenes pendientes';

    -- Comprobar saldo de orden con pago parcial.

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 4
          AND totalOrden = 54000
          AND totalPagado = 20000
          AND saldoPendiente = 34000
    )
        THROW 51000, 'Saldo incorrecto de orden 4', 1;

    PRINT 'OK: saldo de orden con pago parcial';

    -- Comprobar orden sin pagos ni repuestos.

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 7
          AND totalRepuestos = 0
          AND totalPagado = 0
          AND saldoPendiente = 0
    )
        THROW 51000, 'Fallo orden sin pagos ni repuestos', 1;

    PRINT 'OK: orden sin pagos ni repuestos';

    -- Comprobar stock bajo.

    IF (SELECT COUNT(*) FROM dbo.VW_RepuestosBajoStock) <> 4
        THROW 51000, 'Cantidad incorrecta de repuestos con bajo stock', 1;

    PRINT 'OK: repuestos con bajo stock';

    BEGIN TRANSACTION;

    -- Comprobar precision monetaria.

    INSERT INTO dbo.Pagos
        (idOrden, monto, idFormaPago)
    VALUES (4, 0.01, 1);

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 4
          AND saldoPendiente = 33999.99
    )
        THROW 51000, 'Se perdieron decimales', 1;

    PRINT 'OK: precision de centavos';

    -- Comprobar saldo de orden anulada.

    DELETE FROM dbo.OrdenesReparacion
    WHERE idOrden = 5;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 5
          AND idEstado = 5
          AND totalOrden = 60000
          AND totalPagado = 20000
          AND saldoPendiente = 0
    )
        THROW 51000, 'Fallo saldo de orden anulada', 1;

    PRINT 'OK: orden anulada conserva importes historicos';

    ROLLBACK TRANSACTION;

    BEGIN TRANSACTION;

    -- Crear datos temporales para probar fechas y stock.

    DECLARE @repuesto INT;
    DECLARE @reciente INT;
    DECLARE @limite INT;
    DECLARE @antigua INT;
    DECLARE @sinUso INT;
    DECLARE @stock5 INT;

    INSERT INTO dbo.Repuestos (descripcion, precio, stock)
    VALUES (N'Repuesto prueba C07', 100, 8);

    SET @repuesto = SCOPE_IDENTITY();

    INSERT INTO dbo.Repuestos (descripcion, precio, stock)
    VALUES (N'Repuesto sin uso C07', 100, 4);

    SET @sinUso = SCOPE_IDENTITY();

    INSERT INTO dbo.Repuestos (descripcion, precio, stock)
    VALUES (N'Repuesto stock cinco C07', 100, 5);

    SET @stock5 = SCOPE_IDENTITY();

    -- Orden ingresada hoy.

    INSERT INTO dbo.OrdenesReparacion
        (idEquipo, idTecnico, problema, fechaIngreso)
    VALUES (1, 1, N'Prueba reciente', CONVERT(DATE, GETDATE()));

    SET @reciente = SCOPE_IDENTITY();

    -- Orden ingresada hace 29 dias.

    INSERT INTO dbo.OrdenesReparacion
        (idEquipo, idTecnico, problema, fechaIngreso)
    VALUES (2, 2, N'Prueba limite',
        DATEADD(DAY, -29, CONVERT(DATE, GETDATE())));

    SET @limite = SCOPE_IDENTITY();

    -- Orden fuera del periodo de 30 dias.

    INSERT INTO dbo.OrdenesReparacion
        (idEquipo, idTecnico, problema, fechaIngreso)
    VALUES (3, 2, N'Prueba antigua',
        DATEADD(DAY, -30, CONVERT(DATE, GETDATE())));

    SET @antigua = SCOPE_IDENTITY();

    INSERT INTO dbo.DetalleReparacion
        (idOrden, idRepuesto, cantidad, precioUnitario)
    VALUES
        (@reciente, @repuesto, 2, 100),
        (@limite, @repuesto, 3, 100),
        (@antigua, @repuesto, 1, 100);

    -- Se usaron 6 unidades: quedan 2 en stock.
    -- Cinco unidades corresponden a ordenes recientes.
    -- Las tres ordenes estan pendientes.

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_RepuestosBajoStock
        WHERE idRepuesto = @repuesto
          AND stock = 2
          AND unidadesUltimos30Dias = 5
          AND ordenesUltimos30Dias = 2
          AND ordenesPendientes = 3
    )
        THROW 51000, 'Fallo calculo de demanda', 1;

    PRINT 'OK: unidades, ordenes y periodo de 30 dias';

    -- Repuesto sin movimientos.

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_RepuestosBajoStock
        WHERE idRepuesto = @sinUso
          AND unidadesUltimos30Dias = 0
          AND ordenesUltimos30Dias = 0
          AND ordenesPendientes = 0
    )
        THROW 51000, 'Fallo repuesto sin movimientos', 1;

    PRINT 'OK: repuesto sin movimientos aparece con cero';

    -- Stock igual a cinco queda fuera.

    IF EXISTS (
        SELECT 1 FROM dbo.VW_RepuestosBajoStock
        WHERE idRepuesto = @stock5
    )
        THROW 51000, 'Fallo limite de stock', 1;

    PRINT 'OK: stock igual a cinco queda fuera';

    -- Anular orden reciente.
    -- Devuelve dos unidades al stock y deja de contar.

    UPDATE dbo.OrdenesReparacion
    SET idEstado = 5
    WHERE idOrden = @reciente;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_RepuestosBajoStock
        WHERE idRepuesto = @repuesto
          AND stock = 4
          AND unidadesUltimos30Dias = 3
          AND ordenesUltimos30Dias = 1
          AND ordenesPendientes = 2
    )
        THROW 51000, 'Se incluyeron movimientos anulados', 1;

    PRINT 'OK: ordenes anuladas no cuentan como demanda';

    ROLLBACK TRANSACTION;

    PRINT 'TODAS LAS PRUEBAS DEL COMMIT 07 CORRECTAS';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
