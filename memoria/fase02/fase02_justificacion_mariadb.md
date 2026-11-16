# Justificación del sistema gestor de bases de datos

El enunciado de la práctica propone PostgreSQL como ejemplo y admite expresamente otro SGBD equivalente. Se ha optado por **MariaDB 11.8** por los siguientes motivos:

1. **Alineación con la asignatura.** Las prácticas P2.1 y P2.2 utilizan MariaDB con PyMySQL y la cadena de conexión `mysql+pymysql`. Reutilizar esa base reduce la curva de aprendizaje y evita mantener dos motores distintos.
2. **Funcionalidad suficiente.** El modelo de ServiceDesk requiere tablas relacionales, claves foráneas, restricciones `UNIQUE`, tipos `ENUM` y transacciones, todas ellas soportadas por `InnoDB`.
3. **Disponibilidad.** MariaDB se instala desde los repositorios oficiales de Ubuntu 26.04 sin configuración adicional de red.

La elección no altera los requisitos de seguridad del enunciado: el servicio escucha solo en `127.0.0.1:3306`, la aplicación utiliza un usuario sin privilegios de administración y el puerto no está expuesto a Internet.