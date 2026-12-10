USE TPIGrupo65_ServicioTecnico;
GO

SET NOCOUNT ON;
SET XACT_ABORT OFF;

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @nueva TABLE (idOrden INT);

    INSERT INTO @nueva
    EXEC dbo.SP_RegistrarOrden 1, 1, N'Problema de conexión';

    DECLARE @idOrden INT;
    SELECT @idOrden = idOrden FROM @nueva;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.OrdenesReparacion
        WHERE idOrden = @idOrden
          AND idEstado = 1
          AND manoObra = 0
          AND fechaEntrega IS NULL
          AND fechaIngreso = CONVERT(DATE, GETDATE())
          AND problema = N'Problema de conexión'
    )
        THROW 51000, 'Fallo registro de orden', 1;

    PRINT 'OK: registro de orden y valores por defecto';

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.HistorialEstados
        WHERE idOrden = @idOrden
          AND idEstadoAnterior IS NULL
          AND idEstadoNuevo = 1
    )
        THROW 51000, 'Fallo historial inicial', 1;

    PRINT 'OK: historial inicial';

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- Verificar resultados del reporte.

DECLARE @reporte TABLE (
    idTecnico INT,
    tecnico NVARCHAR(202),
    ordenesAtendidas INT,
    ordenesEntregadas INT,
    totalFacturado DECIMAL(38,2)
);

INSERT INTO @reporte
EXEC dbo.SP_ReporteTecnico '20260801', '20261031';

IF (SELECT COUNT(*) FROM @reporte) <> 4
    THROW 51000, 'Cantidad incorrecta de tecnicos', 1;

IF NOT EXISTS (
    SELECT 1 FROM @reporte
    WHERE idTecnico = 2
      AND ordenesAtendidas = 4
      AND ordenesEntregadas = 2
      AND totalFacturado = 146000
)
    THROW 51000, 'Fallo reporte de Diaz', 1;

IF NOT EXISTS (
    SELECT 1 FROM @reporte
    WHERE idTecnico = 1
      AND ordenesAtendidas = 4
      AND ordenesEntregadas = 1
      AND totalFacturado = 110000
)
    THROW 51000, 'Fallo reporte de Lopez', 1;

IF NOT EXISTS (
    SELECT 1 FROM @reporte
    WHERE idTecnico = 3
      AND ordenesAtendidas = 1
      AND ordenesEntregadas = 0
      AND totalFacturado = 0
)
    THROW 51000, 'Fallo reporte de Romero', 1;

IF NOT EXISTS (
    SELECT 1 FROM @reporte
    WHERE idTecnico = 4
      AND ordenesAtendidas = 0
      AND ordenesEntregadas = 0
      AND totalFacturado = 0
)
    THROW 51000, 'Fallo reporte de Medina', 1;

PRINT 'OK: reporte completo y exclusion de anuladas';

SELECT * FROM @reporte;

DELETE FROM @reporte;

INSERT INTO @reporte
EXEC dbo.SP_ReporteTecnico '20260801', '20260831';

IF (SELECT SUM(ordenesAtendidas) FROM @reporte) <> 2
   OR (SELECT SUM(ordenesEntregadas) FROM @reporte) <> 2
   OR (SELECT SUM(totalFacturado) FROM @reporte) <> 170000
    THROW 51000, 'Fallo reporte de agosto', 1;

PRINT 'OK: filtro de fechas';

DELETE FROM @reporte;

INSERT INTO @reporte
EXEC dbo.SP_ReporteTecnico '20000101', '20000131';

IF (SELECT COUNT(*) FROM @reporte) <> 4
   OR EXISTS (
       SELECT 1 FROM @reporte
       WHERE ordenesAtendidas <> 0
          OR ordenesEntregadas <> 0
          OR totalFacturado <> 0
   )
    THROW 51000, 'Fallo reporte sin actividad', 1;

PRINT 'OK: reporte sin actividad';

