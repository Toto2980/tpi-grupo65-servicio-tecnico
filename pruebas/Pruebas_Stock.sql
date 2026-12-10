USE TPIGrupo65_ServicioTecnico;
GO

SET NOCOUNT ON;

DECLARE @stock4 INT, @stock7 INT, @stock9 INT;

SELECT @stock4 = stock FROM dbo.Repuestos WHERE idRepuesto = 4;
SELECT @stock7 = stock FROM dbo.Repuestos WHERE idRepuesto = 7;
SELECT @stock9 = stock FROM dbo.Repuestos WHERE idRepuesto = 9;

BEGIN TRY
    BEGIN TRANSACTION;

    -- INSERT
    INSERT INTO dbo.DetalleReparacion
        (idOrden, idRepuesto, cantidad, precioUnitario)
    VALUES (7, 4, 2, 12000);

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4 - 2
        THROW 51000, 'Fallo INSERT', 1;

    PRINT 'OK: INSERT descuenta stock';

    -- Aumentar cantidad
    UPDATE dbo.DetalleReparacion
    SET cantidad = 3
    WHERE idOrden = 7 AND idRepuesto = 4;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4 - 3
        THROW 51000, 'Fallo aumento', 1;

    PRINT 'OK: aumento de cantidad';

    -- Reducir cantidad
    UPDATE dbo.DetalleReparacion
    SET cantidad = 1
    WHERE idOrden = 7 AND idRepuesto = 4;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4 - 1
        THROW 51000, 'Fallo reduccion', 1;

    PRINT 'OK: reduccion de cantidad';

    -- Cambiar solo precio
    UPDATE dbo.DetalleReparacion
    SET precioUnitario = 13000
    WHERE idOrden = 7 AND idRepuesto = 4;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4 - 1
        THROW 51000, 'El precio modifico el stock', 1;

    PRINT 'OK: cambiar precio no modifica stock';

    -- Cambiar repuesto
    UPDATE dbo.DetalleReparacion
    SET idRepuesto = 7
    WHERE idOrden = 7 AND idRepuesto = 4;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4
       OR (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 7) <> @stock7 - 1
        THROW 51000, 'Fallo cambio de repuesto', 1;

    PRINT 'OK: cambio de repuesto';

    -- INSERT multiple
    INSERT INTO dbo.DetalleReparacion
        (idOrden, idRepuesto, cantidad, precioUnitario)
    VALUES (7, 4, 1, 12000), (8, 4, 2, 12000);

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4 - 3
        THROW 51000, 'Fallo INSERT multiple', 1;

    PRINT 'OK: INSERT multiple';

    -- UPDATE multiple
    UPDATE dbo.DetalleReparacion
    SET cantidad = cantidad + 1
    WHERE idOrden IN (7, 8) AND idRepuesto = 4;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4 - 5
        THROW 51000, 'Fallo UPDATE multiple', 1;

    PRINT 'OK: UPDATE multiple';

    -- DELETE multiple
    DELETE FROM dbo.DetalleReparacion
    WHERE idOrden IN (7, 8);

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4
       OR (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 7) <> @stock7
        THROW 51000, 'Fallo DELETE multiple', 1;

    PRINT 'OK: DELETE devuelve stock';

    -- Anular orden sin pagos.
    DELETE FROM dbo.OrdenesReparacion
    WHERE idOrden = 6;

    IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 9) <> @stock9 + 1
        THROW 51000, 'Devolucion de stock incorrecta', 1;

    IF EXISTS (
        SELECT 1 FROM dbo.OrdenesReparacion WHERE idOrden = 6
    )
        THROW 51000, 'La orden no fue eliminada', 1;

    PRINT 'OK: baja fisica devuelve stock una sola vez';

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
(1, 'INSERT sin stock',
 N'INSERT INTO dbo.DetalleReparacion
   (idOrden,idRepuesto,cantidad,precioUnitario)
   VALUES (7,4,1,12000),(8,9,2,55000);', 51001),

(2, 'UPDATE acumulado sin stock',
 N'INSERT INTO dbo.DetalleReparacion
   (idOrden,idRepuesto,cantidad,precioUnitario)
   VALUES (7,4,2,12000),(8,4,2,12000);
   UPDATE dbo.DetalleReparacion SET cantidad = 8
   WHERE idOrden IN (7,8) AND idRepuesto = 4;', 51001),

(3, 'INSERT en orden anulada',
 N'INSERT INTO dbo.DetalleReparacion
   (idOrden,idRepuesto,cantidad,precioUnitario)
   VALUES (9,4,1,12000);', 51002),

(4, 'UPDATE en orden entregada',
 N'UPDATE dbo.DetalleReparacion
   SET precioUnitario = precioUnitario + 1
   WHERE idOrden = 1;', 51002),

(5, 'DELETE en orden entregada',
 N'DELETE FROM dbo.DetalleReparacion
   WHERE idOrden = 1;', 51002);

DECLARE @i INT = 1;
DECLARE @sql NVARCHAR(MAX);
DECLARE @nombre VARCHAR(100);
DECLARE @esperado INT;

WHILE @i <= 5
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

-- Comprobar que todas las pruebas dejaron el stock original.

IF (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 4) <> @stock4
   OR (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 7) <> @stock7
   OR (SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 9) <> @stock9
    THROW 51000, 'El stock original no fue restaurado', 1;

PRINT 'TODAS LAS PRUEBAS DEL COMMIT 05 CORRECTAS';
GO
