USE TPIGrupo65_ServicioTecnico;
GO

CREATE TRIGGER dbo.TR_DescontarStock
ON dbo.DetalleReparacion
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Bloquear las ordenes antes de validar sus importes.
    DECLARE @ordenesBloqueadas BIGINT;

    SELECT @ordenesBloqueadas = COUNT_BIG(*)
    FROM dbo.OrdenesReparacion o WITH (UPDLOCK, HOLDLOCK)
    INNER JOIN (
        SELECT idOrden FROM inserted
        UNION
        SELECT idOrden FROM deleted
    ) a ON a.idOrden = o.idOrden;

    -- No modificar detalles de ordenes finalizadas.
    IF EXISTS (
        SELECT 1
        FROM (
            SELECT idOrden FROM inserted
            UNION
            SELECT idOrden FROM deleted
        ) a
        INNER JOIN dbo.OrdenesReparacion o WITH (UPDLOCK, HOLDLOCK)
            ON o.idOrden = a.idOrden
        WHERE o.idEstado IN (4, 5)
    )
        THROW 51002, 'No se pueden modificar detalles de ordenes entregadas o anuladas.', 1;

    -- No reducir el total por debajo de lo ya cobrado.
    IF EXISTS (
        SELECT 1
        FROM dbo.VW_SaldoOrdenes v
        INNER JOIN (
            SELECT idOrden FROM inserted
            UNION
            SELECT idOrden FROM deleted
        ) a ON a.idOrden = v.idOrden
        WHERE v.totalPagado > v.totalOrden
    )
        THROW 51009, 'El total no puede ser menor al importe cobrado.', 1;

    -- Calcular la diferencia de cantidades por repuesto.
    DECLARE @movimientos TABLE (
        idRepuesto INT PRIMARY KEY,
        diferencia BIGINT NOT NULL
    );

    INSERT INTO @movimientos (idRepuesto, diferencia)
    SELECT idRepuesto, SUM(cantidad)
    FROM (
        SELECT idRepuesto, CONVERT(BIGINT, cantidad) AS cantidad
        FROM inserted

        UNION ALL

        SELECT idRepuesto, -CONVERT(BIGINT, cantidad)
        FROM deleted
    ) m
    GROUP BY idRepuesto
    HAVING SUM(cantidad) <> 0;

    DECLARE @esperados INT;

    SELECT @esperados = COUNT(*)
    FROM @movimientos;

    -- Validar y actualizar en una misma operacion.
    UPDATE r
    SET r.stock = CONVERT(BIGINT, r.stock) - m.diferencia
    FROM dbo.Repuestos r
    INNER JOIN @movimientos m
        ON m.idRepuesto = r.idRepuesto
    WHERE CONVERT(BIGINT, r.stock) - m.diferencia
          BETWEEN 0 AND 2147483647;

    IF @@ROWCOUNT <> @esperados
        THROW 51001, 'Stock insuficiente o fuera del rango permitido.', 1;
END
GO
