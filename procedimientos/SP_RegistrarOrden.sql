USE TPIGrupo65_ServicioTecnico;
GO

CREATE PROCEDURE dbo.SP_RegistrarOrden
    @idEquipo INT,
    @idTecnico INT,
    @problema NVARCHAR(300)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.Equipos
        WHERE idEquipo = @idEquipo
    )
    BEGIN
        RAISERROR('El equipo indicado no existe.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.Tecnicos
        WHERE idTecnico = @idTecnico
    )
    BEGIN
        RAISERROR('El tecnico indicado no existe.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.Tecnicos
        WHERE idTecnico = @idTecnico
          AND activo = 1
    )
    BEGIN
        RAISERROR('El tecnico indicado esta inactivo.', 16, 1);
        RETURN;
    END;

    IF @problema IS NULL
       OR LEN(LTRIM(RTRIM(@problema))) = 0
    BEGIN
        RAISERROR('Debe informar el problema del equipo.', 16, 1);
        RETURN;
    END;

    -- Un unico INSERT es atomico.
    -- Los DEFAULT completan fecha, estado y mano de obra.
    -- El trigger registra el estado inicial.

    INSERT INTO dbo.OrdenesReparacion
        (idEquipo, idTecnico, problema)
    VALUES
        (@idEquipo, @idTecnico, @problema);

    SELECT CONVERT(INT, SCOPE_IDENTITY()) AS idOrden;
END
GO
