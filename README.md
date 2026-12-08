# Ribera Films · Finanzas de Producción

Aplicación web responsive para controlar **producciones audiovisuales, presupuestos, ingresos, egresos, cobros y pagos pendientes**. Puede publicarse directamente en **GitHub Pages**; no requiere React, compilación ni servidor propio.

## 1. Qué incluye

- Resumen general de ingresos cobrados, egresos pagados, balance operativo y cobros pendientes.
- Registro de movimientos con fecha, concepto, importe, categoría, medio de pago, cliente/proveedor, comprobante (URL), estado y producción asociada.
- Producciones con presupuesto por proyecto, estado y porcentaje comprometido.
- Reportes de egresos por categoría, gráfico de flujo de fondos mensual y resultado por proyecto.
- Exportación CSV compatible con Excel (UTF-8; separador `;`).
- ARS y USD **separados**, sin aplicar cotizaciones implícitas.
- Tres permisos: `admin`, `editor`, `viewer` (lector).
- Inicio de sesión por correo y contraseña, acceso por lista de correos autorizados y sincronización entre usuarios usando Supabase.
- Modo demostración local, con **datos ficticios**, disponible sin configurar base de datos.

> **Alcance:** es una herramienta de gestión financiera interna y de presupuesto. No es un sistema de partida doble ni reemplaza contabilidad legal, registración fiscal, conciliaciones bancarias o auditoría.

## 2. Archivos para subir a GitHub

```text
index.html       Página principal
styles.css       Diseño responsive
app.js           Funciones de la aplicación
config.js        Configuración pública de Supabase
favicon.svg      Ícono de la aplicación
schema.sql       Base de datos y reglas de seguridad (no lo ejecuta GitHub)
.nojekyll        Evita el procesamiento de Jekyll en GitHub Pages
README.md        Esta guía
```

Se puede abrir `index.html` en una computadora para probar el **modo demo**. En ese caso todo se guarda en el `localStorage` del navegador y **no se comparte entre usuarios**.

## 3. Publicar en GitHub Pages

