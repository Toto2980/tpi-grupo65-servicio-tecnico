USE TPIGrupo65_ServicioTecnico;
GO

-- TIPOS DE EQUIPO
SET IDENTITY_INSERT dbo.TiposEquipo ON;

INSERT INTO dbo.TiposEquipo (idTipoEquipo, descripcion)
VALUES
    (1, N'Celular'),
    (2, N'Notebook'),
    (3, N'Tablet'),
    (4, N'PC'),
    (5, N'Consola'),
    (6, N'Otro');

SET IDENTITY_INSERT dbo.TiposEquipo OFF;
GO

-- FORMAS DE PAGO
SET IDENTITY_INSERT dbo.FormasPago ON;

INSERT INTO dbo.FormasPago (idFormaPago, descripcion)
VALUES
    (1, N'Efectivo'),
    (2, N'Transferencia'),
    (3, N'Débito'),
    (4, N'Crédito');

SET IDENTITY_INSERT dbo.FormasPago OFF;
GO

-- ESTADOS DE ORDEN
SET IDENTITY_INSERT dbo.EstadosOrden ON;

INSERT INTO dbo.EstadosOrden (idEstado, descripcion)
VALUES
    (1, N'Ingresado'),
    (2, N'En reparación'),
    (3, N'Listo'),
    (4, N'Entregado'),
    (5, N'Anulado');

SET IDENTITY_INSERT dbo.EstadosOrden OFF;
GO

-- 1. CLIENTES
INSERT INTO dbo.Clientes (dni, apellidos, nombres, telefono, email)
VALUES
    ('40123456', 'Gomez', 'Lucia', '1123456789', 'lucia@gmail.com'),
    ('38987654', 'Perez', 'Martin', '1198765432', 'martin@gmail.com'),
    ('42555111', 'Fernandez', 'Sofia', '1145671234', 'sofia.fernandez@hotmail.com'),
    ('33444777', 'Rodriguez', 'Juan', '1156789012', NULL),
    ('45222333', 'Acosta', 'Valentina', '1167890123', 'valen.acosta@gmail.com'),
    ('37888999', 'Sosa', 'Diego', NULL, 'diegososa@yahoo.com');
GO

-- 2. TECNICOS
-- Medina queda inactiva: sirve para probar que no se le asignen ordenes nuevas.
INSERT INTO dbo.Tecnicos (dni, apellidos, nombres, especialidad, fechaIngreso, activo)
VALUES
    ('35111222', 'Lopez', 'Carlos', 'Celulares', '2022-03-01', 1),
    ('36777888', 'Diaz', 'Ana', 'Computadoras', '2023-06-15', 1),
    ('39222444', 'Romero', 'Pablo', 'Consolas', '2024-02-10', 1),
    ('34666555', 'Medina', 'Laura', 'Celulares', '2021-08-01', 0);
GO

-- 3. EQUIPOS
INSERT INTO dbo.Equipos (idCliente, idTipoEquipo, marca, modelo, nroSerie)
VALUES
    (1, 1, 'Samsung', 'Galaxy A54', 'R58T12AB34'),
    (1, 2, 'Lenovo', 'IdeaPad 3', 'PF3K9X21'),
    (2, 4, 'Armada', 'Torre Gamer', NULL),
    (3, 5, 'Sony', 'PlayStation 5', 'E01234567'),
    (4, 2, 'HP', 'Pavilion 15', '5CD1234XYZ'),
    (5, 1, 'Apple', 'iPhone 12', 'F2LD3456N0'),
    (6, 3, 'Samsung', 'Galaxy Tab A8', 'R9PT50ABCD'),
    (2, 1, 'Motorola', 'Moto G84', 'ZY22H7KL9');
GO

-- 4. REPUESTOS
-- Stock actual (ya descontado lo usado en las ordenes cargadas abajo).
-- Con stock menor a 5: Memoria RAM, Joystick, Teclado Lenovo y Bateria iPhone.
INSERT INTO dbo.Repuestos (descripcion, precio, stock)
VALUES
    ('Pantalla Samsung A54', 85000, 10),
    ('Bateria Notebook', 45000, 5),
    ('Disco SSD 500GB', 60000, 8),
    ('Modulo de carga USB-C', 12000, 15),
    ('Memoria RAM 8GB DDR4', 35000, 3),
    ('Joystick analogico PS5', 18000, 2),
    ('Pasta termica', 6000, 20),
    ('Teclado Notebook Lenovo', 40000, 4),
    ('Bateria iPhone 12', 55000, 1);
GO

-- 5. ORDENES DE REPARACION
-- fechaEntrega solo se completa en las ordenes entregadas.
INSERT INTO dbo.OrdenesReparacion
    (idEquipo, idTecnico, fechaIngreso, fechaEntrega, problema, diagnostico, idEstado, manoObra)
