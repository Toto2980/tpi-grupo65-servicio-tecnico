USE TPIGrupo65_ServicioTecnico;
GO

CREATE TRIGGER dbo.TR_AnularOrden
ON dbo.OrdenesReparacion
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ordenes TABLE (
        idOrden INT PRIMARY KEY,
        idEstado INT NOT NULL,
        tienePagos BIT NOT NULL
    );

    INSERT INTO @ordenes
    SELECT o.idOrden, o.idEstado,
        CASE WHEN EXISTS (
            SELECT 1 FROM dbo.Pagos p WITH (UPDLOCK, HOLDLOCK)
            WHERE p.idOrden = o.idOrden
        ) THEN 1 ELSE 0 END
    FROM dbo.OrdenesReparacion o WITH (UPDLOCK, HOLDLOCK)
    INNER JOIN deleted d ON d.idOrden = o.idOrden;

    -- No eliminar ordenes entregadas.
    IF EXISTS (
        SELECT 1 FROM @ordenes WHERE idEstado = 4
    )
        THROW 51004, 'No se pueden eliminar ordenes entregadas.', 1;

    -- Baja logica de ordenes activas con pagos.
    UPDATE o
    SET idEstado = 5
    FROM dbo.OrdenesReparacion o
    INNER JOIN @ordenes a ON a.idOrden = o.idOrden
    WHERE a.tienePagos = 1
      AND a.idEstado NOT IN (4, 5);

    -- Baja fisica de ordenes activas sin pagos.
    -- El trigger de stock devuelve los repuestos.
    DELETE dr
    FROM dbo.DetalleReparacion dr
    INNER JOIN @ordenes a ON a.idOrden = dr.idOrden
    WHERE a.tienePagos = 0
      AND a.idEstado NOT IN (4, 5);

    DELETE h
    FROM dbo.HistorialEstados h
    INNER JOIN @ordenes a ON a.idOrden = h.idOrden
    WHERE a.tienePagos = 0
      AND a.idEstado NOT IN (4, 5);

    DELETE o
    FROM dbo.OrdenesReparacion o
    INNER JOIN @ordenes a ON a.idOrden = o.idOrden
    WHERE a.tienePagos = 0
      AND a.idEstado NOT IN (4, 5);
END
GO
