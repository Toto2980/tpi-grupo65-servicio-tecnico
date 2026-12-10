USE TPIGrupo65_ServicioTecnico;
GO

CREATE TRIGGER dbo.TR_ControlPagos
ON dbo.Pagos
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Los pagos registrados se conservan como historial.
    IF EXISTS (SELECT 1 FROM deleted)
        THROW 51008, 'No se pueden modificar ni eliminar pagos registrados.', 1;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        RETURN;

    DECLARE @ordenes TABLE (
        idOrden INT PRIMARY KEY
    );

    INSERT INTO @ordenes
    SELECT DISTINCT idOrden FROM inserted;

    -- Bloquear las ordenes involucradas.
    DECLARE @bloqueadas BIGINT;

    SELECT @bloqueadas = COUNT_BIG(*)
    FROM dbo.OrdenesReparacion o WITH (UPDLOCK, HOLDLOCK)
    INNER JOIN @ordenes a ON a.idOrden = o.idOrden;

    -- No cobrar ordenes finalizadas.
    IF EXISTS (
        SELECT 1
        FROM dbo.OrdenesReparacion o
        INNER JOIN @ordenes a ON a.idOrden = o.idOrden
        WHERE o.idEstado IN (4, 5)
    )
        THROW 51006, 'No se pueden registrar pagos en ordenes finalizadas.', 1;

    -- Validar el importe acumulado, incluyendo los nuevos pagos.
    IF EXISTS (
        SELECT 1
        FROM dbo.VW_SaldoOrdenes v
        INNER JOIN @ordenes a ON a.idOrden = v.idOrden
        WHERE v.totalPagado > v.totalOrden
    )
        THROW 51007, 'El pago supera el saldo pendiente.', 1;

    -- Si se completo el pago, finalizar la orden.
    UPDATE o
    SET idEstado = 4,
        fechaEntrega = CONVERT(DATE, GETDATE())
    FROM dbo.OrdenesReparacion o
    INNER JOIN @ordenes a ON a.idOrden = o.idOrden
    INNER JOIN dbo.VW_SaldoOrdenes v
        ON v.idOrden = o.idOrden
    WHERE v.totalPagado = v.totalOrden;
END
GO