VALUES
    -- 1: entregada y pagada completa
    (1, 1, '2026-08-03', '2026-08-07', 'Pantalla rota', N'Display dañado por golpe', 4, 25000),

    -- 2: entregada, pagada en dos veces
    (2, 2, '2026-08-18', '2026-08-25', 'No carga la bateria', 'Bateria agotada', 4, 15000),

    -- 3: entregada y pagada completa
    (3, 2, '2026-09-02', '2026-09-10', 'Funciona muy lenta', N'Disco rigido con sectores dañados', 4, 20000),

    -- 4: lista para retirar, con pago parcial
    (4, 3, '2026-09-15', NULL, 'El personaje se mueve solo', 'Joystick analogico gastado (drift)', 3, 18000),

    -- 5: en reparacion, con seña
    (5, 2, '2026-10-05', NULL, 'Teclas que no responden', 'Teclado con liquido derramado', 2, 20000),

    -- 6: en reparacion, sin pagos
    (6, 1, '2026-10-14', NULL, 'La bateria dura poco', 'Bateria al 70% de salud', 2, 15000),

    -- 7 y 8: recien ingresadas, sin diagnostico
    (7, 1, '2026-10-22', NULL, 'No enciende', NULL, 1, 0),
    (8, 1, '2026-10-26', NULL, 'Puerto de carga flojo', NULL, 1, 0),

    -- 9: anulada (el cliente desistio antes de la reparacion)
    (1, 4, '2026-07-10', NULL, 'Revision general', 'Cliente desistio del presupuesto', 5, 0),

    -- 10: lista para retirar, sin pagos
    (3, 2, '2026-10-20', NULL, 'Se apaga sola', 'Sobrecalentamiento y memoria con fallas', 3, 10000);
GO

-- 6. DETALLE DE REPARACION
-- precioUnitario = precio del repuesto al momento de la reparacion.
INSERT INTO dbo.DetalleReparacion (idOrden, idRepuesto, cantidad, precioUnitario)
VALUES
    (1, 1, 1, 85000),   -- Pantalla Samsung A54
    (2, 2, 1, 45000),   -- Bateria Notebook
    (3, 3, 1, 60000),   -- Disco SSD 500GB
    (3, 7, 1, 6000),    -- Pasta termica
    (4, 6, 2, 18000),   -- Joystick analogico PS5 x2
    (5, 8, 1, 40000),   -- Teclado Notebook Lenovo
    (6, 9, 1, 55000),   -- Bateria iPhone 12
    (10, 5, 1, 35000),  -- Memoria RAM 8GB DDR4
    (10, 7, 1, 6000);   -- Pasta termica
GO

-- 7. PAGOS
INSERT INTO dbo.Pagos (idOrden, fechaPago, monto, idFormaPago)
VALUES
    (1, '2026-08-07', 110000, 2),
    (2, '2026-08-18', 30000, 1),
    (2, '2026-08-25', 30000, 3),
    (3, '2026-09-10', 86000, 4),
    (4, '2026-09-15', 20000, 1),
    (5, '2026-10-05', 20000, 2);
GO

-- 8. HISTORIAL DE ESTADOS

-- Registro inicial de cada orden.
INSERT INTO dbo.HistorialEstados
    (idOrden, idEstadoAnterior, idEstadoNuevo, fechaCambio)
SELECT idOrden, NULL, 1, CONVERT(DATETIME, fechaIngreso)
FROM dbo.OrdenesReparacion;
GO

-- Cambios posteriores de estado.
INSERT INTO dbo.HistorialEstados
    (idOrden, idEstadoAnterior, idEstadoNuevo, fechaCambio)
VALUES
    (1, 1, 2, '2026-08-04 10:00'),
    (1, 2, 3, '2026-08-06 17:30'),
    (1, 3, 4, '2026-08-07 11:15'),
    (2, 1, 2, '2026-08-19 09:30'),
    (2, 2, 3, '2026-08-24 16:00'),
    (2, 3, 4, '2026-08-25 12:00'),
    (3, 1, 2, '2026-09-03 10:00'),
    (3, 2, 3, '2026-09-09 18:00'),
    (3, 3, 4, '2026-09-10 10:30'),
    (4, 1, 2, '2026-09-16 11:00'),
    (4, 2, 3, '2026-10-02 15:00'),
    (5, 1, 2, '2026-10-06 09:00'),
    (6, 1, 2, '2026-10-15 10:00'),
    (9, 1, 5, '2026-07-12 12:00'),
    (10, 1, 2, '2026-10-21 09:30'),
    (10, 2, 3, '2026-10-27 17:00');
GO