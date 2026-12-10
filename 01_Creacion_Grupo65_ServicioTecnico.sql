-- TPI BD2 - grupo 65 - servicio tecnico
-- creacion de la base y las 11 tablas

USE master;
GO

CREATE DATABASE TPIGrupo65_ServicioTecnico;
GO

USE TPIGrupo65_ServicioTecnico;
GO

-- TABLAS PARAMETRICAS

CREATE TABLE dbo.TiposEquipo
(
    idTipoEquipo INT IDENTITY(1,1) NOT NULL,
    descripcion NVARCHAR(50) NOT NULL,

    CONSTRAINT PK_TiposEquipo PRIMARY KEY (idTipoEquipo),
    CONSTRAINT UQ_TiposEquipo_Descripcion UNIQUE (descripcion)
);
GO

CREATE TABLE dbo.FormasPago
(
    idFormaPago INT IDENTITY(1,1) NOT NULL,
    descripcion NVARCHAR(50) NOT NULL,

    CONSTRAINT PK_FormasPago PRIMARY KEY (idFormaPago),
    CONSTRAINT UQ_FormasPago_Descripcion UNIQUE (descripcion)
);
GO

-- Mejora adicional a la devolucion docente.
CREATE TABLE dbo.EstadosOrden
(
    idEstado INT IDENTITY(1,1) NOT NULL,
    descripcion NVARCHAR(50) NOT NULL,

    CONSTRAINT PK_EstadosOrden PRIMARY KEY (idEstado),
    CONSTRAINT UQ_EstadosOrden_Descripcion UNIQUE (descripcion)
);
GO

-- 1. CLIENTES
-- un cliente puede tener varios equipos (1 a N)
CREATE TABLE dbo.Clientes
    (
        idCliente INT IDENTITY(1,1) NOT NULL,
        dni VARCHAR(8) NOT NULL,
        apellidos NVARCHAR(100) NOT NULL,
        nombres NVARCHAR(100) NOT NULL,
        telefono VARCHAR(20) NULL,
        email VARCHAR(150) NULL,

        CONSTRAINT PK_Clientes PRIMARY KEY (idCliente),
        CONSTRAINT UQ_Clientes_Dni UNIQUE (dni),
        CONSTRAINT CK_Clientes_Dni CHECK (
            LEN(dni) IN (7, 8)
            AND DATALENGTH(dni) = LEN(dni)
            AND dni COLLATE Latin1_General_100_BIN2 NOT LIKE '%[^0-9]%'
        ),
        CONSTRAINT CK_Clientes_Email CHECK (
            email IS NULL OR (
                email LIKE '_%@_%._%'
                AND email NOT LIKE '%@%@%'
                AND CHARINDEX(' ', email) = 0
                AND CHARINDEX(CHAR(9), email) = 0
            )
        )
    );
GO

-- 2. TECNICOS
-- un tecnico atiende varias ordenes
CREATE TABLE dbo.Tecnicos
    (
        idTecnico INT IDENTITY(1,1) NOT NULL,
        dni VARCHAR(8) NOT NULL,
        apellidos NVARCHAR(100) NOT NULL,
        nombres NVARCHAR(100) NOT NULL,
        especialidad NVARCHAR(50) NULL,
        fechaIngreso DATE NOT NULL
            CONSTRAINT DF_Tecnicos_FechaIngreso DEFAULT (CONVERT(DATE, GETDATE())),
        activo BIT NOT NULL
            CONSTRAINT DF_Tecnicos_Activo DEFAULT (1),

        CONSTRAINT PK_Tecnicos PRIMARY KEY (idTecnico),
        CONSTRAINT UQ_Tecnicos_Dni UNIQUE (dni),
        CONSTRAINT CK_Tecnicos_Dni CHECK (
            LEN(dni) IN (7, 8)
            AND DATALENGTH(dni) = LEN(dni)
            AND dni COLLATE Latin1_General_100_BIN2 NOT LIKE '%[^0-9]%'
        )
    );
GO

-- 3. EQUIPOS
-- cada equipo es de un cliente
CREATE TABLE dbo.Equipos
    (
        idEquipo INT IDENTITY(1,1) NOT NULL,
        idCliente INT NOT NULL,
        idTipoEquipo INT NOT NULL,
        marca NVARCHAR(50) NOT NULL,
        modelo NVARCHAR(50) NOT NULL,
        nroSerie VARCHAR(50) NULL,

        CONSTRAINT PK_Equipos PRIMARY KEY (idEquipo),
        CONSTRAINT FK_Equipos_Clientes FOREIGN KEY (idCliente)
            REFERENCES dbo.Clientes (idCliente),
        CONSTRAINT FK_Equipos_TiposEquipo FOREIGN KEY (idTipoEquipo)
            REFERENCES dbo.TiposEquipo (idTipoEquipo)
    );
GO

-- 4. REPUESTOS
-- stock arranca en 0 y no puede quedar negativo (check)
CREATE TABLE dbo.Repuestos
    (
        idRepuesto INT IDENTITY(1,1) NOT NULL,
        descripcion NVARCHAR(100) NOT NULL,
        precio DECIMAL(10,2) NOT NULL,
        stock INT NOT NULL
            CONSTRAINT DF_Repuestos_Stock DEFAULT (0),

        CONSTRAINT PK_Repuestos PRIMARY KEY (idRepuesto),
        CONSTRAINT UQ_Repuestos_Descripcion UNIQUE (descripcion),
        CONSTRAINT CK_Repuestos_Precio CHECK (precio > 0),
        CONSTRAINT CK_Repuestos_Stock CHECK (stock >= 0)
    );
