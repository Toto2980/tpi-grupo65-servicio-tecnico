USE TPIGrupo65_ServicioTecnico;
GO

CREATE TRIGGER dbo.TR_AnularOrden
ON dbo.OrdenesReparacion
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Ordenes con pagos: baja logica.
    UPDATE o
    SET o.idEstado = 5
    FROM dbo.OrdenesReparacion o
    INNER JOIN deleted d ON d.idOrden = o.idOrden
    WHERE EXISTS (
        SELECT 1 FROM dbo.Pagos p
        WHERE p.idOrden = d.idOrden
    )
    AND o.idEstado <> 5;

    -- Ordenes sin pagos: eliminar los detalles.
    -- TR_DescontarStock devuelve los repuestos automaticamente.
    DELETE dr
    FROM dbo.DetalleReparacion dr
    INNER JOIN deleted d ON d.idOrden = dr.idOrden
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.Pagos p
        WHERE p.idOrden = d.idOrden
    );

    -- Eliminar historial de ordenes sin pagos.
    DELETE h
    FROM dbo.HistorialEstados h
    INNER JOIN deleted d ON d.idOrden = h.idOrden
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.Pagos p
        WHERE p.idOrden = d.idOrden
    );

    -- Eliminar las ordenes sin pagos.
    DELETE o
    FROM dbo.OrdenesReparacion o
    INNER JOIN deleted d ON d.idOrden = o.idOrden
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.Pagos p
        WHERE p.idOrden = d.idOrden
    );
END
GO
