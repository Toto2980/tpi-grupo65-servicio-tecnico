USE TPIGrupo65_ServicioTecnico;
GO

CREATE PROCEDURE dbo.SP_RegistrarPago
    @idOrden INT,
    @monto DECIMAL(10,2),
    @idFormaPago INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @transaccionPropia BIT = 0;
    DECLARE @savepointCreado BIT = 0;
    DECLARE @estado INT;
    DECLARE @saldo DECIMAL(36,2);
    DECLARE @idPago INT;

    BEGIN TRY

        IF @@TRANCOUNT = 0
        BEGIN
            BEGIN TRANSACTION;
            SET @transaccionPropia = 1;
        END
        ELSE
        BEGIN
            SAVE TRANSACTION RegistrarPago;
            SET @savepointCreado = 1;
        END;

        IF @monto IS NULL OR @monto <= 0
            THROW 51011, 'El monto debe ser mayor a cero.', 1;

        SELECT @estado = idEstado
        FROM dbo.OrdenesReparacion WITH (UPDLOCK, HOLDLOCK)
        WHERE idOrden = @idOrden;

        IF @estado IS NULL
            THROW 51011, 'La orden indicada no existe.', 1;

        IF @estado IN (4, 5)
            THROW 51006, 'No se pueden registrar pagos en ordenes finalizadas.', 1;

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.FormasPago
            WHERE idFormaPago = @idFormaPago
        )
            THROW 51011, 'La forma de pago indicada no existe.', 1;

        SELECT @saldo = saldoPendiente
        FROM dbo.VW_SaldoOrdenes
        WHERE idOrden = @idOrden;

        IF @monto > @saldo
            THROW 51007, 'El pago supera el saldo pendiente.', 1;

        INSERT INTO dbo.Pagos
            (idOrden, monto, idFormaPago)
        VALUES
            (@idOrden, @monto, @idFormaPago);

        SET @idPago = SCOPE_IDENTITY();

        -- El trigger valida el pago y actualiza
        -- el estado si se completo el importe.

        IF @transaccionPropia = 1
            COMMIT TRANSACTION;

        SELECT
            @idPago AS idPago,
            @idOrden AS idOrden,
            @monto AS montoRegistrado;

    END TRY
    BEGIN CATCH

        IF @transaccionPropia = 1 AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        ELSE IF @savepointCreado = 1 AND XACT_STATE() = 1
            ROLLBACK TRANSACTION RegistrarPago;

        THROW;

    END CATCH;
END
GO
