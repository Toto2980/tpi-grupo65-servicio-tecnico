USE TPIGrupo65_ServicioTecnico;
GO

CREATE VIEW dbo.VW_SaldoOrdenes
AS
SELECT
    o.idOrden,
    o.manoObra,
    ISNULL(d.totalRepuestos, 0) AS totalRepuestos,
    o.manoObra + ISNULL(d.totalRepuestos, 0) AS totalOrden,
    ISNULL(p.totalPagado, 0) AS totalPagado,

    -- Una orden anulada no tiene saldo exigible.
    -- Se conservan los importes historicos.
    CASE
        WHEN o.idEstado = 5 THEN 0
        ELSE o.manoObra + ISNULL(d.totalRepuestos, 0)
            - ISNULL(p.totalPagado, 0)
    END AS saldoPendiente,

    o.idEstado,
    e.descripcion AS estado

FROM dbo.OrdenesReparacion o

INNER JOIN dbo.EstadosOrden e
    ON e.idEstado = o.idEstado

LEFT JOIN (
    SELECT
        idOrden,
        CONVERT(DECIMAL(34,2),
            SUM(cantidad * precioUnitario)
        ) AS totalRepuestos
    FROM dbo.DetalleReparacion
    GROUP BY idOrden
) d ON o.idOrden = d.idOrden

LEFT JOIN (
    SELECT
        idOrden,
        CONVERT(DECIMAL(34,2),
            SUM(monto)
        ) AS totalPagado
    FROM dbo.Pagos
    GROUP BY idOrden
) p ON o.idOrden = p.idOrden;
GO