1. Iniciar sesión en [GitHub](https://github.com) y crear un repositorio, por ejemplo `ribera-films-finanzas`.
2. Subir los archivos de esta carpeta **descomprimidos, directamente en la raíz del repositorio**, mediante **Add file → Upload files → Commit changes**.
3. Ir a **Settings → Pages**.
4. En **Build and deployment**, elegir **Deploy from a branch**; seleccionar `main`, carpeta `/ (root)`, y **Save**.
5. El sitio podrá abrirse en una URL similar a `https://TU-USUARIO.github.io/ribera-films-finanzas/`.

> IMPORTANTE: **GitHub Pages aloja solamente la aplicación pública (HTML, CSS y JS)**. No es una base de datos ni un sistema de permisos. Para que el equipo vea la **misma información**, continuar con Supabase. El sitio será accesible por URL, pero los datos quedan protegidos tras el inicio de sesión y las políticas RLS.

## 4. Activar modo multiusuario con Supabase

### A. Crear la base

1. Crear un proyecto en [Supabase](https://supabase.com/).
2. Ir a **SQL Editor** y ejecutar **todo** el contenido de `schema.sql`.
3. Ir a **Authentication → Providers → Email** y mantener **email confirmation** activado. Verificar la configuración de email de Supabase para las cuentas que vayan a utilizarse.
4. En **Authentication → URL Configuration**, poner la URL de GitHub Pages en **Site URL** y agregarla también a **Redirect URLs**. Para pruebas locales, se pueden añadir direcciones locales permitidas.

### B. Conectar la aplicación

1. Abrir el proyecto Supabase y copiar el **Project URL** y la clave **Publishable key** (o la `anon` legacy key). La interfaz puede mostrarla en **Project Settings → API Keys**.
2. Editar `config.js` así:

```js
window.RIBERA_CONFIG = {
  supabaseUrl: "https://TU-PROYECTO.supabase.co",
  supabaseAnonKey: "sb_publishable_TU_CLAVE_PUBLICA"
};
```

3. Guardar el archivo, subir el cambio a GitHub y recargar la web. Aparecerá el inicio de sesión en lugar del modo demo.

**Nunca usar la `service_role` key, tokens privados ni contraseñas en archivos de GitHub**. La clave publishable/anon de Supabase sí está diseñada para uso público junto con **Row Level Security**, implementado en `schema.sql`.

### C. Habilitar al primer administrador

1. En la web de GitHub Pages, entrar a **Crear una cuenta**, registrarse y verificar el email.
2. El usuario verá el mensaje **Acceso pendiente**, lo cual es normal.
3. Volver a **Supabase → SQL Editor** y ejecutar esta consulta **cambiando el email por el propio**:

```sql
insert into public.team_members (email, role)
values ('tu-correo@ejemplo.com', 'admin')
on conflict (email) do update set role = 'admin';
```

4. En la web, pulsar **Comprobar acceso**, o cerrar sesión e ingresar de nuevo.

### D. Sumar colaboradores

Desde la sección **Equipo**, el administrador escribe el email y elige **Editor** o **Lector**. Después, la persona se registra con **ese mismo correo**, confirma la cuenta e inicia sesión. No es necesario compartir contraseñas.

- **Administrador:** lectura/escritura de proyectos y movimientos; autorizaciones y revocaciones.
- **Editor:** lectura/escritura de proyectos y movimientos; sin gestión de usuarios.
- **Lector:** lectura y exportaciones, sin modificar información.

Por seguridad, **solo desde Supabase SQL Editor** se pueden crear nuevos administradores. El botón "Autorizar" de la aplicación **no envía un email de invitación**: habilita un correo para que pueda registrarse.

## 5. Uso del sistema

1. Crear cada producción con su **moneda** y su presupuesto.
2. Registrar ingresos y egresos, asociándolos a la producción y a su misma moneda.
3. Marcar **Confirmado** únicamente cuando el dinero se haya cobrado o pagado. Lo demás debe quedar **Pendiente**.
4. Usar el selector ARS/USD para revisar cada contabilidad por separado.
5. Exportar CSV desde **Movimientos** y **Reportes** para respaldos o revisión en Excel.

**Criterio de cálculo:**

- **Balance operativo** = ingresos confirmados − egresos confirmados.
- **Pendiente de cobro/pago** = movimientos de tipo correspondiente aún no confirmados.
- **Presupuesto utilizado** = egresos pagados **más** egresos pendientes de la producción. Refleja compromiso total, no solo caja pagada.
- El filtro de período afecta indicadores y reporte por producción; el gráfico de flujo representa siempre los últimos 6 meses.
- Eliminar una producción **no elimina sus movimientos**: quedan clasificados como "General".

## 6. Privacidad y limitaciones

- Los datos **no se almacenan en GitHub**. En producción se alojan en Supabase.
- SQL incorpora **Row Level Security** para restringir lecturas y escrituras a miembros autorizados. Las políticas se aplican en la base, no solo en los botones de la interfaz.
- Los comprobantes se vinculan mediante **URL**; esta versión no permite subir archivos ni garantiza privacidad de documentos alojados en servicios externos. Usar enlaces con acceso restringido.
- No hay conversión de monedas, conciliación bancaria, impuestos, facturas AFIP/ARCA, trazabilidad de versiones ni controles de doble aprobación.
- En una operación real conviene establecer **backups automáticos**, contabilidad oficial y procedimientos de revisión antes de depender de este sistema.
- Para mayor seguridad, controlar el auto-registro en Supabase, configurar protección contra abusos y respaldar la base periódicamente.

## 7. Próximas mejoras recomendadas

- Centros de costo, subpartidas y órdenes de compra.
- Carga privada de comprobantes (Supabase Storage con políticas RLS).
- Reportes de rentabilidad por proyecto y proyección de tesorería.
- Conciliación bancaria y movimientos recurrentes.
- Historial de cambios, aprobaciones de egresos y permisos más granulares.

## Soporte técnico

La app no necesita `npm install`. Para editar el aspecto, modificar `styles.css`; para funciones, `app.js`. Después subir los cambios al repositorio y GitHub Pages publicará la versión nueva.

## Actualización V2
Si ya instalaste la V1 en Supabase, ejecutá solamente `migration-v2.sql` antes de sustituir los archivos web. Si es una instalación nueva, `schema.sql` ya incorpora el campo cliente. Cliente y producción son independientes; el cliente se escribe o selecciona de los nombres existentes. Los clientes anteriores de la columna contraparte no se migran automáticamente porque pueden ser proveedores. El resumen de categorías muestra solo movimientos confirmados; el estado pendiente se mantiene disponible.
