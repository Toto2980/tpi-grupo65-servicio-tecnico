USE TPIGrupo65_ServicioTecnico;
GO

CREATE VIEW dbo.VW_OrdenesPendientes
AS
SELECT
    o.idOrden,
    c.apellidos,
    c.nombres,
    te.descripcion AS tipo,
    e.marca,
    e.modelo,
    t.apellidos AS ApellidoTecnico,
    t.nombres AS NombreTecnico,
    eo.descripcion AS estado,
    o.fechaIngreso,
    DATEDIFF(DAY, o.fechaIngreso, GETDATE()) AS DiasEnTaller
FROM dbo.OrdenesReparacion o
INNER JOIN dbo.Equipos e
    ON o.idEquipo = e.idEquipo
INNER JOIN dbo.Clientes c
    ON e.idCliente = c.idCliente
INNER JOIN dbo.Tecnicos t
    ON o.idTecnico = t.idTecnico
INNER JOIN dbo.TiposEquipo te
    ON e.idTipoEquipo = te.idTipoEquipo
INNER JOIN dbo.EstadosOrden eo
    ON o.idEstado = eo.idEstado
WHERE o.idEstado NOT IN (4, 5);
GO