-- Casos invalidos.

DECLARE @casos TABLE (
    id INT PRIMARY KEY,
    nombre VARCHAR(100),
    sentencia NVARCHAR(MAX),
    mensajeEsperado NVARCHAR(200)
);

INSERT INTO @casos VALUES

(1, 'Equipo inexistente',
 N'EXEC dbo.SP_RegistrarOrden 999,1,N''Prueba'';',
 N'El equipo indicado no existe.'),

(2, 'Tecnico inexistente',
 N'EXEC dbo.SP_RegistrarOrden 1,999,N''Prueba'';',
 N'El tecnico indicado no existe.'),

(3, 'Tecnico inactivo',
 N'EXEC dbo.SP_RegistrarOrden 1,4,N''Prueba'';',
 N'El tecnico indicado esta inactivo.'),

(4, 'Problema nulo',
 N'EXEC dbo.SP_RegistrarOrden 1,1,NULL;',
 N'Debe informar el problema del equipo.'),

(5, 'Problema vacio',
 N'EXEC dbo.SP_RegistrarOrden 1,1,N'''';',
 N'Debe informar el problema del equipo.'),

(6, 'Problema con espacios',
 N'EXEC dbo.SP_RegistrarOrden 1,1,N''   '';',
 N'Debe informar el problema del equipo.'),

(7, 'Fechas invertidas',
 N'EXEC dbo.SP_ReporteTecnico ''20261031'',''20260801'';',
 N'La fecha desde no puede ser mayor que la fecha hasta.'),

(8, 'Fecha desde nula',
 N'EXEC dbo.SP_ReporteTecnico NULL,''20261031'';',
 N'Debe informar ambas fechas.'),

(9, 'Fecha hasta nula',
 N'EXEC dbo.SP_ReporteTecnico ''20260801'',NULL;',
 N'Debe informar ambas fechas.'),

(10, 'Ambas fechas nulas',
 N'EXEC dbo.SP_ReporteTecnico NULL,NULL;',
 N'Debe informar ambas fechas.');

DECLARE @i INT = 1;
DECLARE @sql NVARCHAR(MAX);
DECLARE @nombre VARCHAR(100);
DECLARE @mensaje NVARCHAR(200);

WHILE @i <= 10
BEGIN
    SELECT @sql = sentencia,
           @nombre = nombre,
           @mensaje = mensajeEsperado
    FROM @casos WHERE id = @i;

    BEGIN TRY
        EXEC sys.sp_executesql @sql;

        THROW 51000, 'Se acepto una operacion invalida', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 50000
           OR ERROR_MESSAGE() <> @mensaje
            THROW;

        PRINT 'OK: rechazado ' + @nombre;
    END CATCH;

    SET @i = @i + 1;
END;

-- Comprobar que un error de validacion del SP
-- no revierte trabajo previo del llamador.

BEGIN TRANSACTION;

UPDATE dbo.OrdenesReparacion
SET diagnostico = N'Prueba transaccion externa'
WHERE idOrden = 7;

BEGIN TRY
    EXEC dbo.SP_RegistrarOrden 999, 1, N'Prueba';

    THROW 51000, 'Se acepto equipo inexistente', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50000
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END;

    IF @@TRANCOUNT <> 1 OR XACT_STATE() <> 1
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51000, 'Se altero la transaccion externa', 1;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.OrdenesReparacion
        WHERE idOrden = 7
          AND diagnostico = N'Prueba transaccion externa'
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 51000, 'Se perdio el trabajo del llamador', 1;
    END;

    PRINT 'OK: se conserva la transaccion externa';
END CATCH;

ROLLBACK TRANSACTION;

IF (SELECT COUNT(*) FROM dbo.OrdenesReparacion) <> 10
    THROW 51000, 'Se modificaron las ordenes originales', 1;

PRINT 'TODAS LAS PRUEBAS DEL COMMIT 09 CORRECTAS';
GO
