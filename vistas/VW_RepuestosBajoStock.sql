USE TPIGrupo65_ServicioTecnico;
GO

CREATE VIEW dbo.VW_RepuestosBajoStock
AS
SELECT
    r.idRepuesto,
    r.descripcion,
    r.precio,
    r.stock,
    ISNULL(u.unidadesUltimos30Dias, 0) AS unidadesUltimos30Dias,
    ISNULL(u.ordenesUltimos30Dias, 0) AS ordenesUltimos30Dias,
    ISNULL(u.ordenesPendientes, 0) AS ordenesPendientes
FROM dbo.Repuestos r
LEFT JOIN (
    SELECT
        dr.idRepuesto,

        -- Unidades asociadas a ordenes ingresadas
        -- durante los ultimos 30 dias calendario.
        SUM(CASE
            WHEN o.fechaIngreso BETWEEN
                DATEADD(DAY, -29, CONVERT(DATE, GETDATE()))
                AND CONVERT(DATE, GETDATE())
            THEN CONVERT(BIGINT, dr.cantidad)
            ELSE 0
        END) AS unidadesUltimos30Dias,

        COUNT_BIG(CASE
            WHEN o.fechaIngreso BETWEEN
                DATEADD(DAY, -29, CONVERT(DATE, GETDATE()))
                AND CONVERT(DATE, GETDATE())
            THEN 1
        END) AS ordenesUltimos30Dias,

        COUNT_BIG(CASE
            WHEN o.idEstado IN (1, 2, 3)
            THEN 1
        END) AS ordenesPendientes

    FROM dbo.DetalleReparacion dr
    INNER JOIN dbo.OrdenesReparacion o
        ON o.idOrden = dr.idOrden
    WHERE o.idEstado <> 5
    GROUP BY dr.idRepuesto
) u ON u.idRepuesto = r.idRepuesto
WHERE r.stock < 5;
GO
