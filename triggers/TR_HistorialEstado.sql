USE TPIGrupo65_ServicioTecnico;
GO

CREATE TRIGGER dbo.TR_HistorialEstado
ON dbo.OrdenesReparacion
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.HistorialEstados
        (idOrden, idEstadoAnterior, idEstadoNuevo)
    SELECT i.idOrden, d.idEstado, i.idEstado
    FROM inserted i
    LEFT JOIN deleted d ON d.idOrden = i.idOrden
    WHERE d.idOrden IS NULL
       OR i.idEstado <> d.idEstado;
END
GO
