USE TPIGrupo65_ServicioTecnico;
GO

CREATE TRIGGER dbo.TR_ControlEstadoOrden
ON dbo.OrdenesReparacion
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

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