GO

-- 5. ORDENES DE REPARACION
-- cada orden es de un equipo y la agarra un tecnico
CREATE TABLE dbo.OrdenesReparacion
    (
        idOrden INT IDENTITY(1,1) NOT NULL,
        idEquipo INT NOT NULL,
        idTecnico INT NOT NULL,
        fechaIngreso DATE NOT NULL
            CONSTRAINT DF_Ordenes_FechaIngreso DEFAULT (CONVERT(DATE, GETDATE())),
        fechaEntrega DATE NULL,
        problema NVARCHAR(300) NOT NULL,
        diagnostico NVARCHAR(300) NULL,
        idEstado INT NOT NULL
            CONSTRAINT DF_Ordenes_Estado DEFAULT (1),
        manoObra DECIMAL(10,2) NOT NULL
            CONSTRAINT DF_Ordenes_ManoObra DEFAULT (0),

        CONSTRAINT PK_OrdenesReparacion PRIMARY KEY (idOrden),
        CONSTRAINT FK_Ordenes_Equipos FOREIGN KEY (idEquipo)
            REFERENCES dbo.Equipos (idEquipo),
        CONSTRAINT FK_Ordenes_Tecnicos FOREIGN KEY (idTecnico)
            REFERENCES dbo.Tecnicos (idTecnico),
        CONSTRAINT FK_Ordenes_EstadosOrden FOREIGN KEY (idEstado)
            REFERENCES dbo.EstadosOrden (idEstado),
        CONSTRAINT CK_Ordenes_ManoObra CHECK (manoObra >= 0),
        CONSTRAINT CK_Ordenes_Fechas CHECK
            (fechaEntrega IS NULL OR fechaEntrega >= fechaIngreso)
    );
GO

-- 6. DETALLE DE REPARACION
-- tabla intermedia ordenes <-> repuestos (N a N)
-- PK compuesta (idOrden, idRepuesto): un renglon x repuesto en cada orden
-- guardamos el precio de ese momento, asi si despues aumenta no cambian las ordenes viejas
CREATE TABLE dbo.DetalleReparacion
    (
        idOrden INT NOT NULL,
        idRepuesto INT NOT NULL,
        cantidad INT NOT NULL,
        precioUnitario DECIMAL(10,2) NOT NULL,

        CONSTRAINT PK_DetalleReparacion PRIMARY KEY (idOrden, idRepuesto),
        CONSTRAINT FK_Detalle_Ordenes FOREIGN KEY (idOrden)
            REFERENCES dbo.OrdenesReparacion (idOrden),
        CONSTRAINT FK_Detalle_Repuestos FOREIGN KEY (idRepuesto)
            REFERENCES dbo.Repuestos (idRepuesto),
        CONSTRAINT CK_Detalle_Cantidad CHECK (cantidad > 0),
        CONSTRAINT CK_Detalle_PrecioUnitario CHECK (precioUnitario > 0)
    );
GO

-- 7. PAGOS
-- una orden se puede pagar en varias veces
CREATE TABLE dbo.Pagos
    (
        idPago INT IDENTITY(1,1) NOT NULL,
        idOrden INT NOT NULL,
        fechaPago DATE NOT NULL
            CONSTRAINT DF_Pagos_FechaPago DEFAULT (CONVERT(DATE, GETDATE())),
        monto DECIMAL(10,2) NOT NULL,
        idFormaPago INT NOT NULL,

        CONSTRAINT PK_Pagos PRIMARY KEY (idPago),
        CONSTRAINT FK_Pagos_Ordenes FOREIGN KEY (idOrden)
            REFERENCES dbo.OrdenesReparacion (idOrden),
        CONSTRAINT CK_Pagos_Monto CHECK (monto > 0),
        CONSTRAINT FK_Pagos_FormasPago FOREIGN KEY (idFormaPago)
            REFERENCES dbo.FormasPago (idFormaPago)
    );
GO

-- 8. HISTORIAL DE ESTADOS
-- aca quedan los cambios de estado de cada orden (lo llena TR_HistorialEstado)
CREATE TABLE dbo.HistorialEstados
    (
        idHistorial INT IDENTITY(1,1) NOT NULL,
        idOrden INT NOT NULL,
        idEstadoAnterior INT NULL,
        idEstadoNuevo INT NOT NULL,
        fechaCambio DATETIME NOT NULL
            CONSTRAINT DF_Historial_FechaCambio DEFAULT (GETDATE()),

        CONSTRAINT PK_HistorialEstados PRIMARY KEY (idHistorial),
        CONSTRAINT FK_Historial_Ordenes FOREIGN KEY (idOrden)
            REFERENCES dbo.OrdenesReparacion (idOrden),

        CONSTRAINT FK_Historial_EstadoAnterior FOREIGN KEY (idEstadoAnterior)
            REFERENCES dbo.EstadosOrden (idEstado),

        CONSTRAINT FK_Historial_EstadoNuevo FOREIGN KEY (idEstadoNuevo)
            REFERENCES dbo.EstadosOrden (idEstado)
    );
GO