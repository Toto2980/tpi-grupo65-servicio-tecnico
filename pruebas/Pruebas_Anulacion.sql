USE TPIGrupo65_ServicioTecnico;
GO

SET NOCOUNT ON;

DECLARE @stock8 INT, @stock9 INT;
DECLARE @pagos5 DECIMAL(18,2);
DECLARE @detalles5 INT;

SELECT @stock8 = stock FROM dbo.Repuestos WHERE idRepuesto = 8;
SELECT @stock9 = stock FROM dbo.Repuestos WHERE idRepuesto = 9;

SELECT @pagos5 = SUM(monto)
FROM dbo.Pagos WHERE idOrden = 5;

SELECT @detalles5 = COUNT(*)
FROM dbo.DetalleReparacion WHERE idOrden = 5;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Baja logica con pagos.
    DELETE FROM dbo.OrdenesReparacion WHERE idOrden = 5;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.OrdenesReparacion
        WHERE idOrden = 5 AND idEstado = 5
    )
        THROW 51000, 'Fallo baja logica', 1;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 8) <> @stock8 + 1
        THROW 51000, 'Fallo devolucion de stock', 1;

    IF ISNULL((SELECT SUM(monto) FROM dbo.Pagos WHERE idOrden = 5), 0) <> @pagos5
        THROW 51000, 'Se perdieron pagos', 1;

    IF (SELECT COUNT(*) FROM dbo.DetalleReparacion WHERE idOrden = 5) <> @detalles5
        THROW 51000, 'Se perdieron detalles', 1;

    PRINT 'OK: baja logica conserva pagos y detalle y devuelve stock';

    -- Intentar anular nuevamente.
    DELETE FROM dbo.OrdenesReparacion WHERE idOrden = 5;

    UPDATE dbo.OrdenesReparacion
    SET idEstado = 5 WHERE idOrden = 5;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 8) <> @stock8 + 1
        THROW 51000, 'Stock devuelto dos veces', 1;

    IF (
        SELECT COUNT(*) FROM dbo.HistorialEstados
        WHERE idOrden = 5 AND idEstadoNuevo = 5
    ) <> 1
        THROW 51000, 'Historial de anulacion duplicado', 1;

    PRINT 'OK: anulacion repetida no duplica stock ni historial';

    -- Anulacion directa mediante UPDATE.
    UPDATE dbo.OrdenesReparacion
    SET idEstado = 5 WHERE idOrden = 6;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 9) <> @stock9 + 1
        THROW 51000, 'Fallo anulacion directa', 1;

    DELETE FROM dbo.OrdenesReparacion WHERE idOrden = 6;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 9) <> @stock9 + 1
        THROW 51000, 'Doble devolucion luego de UPDATE', 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.OrdenesReparacion
        WHERE idOrden = 6 AND idEstado = 5
    )
        THROW 51000, 'Se perdio una orden anulada', 1;

    PRINT 'OK: UPDATE directo devuelve stock una sola vez';

    ROLLBACK TRANSACTION;

    -- Baja logica y fisica simultanea.
    BEGIN TRANSACTION;

    DELETE FROM dbo.OrdenesReparacion WHERE idOrden IN (5, 6);

    IF NOT EXISTS (
        SELECT 1 FROM dbo.OrdenesReparacion
        WHERE idOrden = 5 AND idEstado = 5
    )
        THROW 51000, 'Fallo baja logica multiple', 1;

    IF EXISTS (
        SELECT 1 FROM dbo.OrdenesReparacion WHERE idOrden = 6
    )
        THROW 51000, 'Fallo baja fisica multiple', 1;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 8) <> @stock8 + 1
       OR (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 9) <> @stock9 + 1
        THROW 51000, 'Fallo stock en baja multiple', 1;

    PRINT 'OK: baja logica y fisica simultanea';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- Operaciones prohibidas.

DECLARE @casos TABLE (
    id INT PRIMARY KEY,
    nombre VARCHAR(100),
    sentencia NVARCHAR(MAX),
    errorEsperado INT
);

INSERT INTO @casos VALUES

(1, 'DELETE de orden entregada',
 N'DELETE FROM dbo.OrdenesReparacion WHERE idOrden = 1;', 51004),

(2, 'DELETE mixto con orden entregada',
 N'DELETE FROM dbo.OrdenesReparacion WHERE idOrden IN (1, 5);', 51004),

(3, 'Anular orden entregada por UPDATE',
 N'UPDATE dbo.OrdenesReparacion SET idEstado = 5 WHERE idOrden = 1;', 51003),

(4, 'Reabrir orden entregada',
 N'UPDATE dbo.OrdenesReparacion SET idEstado = 1 WHERE idOrden = 1;', 51003),

(5, 'Reactivar orden anulada',
 N'UPDATE dbo.OrdenesReparacion SET idEstado = 1 WHERE idOrden = 9;', 51003),

(6, 'Eliminar detalle de orden anulada',
 N'UPDATE dbo.OrdenesReparacion SET idEstado = 5 WHERE idOrden = 6;
   DELETE FROM dbo.DetalleReparacion WHERE idOrden = 6;', 51002);

DECLARE @i INT = 1;
DECLARE @sql NVARCHAR(MAX);
DECLARE @nombre VARCHAR(100);
DECLARE @esperado INT;

WHILE @i <= 6
BEGIN
    SELECT @sql = sentencia,
           @nombre = nombre,
           @esperado = errorEsperado
    FROM @casos WHERE id = @i;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC sys.sp_executesql @sql;

        ROLLBACK TRANSACTION;

        THROW 51000, 'Se acepto una operacion prohibida', 1;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() <> @esperado
            THROW;

        PRINT 'OK: rechazado ' + @nombre;
    END CATCH;

    SET @i = @i + 1;
END;

IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 8) <> @stock8
   OR (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 9) <> @stock9
    THROW 51000, 'El stock original no fue restaurado', 1;

PRINT 'TODAS LAS PRUEBAS DEL COMMIT 06 CORRECTAS';
GO
