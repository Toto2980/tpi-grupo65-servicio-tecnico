USE TPIGrupo65_ServicioTecnico;
GO

SET NOCOUNT ON;
SET XACT_ABORT OFF;

-- Verificar instalacion completa.

IF (SELECT COUNT(*) FROM sys.tables WHERE schema_id = SCHEMA_ID('dbo')) <> 11
    THROW 51000, 'Cantidad incorrecta de tablas', 1;

IF (SELECT COUNT(*) FROM sys.views WHERE schema_id = SCHEMA_ID('dbo')) <> 3
    THROW 51000, 'Cantidad incorrecta de vistas', 1;

IF (SELECT COUNT(*) FROM sys.procedures WHERE schema_id = SCHEMA_ID('dbo')) <> 3
    THROW 51000, 'Cantidad incorrecta de procedimientos', 1;

IF (SELECT COUNT(*) FROM sys.triggers WHERE parent_class = 1) <> 5
    THROW 51000, 'Cantidad incorrecta de triggers', 1;

PRINT 'OK: instalacion completa de objetos';

IF (SELECT COUNT(*) FROM dbo.TiposEquipo) <> 6
   OR (SELECT COUNT(*) FROM dbo.FormasPago) <> 4
   OR (SELECT COUNT(*) FROM dbo.EstadosOrden) <> 5
    THROW 51000, 'Catalogos incompletos', 1;

PRINT 'OK: tablas parametricas';

IF (SELECT COUNT(*) FROM dbo.Clientes) <> 6
   OR (SELECT COUNT(*) FROM dbo.Tecnicos) <> 4
   OR (SELECT COUNT(*) FROM dbo.Equipos) <> 8
   OR (SELECT COUNT(*) FROM dbo.Repuestos) <> 9
   OR (SELECT COUNT(*) FROM dbo.OrdenesReparacion) <> 10
   OR (SELECT COUNT(*) FROM dbo.DetalleReparacion) <> 9
   OR (SELECT COUNT(*) FROM dbo.Pagos) <> 6
   OR (SELECT COUNT(*) FROM dbo.HistorialEstados) <> 26
    THROW 51000, 'Datos iniciales incorrectos', 1;

PRINT 'OK: 93 registros iniciales';

IF EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE is_disabled = 1 OR is_not_trusted = 1
)
OR EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE is_disabled = 1 OR is_not_trusted = 1
)
    THROW 51000, 'Restricciones deshabilitadas', 1;

PRINT 'OK: restricciones habilitadas y confiables';

IF EXISTS (
    SELECT 1 FROM dbo.Repuestos WHERE stock < 0
)
OR EXISTS (
    SELECT 1 FROM dbo.VW_SaldoOrdenes
    WHERE totalPagado > totalOrden
)
    THROW 51000, 'Inconsistencia economica o de stock', 1;

PRINT 'OK: integridad de saldos y stock';

IF NOT EXISTS (
    SELECT 1 FROM dbo.HistorialEstados
    WHERE idOrden = 1
      AND idEstadoAnterior IS NULL
      AND idEstadoNuevo = 1
)
OR (
    SELECT COUNT(*) FROM dbo.HistorialEstados
    WHERE idEstadoAnterior IS NULL
      AND idEstadoNuevo = 1
) <> 10
    THROW 51000, 'Historial inicial incorrecto', 1;

PRINT 'OK: historial inicial';

-- Casos validos.

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Clientes
        (dni, apellidos, nombres, email)
    VALUES
        ('9999999', N'Añez', N'Prueba', NULL),
        ('99999999', N'Pérez', N'Prueba', 'prueba@example.com');

    IF NOT EXISTS (
        SELECT 1 FROM dbo.Clientes
        WHERE dni = '9999999'
          AND UNICODE(SUBSTRING(apellidos, 2, 1)) = 241
          AND email IS NULL
    )
        THROW 51000, 'Fallo Unicode o DNI valido', 1;

    PRINT 'OK: DNI valido de 7 y 8 digitos, Unicode y email opcional';

    UPDATE dbo.EstadosOrden
    SET descripcion = N'Ingreso de prueba'
    WHERE idEstado = 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.VW_OrdenesPendientes
        WHERE idOrden = 7
          AND estado = N'Ingreso de prueba'
    )
        THROW 51000, 'Fallo cambio de descripcion del catalogo', 1;

    PRINT 'OK: reglas independientes del texto del estado';

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- Operaciones invalidas.

DECLARE @casos TABLE (
    id INT PRIMARY KEY,
    nombre VARCHAR(100),
    sentencia NVARCHAR(MAX),
    errorEsperado INT
);

INSERT INTO @casos VALUES

(1, 'DNI cliente con letras',
 N'UPDATE dbo.Clientes SET dni = ''1234567A''
   WHERE idCliente = 1;', 547),

(2, 'DNI demasiado corto',
 N'UPDATE dbo.Clientes SET dni = ''123456''
   WHERE idCliente = 1;', 547),

(3, 'DNI con espacio',
 N'UPDATE dbo.Clientes SET dni = ''1234567 ''
   WHERE idCliente = 1;', 547),

(4, 'DNI duplicado',
 N'UPDATE dbo.Clientes
   SET dni = (SELECT dni FROM dbo.Clientes WHERE idCliente = 1)
   WHERE idCliente = 2;', 2627),

(5, 'DNI tecnico con letras',
 N'UPDATE dbo.Tecnicos SET dni = ''ABCDEFGH''
   WHERE idTecnico = 1;', 547),

(6, 'Email sin arroba',
 N'UPDATE dbo.Clientes SET email = ''correo.com''
   WHERE idCliente = 1;', 547),

(7, 'Email sin dominio',
 N'UPDATE dbo.Clientes SET email = ''correo@''
   WHERE idCliente = 1;', 547),

(8, 'Email con dos arrobas',
 N'UPDATE dbo.Clientes SET email = ''a@@b.com''
   WHERE idCliente = 1;', 547),

(9, 'Email con espacios',
 N'UPDATE dbo.Clientes SET email = ''a b@c.com''
   WHERE idCliente = 1;', 547),

(10, 'Tipo de equipo inexistente',
 N'UPDATE dbo.Equipos SET idTipoEquipo = 999
   WHERE idEquipo = 1;', 547),

(11, 'Estado inexistente',
 N'UPDATE dbo.OrdenesReparacion SET idEstado = 999
   WHERE idOrden = 7;', 547),

(12, 'Forma de pago inexistente',
 N'INSERT INTO dbo.Pagos (idOrden,monto,idFormaPago)
   VALUES (4,1000,999);', 547),

(13, 'Stock negativo',
 N'UPDATE dbo.Repuestos SET stock = -1
   WHERE idRepuesto = 1;', 547),

(14, 'Orden nueva entregada con deuda',
 N'INSERT INTO dbo.OrdenesReparacion
   (idEquipo,idTecnico,problema,idEstado,manoObra)
   VALUES (1,1,N''Prueba'',4,10000);', 51012),

(15, 'Orden nueva anulada',
 N'INSERT INTO dbo.OrdenesReparacion
   (idEquipo,idTecnico,problema,idEstado)
   VALUES (1,1,N''Prueba'',5);', 51012);

DECLARE @i INT = 1;
DECLARE @sql NVARCHAR(MAX);
DECLARE @nombre VARCHAR(100);
DECLARE @esperado INT;

WHILE @i <= 15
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

PRINT 'TODAS LAS PRUEBAS DE INTEGRIDAD CORRECTAS';
GO
