USE TPIGrupo65_ServicioTecnico;
GO

CREATE PROCEDURE dbo.SP_ReporteTecnico
    @fechaDesde DATE,
    @fechaHasta DATE
AS
BEGIN
    SET NOCOUNT ON;

    IF @fechaDesde IS NULL OR @fechaHasta IS NULL
    BEGIN
        RAISERROR('Debe informar ambas fechas.', 16, 1);
        RETURN;
    END;

    IF @fechaDesde > @fechaHasta
    BEGIN
        RAISERROR('La fecha desde no puede ser mayor que la fecha hasta.', 16, 1);
        RETURN;
    END;

    SELECT
        t.idTecnico,
        t.apellidos + N', ' + t.nombres AS tecnico,

        SUM(CASE
            WHEN o.idOrden IS NOT NULL THEN 1
            ELSE 0
        END) AS ordenesAtendidas,

        SUM(CASE
            WHEN o.idEstado = 4 THEN 1
            ELSE 0
        END) AS ordenesEntregadas,

        SUM(CASE
            WHEN o.idEstado = 4 THEN v.totalOrden
            ELSE 0
        END) AS totalFacturado

    FROM dbo.Tecnicos t

    LEFT JOIN dbo.OrdenesReparacion o
        ON o.idTecnico = t.idTecnico
        AND o.fechaIngreso BETWEEN @fechaDesde AND @fechaHasta
        AND o.idEstado <> 5

    LEFT JOIN dbo.VW_SaldoOrdenes v
        ON v.idOrden = o.idOrden

    GROUP BY t.idTecnico, t.apellidos, t.nombres
    ORDER BY totalFacturado DESC, tecnico;
END
GO
