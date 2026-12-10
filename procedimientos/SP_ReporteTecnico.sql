USE TPIGrupo65_ServicioTecnico;
GO

CREATE PROCEDURE dbo.SP_ReporteTecnico
(
    @fechaDesde DATE,
    @fechaHasta DATE
)
AS
BEGIN
    IF @fechaDesde > @fechaHasta
    BEGIN
        RAISERROR('La fecha desde no puede ser mayor que la fecha hasta.', 16, 1);
        RETURN;
    END

    SELECT
        t.idTecnico,
        t.apellidos + ', ' + t.nombres AS tecnico,
        COUNT(o.idOrden) AS ordenesAtendidas,
        SUM(CASE
            WHEN o.idEstado = 4 THEN 1
            ELSE 0
        END) AS ordenesEntregadas,
        SUM(CASE
            WHEN o.idEstado = 4
                THEN o.manoObra + ISNULL(r.totalRepuestos, 0)
            ELSE 0
        END) AS totalFacturado
    FROM dbo.Tecnicos t

    LEFT JOIN dbo.OrdenesReparacion o
        ON o.idTecnico = t.idTecnico
        AND o.fechaIngreso BETWEEN @fechaDesde AND @fechaHasta
        AND o.idEstado <> 5

    LEFT JOIN
    (
        SELECT
            idOrden,
            SUM(cantidad * precioUnitario) AS totalRepuestos
        FROM dbo.DetalleReparacion
        GROUP BY idOrden
    ) r ON r.idOrden = o.idOrden

    GROUP BY t.idTecnico, t.apellidos, t.nombres
    ORDER BY totalFacturado DESC, tecnico;
END
GO