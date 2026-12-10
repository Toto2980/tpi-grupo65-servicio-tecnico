USE TPIGrupo65_ServicioTecnico;
GO

-- TR_DescontarStock

-- Caso 1: hay stock suficiente. Stock esperado: 13.
BEGIN TRANSACTION;

SELECT idRepuesto, descripcion, stock AS stockAntes
FROM dbo.Repuestos WHERE idRepuesto = 4;

INSERT INTO dbo.DetalleReparacion
    (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES (7, 4, 2, 12000);

SELECT idRepuesto, descripcion, stock AS stockDespues
FROM dbo.Repuestos WHERE idRepuesto = 4;

ROLLBACK TRANSACTION;
GO

-- Caso 2: stock insuficiente.
BEGIN TRANSACTION;

INSERT INTO dbo.DetalleReparacion
    (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES (8, 9, 2, 55000);

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;
GO

-- Verificar que no se modificaron los datos.
SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 9;

SELECT COUNT(*) AS renglonesOrden8
FROM dbo.DetalleReparacion WHERE idOrden = 8;
GO

-- Caso 3: varias filas del mismo repuesto.
-- Stock esperado: 18.
BEGIN TRANSACTION;

INSERT INTO dbo.DetalleReparacion
    (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES
    (7, 7, 1, 6000),
    (8, 7, 1, 6000);

SELECT idRepuesto, stock AS stockDespues
FROM dbo.Repuestos WHERE idRepuesto = 7;

ROLLBACK TRANSACTION;
GO

-- Caso 4: stock insuficiente para varias filas.
BEGIN TRANSACTION;

INSERT INTO dbo.DetalleReparacion
    (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES
    (7, 9, 1, 55000),
    (8, 9, 1, 55000);

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;
GO


-- TR_AnularOrden

-- Caso 5: orden activa con pagos.
-- La orden 5 pasa a Anulado y devuelve stock.
BEGIN TRANSACTION;

DELETE FROM dbo.OrdenesReparacion WHERE idOrden = 5;

SELECT idOrden, idEstado
FROM dbo.OrdenesReparacion WHERE idOrden = 5;

SELECT idRepuesto, stock
FROM dbo.Repuestos WHERE idRepuesto = 8;

SELECT idOrden, idEstadoAnterior, idEstadoNuevo
FROM dbo.HistorialEstados WHERE idOrden = 5;

ROLLBACK TRANSACTION;
GO

-- Caso 6: baja fisica de orden sin pagos.
BEGIN TRANSACTION;

DELETE FROM dbo.OrdenesReparacion WHERE idOrden = 6;

SELECT COUNT(*) AS ordenesConId6
FROM dbo.OrdenesReparacion WHERE idOrden = 6;

SELECT COUNT(*) AS renglonesDetalle
FROM dbo.DetalleReparacion WHERE idOrden = 6;

SELECT idRepuesto, stock AS stockDespues
FROM dbo.Repuestos WHERE idRepuesto = 9;

ROLLBACK TRANSACTION;
GO

-- Caso 7: baja logica y fisica en una sola sentencia.
BEGIN TRANSACTION;

DELETE FROM dbo.OrdenesReparacion WHERE idOrden IN (5, 7);

SELECT idOrden, idEstado
FROM dbo.OrdenesReparacion WHERE idOrden IN (5, 7);

ROLLBACK TRANSACTION;
GO

-- TR_HistorialEstado

-- Caso 8: cambio de estado.
-- Debe mostrar el estado inicial y el cambio de 1 a 3.
BEGIN TRANSACTION;

UPDATE dbo.OrdenesReparacion
SET idEstado = 3
WHERE idOrden = 7;

SELECT idOrden, idEstadoAnterior,
       idEstadoNuevo, fechaCambio
FROM dbo.HistorialEstados
WHERE idOrden = 7;

ROLLBACK TRANSACTION;
GO

-- Caso 9: modificar el diagnostico.
-- Debe conservar solamente el registro inicial.
BEGIN TRANSACTION;

UPDATE dbo.OrdenesReparacion
SET diagnostico = 'Placa con falla'
WHERE idOrden = 7;

SELECT COUNT(*) AS filasHistorialOrden7
FROM dbo.HistorialEstados
WHERE idOrden = 7;

ROLLBACK TRANSACTION;
GO

-- Caso 10: actualizar varias ordenes.
-- Dos registros iniciales y dos cambios nuevos.
BEGIN TRANSACTION;

UPDATE dbo.OrdenesReparacion
SET idEstado = 3
WHERE idOrden IN (7, 8);

SELECT idOrden, idEstadoAnterior, idEstadoNuevo
FROM dbo.HistorialEstados
WHERE idOrden IN (7, 8);

ROLLBACK TRANSACTION;
GO

-- Caso 11: historial inicial y cambios de estado.
SET NOCOUNT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF (SELECT COUNT(*) FROM dbo.HistorialEstados) <> 26
        THROW 51000, 'Cantidad incorrecta de historial inicial', 1;

    IF EXISTS (
        SELECT 1
        FROM dbo.OrdenesReparacion o
        WHERE NOT EXISTS (
            SELECT 1
            FROM dbo.HistorialEstados h
            WHERE h.idOrden = o.idOrden
              AND h.idEstadoAnterior IS NULL
              AND h.idEstadoNuevo = 1
              AND CONVERT(DATE, h.fechaCambio) = o.fechaIngreso
        )
    )
        THROW 51000, 'Orden de ejemplo sin historial inicial', 1;

    PRINT 'OK: 26 registros de historial';

    DECLARE @nuevas TABLE (idOrden INT);

    INSERT INTO dbo.OrdenesReparacion
        (idEquipo, idTecnico, problema)
    OUTPUT inserted.idOrden INTO @nuevas
    VALUES
        (1, 1, N'Prueba historial A'),
        (2, 2, N'Prueba historial B');

    IF EXISTS (
        SELECT n.idOrden
        FROM @nuevas n
        LEFT JOIN dbo.HistorialEstados h
            ON h.idOrden = n.idOrden
           AND h.idEstadoAnterior IS NULL
           AND h.idEstadoNuevo = 1
        GROUP BY n.idOrden
        HAVING COUNT(h.idHistorial) <> 1
    )
        THROW 51000, 'Fallo registro inicial multiple', 1;

    PRINT 'OK: INSERT multiple registra ambos estados iniciales';

    UPDATE dbo.OrdenesReparacion
    SET diagnostico = N'Prueba'
    WHERE idOrden IN (SELECT idOrden FROM @nuevas);

    UPDATE dbo.OrdenesReparacion
    SET idEstado = idEstado
    WHERE idOrden IN (SELECT idOrden FROM @nuevas);

    IF (
        SELECT COUNT(*)
        FROM dbo.HistorialEstados
        WHERE idOrden IN (SELECT idOrden FROM @nuevas)
    ) <> 2
        THROW 51000, 'Se generaron registros innecesarios', 1;

    PRINT 'OK: modificar otros campos o repetir estado no genera historial';

    UPDATE dbo.OrdenesReparacion
    SET idEstado = 3
    WHERE idOrden IN (SELECT idOrden FROM @nuevas);

    IF (
        SELECT COUNT(*)
        FROM dbo.HistorialEstados
        WHERE idOrden IN (SELECT idOrden FROM @nuevas)
          AND idEstadoAnterior = 1
          AND idEstadoNuevo = 3
    ) <> 2
        THROW 51000, 'Fallo cambio de estado multiple', 1;

    PRINT 'OK: cambio multiple de estado';

    EXEC dbo.SP_RegistrarOrden 1, 1, N'Prueba historial SP';

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.OrdenesReparacion o
        INNER JOIN dbo.HistorialEstados h
            ON h.idOrden = o.idOrden
        WHERE o.problema = N'Prueba historial SP'
          AND h.idEstadoAnterior IS NULL
          AND h.idEstadoNuevo = 1
    )
        THROW 51000, 'El procedimiento no genero historial inicial', 1;

    PRINT 'OK: historial desde procedimiento almacenado';

    ROLLBACK TRANSACTION;

    PRINT 'TODAS LAS PRUEBAS DEL COMMIT 04 CORRECTAS';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
