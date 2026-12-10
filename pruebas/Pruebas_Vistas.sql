

USE TPIGrupo65_ServicioTecnico;
GO

-- Caso 1: ordenes pendientes de entrega.
SELECT *
FROM dbo.VW_OrdenesPendientes
ORDER BY DiasEnTaller DESC;
GO

-- Caso 2: saldo de todas las ordenes.
SELECT *
FROM dbo.VW_SaldoOrdenes
ORDER BY idOrden;
GO

-- Caso 3: ordenes con saldo pendiente.
SELECT *
FROM dbo.VW_SaldoOrdenes
WHERE saldoPendiente > 0
ORDER BY saldoPendiente DESC;
GO

-- Caso 4: repuestos con stock bajo.
SELECT *
FROM dbo.VW_RepuestosBajoStock
ORDER BY stock;
GO