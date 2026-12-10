USE TPIGrupo65_ServicioTecnico;
GO

CREATE TRIGGER dbo.TR_ControlEstadoOrden
ON dbo.OrdenesReparacion
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Las nuevas ordenes deben comenzar en Ingresado.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.idOrden = i.idOrden
        WHERE d.idOrden IS NULL
          AND i.idEstado <> 1
    )
        THROW 51012, 'Las nuevas ordenes deben comenzar en Ingresado.', 1;

    -- Proteger los importes de ordenes finalizadas.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON d.idOrden = i.idOrden
        WHERE d.idEstado IN (4, 5)
          AND i.manoObra <> d.manoObra
    )
        THROW 51009, 'No se pueden modificar importes de ordenes finalizadas.', 1;

    -- No reducir el total por debajo del importe cobrado.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON d.idOrden = i.idOrden
        INNER JOIN dbo.VW_SaldoOrdenes v
            ON v.idOrden = i.idOrden
        WHERE i.manoObra <> d.manoObra
          AND v.totalPagado > v.totalOrden
    )
        THROW 51009, 'El total no puede ser menor al importe cobrado.', 1;

    -- No entregar una orden con saldo pendiente.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON d.idOrden = i.idOrden
        INNER JOIN dbo.VW_SaldoOrdenes v
            ON v.idOrden = i.idOrden
        WHERE i.idEstado = 4
          AND d.idEstado NOT IN (4, 5)
          AND v.totalPagado <> v.totalOrden
    )
        THROW 51010, 'No se puede entregar una orden con saldo pendiente.', 1;

    IF NOT UPDATE(idEstado)
        RETURN;

    -- Los estados Entregado y Anulado son definitivos.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON d.idOrden = i.idOrden
        WHERE d.idEstado IN (4, 5)
          AND i.idEstado <> d.idEstado
    )
        THROW 51003, 'No se puede cambiar el estado de una orden finalizada.', 1;

    DECLARE @devoluciones TABLE (
        idRepuesto INT PRIMARY KEY,
        cantidad BIGINT NOT NULL
    );

    -- Solo devolver stock cuando la orden pasa a Anulado.
    INSERT INTO @devoluciones
    SELECT dr.idRepuesto,
           SUM(CONVERT(BIGINT, dr.cantidad))
    FROM inserted i
    INNER JOIN deleted d ON d.idOrden = i.idOrden
    INNER JOIN dbo.DetalleReparacion dr
        ON dr.idOrden = i.idOrden
    WHERE i.idEstado = 5
      AND d.idEstado <> 5
    GROUP BY dr.idRepuesto;

    DECLARE @esperados INT;

    SELECT @esperados = COUNT(*)
    FROM @devoluciones;

    UPDATE r
    SET stock = CONVERT(BIGINT, r.stock) + d.cantidad
    FROM dbo.Repuestos r
    INNER JOIN @devoluciones d
        ON d.idRepuesto = r.idRepuesto
    WHERE CONVERT(BIGINT, r.stock) + d.cantidad
          <= 2147483647;

    IF @@ROWCOUNT <> @esperados
        THROW 51005, 'La devolucion supera el rango permitido de stock.', 1;
END
GO
