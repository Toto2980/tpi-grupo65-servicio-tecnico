USE TPIGrupo65_ServicioTecnico;
GO

SET NOCOUNT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Pago parcial.
    EXEC dbo.SP_RegistrarPago 4, 10000, 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 4
          AND totalPagado = 30000
          AND saldoPendiente = 24000
          AND idEstado = 3
    )
        THROW 51000, 'Fallo pago parcial', 1;

    PRINT 'OK: pago parcial';

    -- Completar el saldo.
    EXEC dbo.SP_RegistrarPago 4, 24000, 2;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 4
          AND totalPagado = 54000
          AND saldoPendiente = 0
          AND idEstado = 4
    )
        THROW 51000, 'Fallo pago completo', 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.OrdenesReparacion
        WHERE idOrden = 4
          AND fechaEntrega = CONVERT(DATE, GETDATE())
    )
        THROW 51000, 'No se registro fecha de entrega', 1;

    PRINT 'OK: pago completo y entrega automatica';

    -- Verificar historial.
    IF NOT EXISTS (
        SELECT 1 FROM dbo.HistorialEstados
        WHERE idOrden = 4
          AND idEstadoAnterior = 3
          AND idEstadoNuevo = 4
    )
        THROW 51000, 'Fallo historial de entrega', 1;

    PRINT 'OK: historial de entrega automatica';

    ROLLBACK TRANSACTION;

    -- INSERT directo de varios pagos.
    BEGIN TRANSACTION;

    INSERT INTO dbo.Pagos
        (idOrden, monto, idFormaPago)
    VALUES
        (4, 10000, 1),
        (4, 24000, 2),
        (6, 1000, 1);

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 4
          AND saldoPendiente = 0
          AND idEstado = 4
    )
        THROW 51000, 'Fallo pago multiple', 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 6
          AND saldoPendiente = 69000
          AND idEstado = 2
    )
        THROW 51000, 'Fallo pago multiple de distintas ordenes', 1;

    PRINT 'OK: INSERT multiple de pagos';

    ROLLBACK TRANSACTION;

    -- Completar exactamente el saldo.
    BEGIN TRANSACTION;

    EXEC dbo.SP_RegistrarPago 4, 34000, 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = 4
          AND saldoPendiente = 0
          AND idEstado = 4
    )
        THROW 51000, 'Fallo pago exacto', 1;

    PRINT 'OK: pago exacto del saldo';

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- Operaciones que deben ser rechazadas.

DECLARE @casos TABLE (
    id INT PRIMARY KEY,
    nombre VARCHAR(100),
    sentencia NVARCHAR(MAX),
    errorEsperado INT
);

INSERT INTO @casos VALUES

(1, 'Exceso de un centavo por SP',
 N'EXEC dbo.SP_RegistrarPago 4, 34000.01, 1;', 51007),

(2, 'Exceso por INSERT directo',
 N'INSERT INTO dbo.Pagos (idOrden,monto,idFormaPago)
   VALUES (4,34000.01,1);', 51007),

(3, 'Exceso acumulado',
 N'INSERT INTO dbo.Pagos (idOrden,monto,idFormaPago)
   VALUES (4,20000,1),(4,15000,2);', 51007),

(4, 'Pago en orden anulada',
 N'EXEC dbo.SP_RegistrarPago 9,1000,1;', 51006),

(5, 'Pago directo en orden anulada',
 N'INSERT INTO dbo.Pagos (idOrden,monto,idFormaPago)
   VALUES (9,1000,1);', 51006),

(6, 'Pago en orden entregada',
 N'EXEC dbo.SP_RegistrarPago 1,1000,1;', 51006),

(7, 'Monto cero',
 N'EXEC dbo.SP_RegistrarPago 4,0,1;', 51011),

(8, 'Monto negativo',
 N'EXEC dbo.SP_RegistrarPago 4,-1000,1;', 51011),

(9, 'Monto nulo',
 N'EXEC dbo.SP_RegistrarPago 4,NULL,1;', 51011),

(10, 'Orden inexistente',
 N'EXEC dbo.SP_RegistrarPago 999999,1000,1;', 51011),

(11, 'Forma de pago inexistente',
 N'EXEC dbo.SP_RegistrarPago 4,1000,999999;', 51011),

(12, 'Modificar pago existente',
 N'UPDATE dbo.Pagos SET monto = monto + 1
   WHERE idOrden = 4;', 51008),

(13, 'Eliminar pago existente',
 N'DELETE FROM dbo.Pagos WHERE idOrden = 4;', 51008),

(14, 'Reducir mano de obra por debajo de lo cobrado',
 N'EXEC dbo.SP_RegistrarPago 4,33999.99,1;
   UPDATE dbo.OrdenesReparacion SET manoObra = manoObra - 1
   WHERE idOrden = 4;', 51009),

(15, 'Eliminar repuesto por debajo de lo cobrado',
 N'DELETE FROM dbo.DetalleReparacion
   WHERE idOrden = 4;', 51009),

(16, 'Entregar orden con deuda',
 N'UPDATE dbo.OrdenesReparacion SET idEstado = 4
   WHERE idOrden = 4;', 51010),

(17, 'Modificar importe de orden entregada',
 N'UPDATE dbo.OrdenesReparacion SET manoObra = manoObra + 1
   WHERE idOrden = 1;', 51009),

(18, 'Lote mixto con pago invalido',
 N'INSERT INTO dbo.Pagos (idOrden,monto,idFormaPago)
   VALUES (4,1000,1),(9,1000,1);', 51006);

DECLARE @i INT = 1;
DECLARE @sql NVARCHAR(MAX);
DECLARE @nombre VARCHAR(100);
DECLARE @esperado INT;

WHILE @i <= 18
BEGIN
    SELECT @sql = sentencia,
           @nombre = nombre,
           @esperado = errorEsperado
    FROM @casos WHERE id = @i;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC sys.sp_executesql @sql;

        ROLLBACK TRANSACTION;

        THROW 51000, 'Se acepto una operacion invalida', 1;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() <> @esperado
            THROW;

        PRINT 'OK: rechazado ' + @nombre;
    END CATCH;

    SET @i = @i + 1;
END;

-- Verificar que las pruebas restauraron los datos.

IF (SELECT COUNT(*) FROM dbo.Pagos) <> 6
    THROW 51000, 'Se modificaron los pagos originales', 1;

IF NOT EXISTS (
    SELECT 1 FROM dbo.VW_SaldoOrdenes
    WHERE idOrden = 4
      AND totalPagado = 20000
      AND saldoPendiente = 34000
      AND idEstado = 3
)
    THROW 51000, 'No se restauro la orden original', 1;

PRINT 'TODAS LAS PRUEBAS DEL COMMIT 08 CORRECTAS';
GO
