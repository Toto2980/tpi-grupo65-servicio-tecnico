USE TPIGrupo65_ServicioTecnico;
GO

-- TR_DescontarStock

-- Caso 1: hay stock suficiente. Stock esperado: 13.
BEGIN TRANSACTION;

SELECT idRepuesto, descripcion, stock AS stockAntes
FROM dbo.Repuestos WHERE idRepuesto = 4;

INSERT INTO dbo.DetalleReparacion
    (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES (7, 4, 2, 12000);

SELECT idRepuesto, descripcion, stock AS stockDespues
FROM dbo.Repuestos WHERE idRepuesto = 4;

ROLLBACK TRANSACTION;
GO

-- Caso 2: stock insuficiente.
BEGIN TRANSACTION;

INSERT INTO dbo.DetalleReparacion
    (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES (8, 9, 2, 55000);

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;
GO

-- Verificar que no se modificaron los datos.
SELECT stock FROM dbo.Repuestos WHERE idRepuesto = 9;

SELECT COUNT(*) AS renglonesOrden8
FROM dbo.DetalleReparacion WHERE idOrden = 8;
GO

-- Caso 3: varias filas del mismo repuesto.
-- Stock esperado: 18.
BEGIN TRANSACTION;

INSERT INTO dbo.DetalleReparacion
    (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES
    (7, 7, 1, 6000),
    (8, 7, 1, 6000);

SELECT idRepuesto, stock AS stockDespues
FROM dbo.Repuestos WHERE idRepuesto = 7;

ROLLBACK TRANSACTION;
GO

-- Caso 4: stock insuficiente para varias filas.
BEGIN TRANSACTION;

INSERT INTO dbo.DetalleReparacion
    (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES
    (7, 9, 1, 55000),
    (8, 9, 1, 55000);

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;
GO


-- TR_AnularOrden

-- Caso 5: orden con pagos.
-- La orden pasa a Anulado (5).
BEGIN TRANSACTION;

DELETE FROM dbo.OrdenesReparacion
WHERE idOrden = 1;

SELECT idOrden, idEstado
FROM dbo.OrdenesReparacion
WHERE idOrden = 1;

SELECT idOrden, idEstadoAnterior, idEstadoNuevo
FROM dbo.HistorialEstados
WHERE idOrden = 1
ORDER BY idHistorial;

ROLLBACK TRANSACTION;
GO

-- Caso 6: orden sin pagos.
-- Se elimina y el stock del repuesto 9 vuelve a 2.
BEGIN TRANSACTION;

DELETE FROM dbo.OrdenesReparacion
WHERE idOrden = 6;

SELECT COUNT(*) AS ordenesConId6
FROM dbo.OrdenesReparacion WHERE idOrden = 6;

SELECT COUNT(*) AS renglonesDetalle
FROM dbo.DetalleReparacion WHERE idOrden = 6;

SELECT idRepuesto, stock AS stockDespues
FROM dbo.Repuestos WHERE idRepuesto = 9;

ROLLBACK TRANSACTION;
GO

-- Caso 7: eliminar varias ordenes.
-- La orden 1 se anula y la 7 se elimina.
BEGIN TRANSACTION;

DELETE FROM dbo.OrdenesReparacion
WHERE idOrden IN (1, 7);

SELECT idOrden, idEstado
FROM dbo.OrdenesReparacion
WHERE idOrden IN (1, 7);

ROLLBACK TRANSACTION;
GO


-- TR_HistorialEstado

-- Caso 8: cambio de estado.
-- Ingresado (1) -> Listo (3).
BEGIN TRANSACTION;

UPDATE dbo.OrdenesReparacion
SET idEstado = 3
WHERE idOrden = 7;

SELECT idOrden, idEstadoAnterior,
       idEstadoNuevo, fechaCambio
FROM dbo.HistorialEstados
WHERE idOrden = 7;

ROLLBACK TRANSACTION;
GO

-- Caso 9: modificar el diagnostico.
-- No debe generar un cambio en el historial.
BEGIN TRANSACTION;

UPDATE dbo.OrdenesReparacion
SET diagnostico = 'Placa con falla'
WHERE idOrden = 7;

SELECT COUNT(*) AS filasHistorialOrden7
FROM dbo.HistorialEstados
WHERE idOrden = 7;

ROLLBACK TRANSACTION;
GO

-- Caso 10: actualizar varias ordenes.
-- Se deben registrar dos cambios de estado.
BEGIN TRANSACTION;

UPDATE dbo.OrdenesReparacion
SET idEstado = 3
WHERE idOrden IN (7, 8);

SELECT idOrden, idEstadoAnterior, idEstadoNuevo
FROM dbo.HistorialEstados
WHERE idOrden IN (7, 8);

ROLLBACK TRANSACTION;
GO