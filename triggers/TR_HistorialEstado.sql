
USE TPIGrupo65_ServicioTecnico;
GO

CREATE TRIGGER dbo.TR_HistorialEstado
ON dbo.OrdenesReparacion
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(idEstado)
        RETURN;

    INSERT INTO dbo.HistorialEstados
        (idOrden, idEstadoAnterior, idEstadoNuevo)
    SELECT i.idOrden, d.idEstado, i.idEstado
    FROM inserted i
        INNER JOIN deleted d ON d.idOrden = i.idOrden
    WHERE i.idEstado <> d.idEstado;
END
GO