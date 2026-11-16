// Interfaz de ServiceDesk. Solo usamos la API REST (/api) y nunca accedemos a la base de datos.
// Las vistas se eligen según el hash de la URL: #/ listado, #/nueva alta, #/incidencias/<id> detalle.

const vista = document.getElementById("vista");
const aviso = document.getElementById("aviso");

// Valores admitidos, iguales a los ENUM de schema.sql y a openapi.yaml.
const PRIORIDADES = ["baja", "media", "alta", "critica"];
const ESTADOS = ["abierta", "en_curso", "resuelta", "cerrada"];

// Escapamos el texto antes de insertarlo en el HTML para evitar inyecciones.
function esc(texto) {
  const d = document.createElement("div");
  d.textContent = texto ?? "";
  return d.innerHTML;
}

// Mostramos un mensaje durante unos segundos. El tipo "error" cambia el color.
function mostrarAviso(texto, tipo = "ok") {
  aviso.textContent = texto;
  aviso.className = tipo;
  aviso.hidden = false;
  setTimeout(() => (aviso.hidden = true), 5000);
}

// Llamamos a la API y convertimos los errores en excepciones con el mensaje devuelto por el servidor.
async function api(ruta, opciones = {}) {
  // Enviamos JSON solo cuando hay cuerpo, para no confundir a la API en peticiones GET.
  const cabeceras = opciones.body ? { "Content-Type": "application/json" } : {};
  const respuesta = await fetch("/api" + ruta, { ...opciones, headers: cabeceras });

  // El 204 no tiene cuerpo, así que no intentamos leer JSON.
  if (respuesta.status === 204) return null;

  const datos = await respuesta.json().catch(() => ({}));
  if (!respuesta.ok) {
    // Preferimos el mensaje de la API y añadimos los detalles por campo, si existen.
    let texto = datos.mensaje || `Error HTTP ${respuesta.status}`;
    if (datos.detalles) {
      texto += ": " + Object.entries(datos.detalles).map(([c, m]) => `${c} (${m})`).join("; ");
    }
    throw new Error(texto);
  }
  return datos;
}

// Dibujamos el listado con filtros opcionales por estado y prioridad.
async function vistaListado(parametros = "") {
  vista.innerHTML = `
    <h2>Incidencias</h2>
    <form id="filtros">
      <select name="status"><option value="">Todos los estados</option>
        ${ESTADOS.map(e => `<option value="${e}">${e}</option>`).join("")}</select>
      <select name="priority"><option value="">Todas las prioridades</option>
        ${PRIORIDADES.map(p => `<option value="${p}">${p}</option>`).join("")}</select>
      <button>Filtrar</button>
    </form>
    <table><thead><tr><th>ID</th><th>Título</th><th>Prioridad</th><th>Estado</th><th>Actualizada</th></tr></thead>
    <tbody id="filas"></tbody></table>`;

  // Recuperamos los filtros de la URL para que se mantengan al recargar.
  const params = new URLSearchParams(parametros);
  document.querySelector("#filtros [name=status]").value = params.get("status") || "";
  document.querySelector("#filtros [name=priority]").value = params.get("priority") || "";

  document.getElementById("filtros").onsubmit = (ev) => {
    ev.preventDefault();
    const f = new FormData(ev.target);
    const q = new URLSearchParams();
    for (const [k, v] of f) if (v) q.set(k, v);
    location.hash = "#/?" + q.toString();
  };

  try {
    const incidencias = await api("/incidents?" + params.toString());
    document.getElementById("filas").innerHTML = incidencias.map(i => `
      <tr>
        <td>${i.id}</td>
        <td><a href="#/incidencias/${i.id}">${esc(i.title)}</a></td>
        <td>${esc(i.priority)}</td>
        <td>${esc(i.status)}</td>
        <td>${esc(i.updated_at)}</td>
      </tr>`).join("") || `<tr><td colspan="5">No hay incidencias.</td></tr>`;
  } catch (e) {
    mostrarAviso(e.message, "error");
  }
}

// Mostramos el formulario de alta y enviamos la incidencia a POST /api/incidents.
function vistaNueva() {
  vista.innerHTML = `
    <h2>Nueva incidencia</h2>
    <form id="alta">
      <label>Título <input name="title" required maxlength="200"></label>
      <label>Descripción <textarea name="description" rows="4"></textarea></label>
      <label>Prioridad <select name="priority">
        ${PRIORIDADES.map(p => `<option value="${p}" ${p === "media" ? "selected" : ""}>${p}</option>`).join("")}
      </select></label>
      <button>Crear</button>
    </form>`;

  document.getElementById("alta").onsubmit = async (ev) => {
    ev.preventDefault();
    const f = Object.fromEntries(new FormData(ev.target));
    try {
      // La API devuelve 201 y el nuevo recurso; vamos directamente a su detalle.
      const nueva = await api("/incidents", { method: "POST", body: JSON.stringify(f) });
      mostrarAviso(`Incidencia ${nueva.id} creada.`);
      location.hash = `#/incidencias/${nueva.id}`;
    } catch (e) {
      mostrarAviso(e.message, "error");
    }
  };
}

// Mostramos una incidencia, permitimos cambiar su estado y listamos/añadimos comentarios.
async function vistaDetalle(id) {
  try {
    // Pedimos la incidencia, sus comentarios y los usuarios para elegir el autor del comentario.
    const [inc, comentarios, usuarios] = await Promise.all([
      api(`/incidents/${id}`),
      api(`/incidents/${id}/comments`),
      api("/users"),
    ]);

    // Mapeamos el ID de usuario a su nombre para mostrar autores legibles.
    const nombres = Object.fromEntries(usuarios.map(u => [u.id, u.name]));

    vista.innerHTML = `
      <h2>Incidencia ${inc.id}: ${esc(inc.title)}</h2>
      <p>${esc(inc.description)}</p>
      <p>Prioridad: <strong>${esc(inc.priority)}</strong> · Creada: ${esc(inc.created_at)} · Actualizada: ${esc(inc.updated_at)}</p>

      <form id="estado">
        <label>Estado <select name="status">
          ${ESTADOS.map(e => `<option value="${e}" ${e === inc.status ? "selected" : ""}>${e}</option>`).join("")}
        </select></label>
        <button>Guardar estado</button>
      </form>

      <h3>Comentarios</h3>
      <ul>${comentarios.map(c => `
        <li><strong>${esc(nombres[c.user_id] || "Usuario " + c.user_id)}</strong>
            (${esc(c.created_at)}): ${esc(c.comment)}</li>`).join("") || "<li>Sin comentarios.</li>"}
      </ul>

      <form id="comentario">
        <label>Autor <select name="user_id" required>
          ${usuarios.map(u => `<option value="${u.id}">${esc(u.name)}</option>`).join("")}
        </select></label>
        <label>Comentario <textarea name="comment" required rows="3"></textarea></label>
        <button>Añadir comentario</button>
      </form>`;

    // Modificamos solo el estado con PUT, que admite envío parcial.
    document.getElementById("estado").onsubmit = async (ev) => {
      ev.preventDefault();
      const status = new FormData(ev.target).get("status");
      try {
        await api(`/incidents/${id}`, { method: "PUT", body: JSON.stringify({ status }) });
        mostrarAviso("Estado actualizado.");
        vistaDetalle(id);
      } catch (e) {
        mostrarAviso(e.message, "error");
      }
    };

    // Enviamos el comentario con el user_id elegido. La API lo valida contra la base de datos.
    document.getElementById("comentario").onsubmit = async (ev) => {
      ev.preventDefault();
      const f = Object.fromEntries(new FormData(ev.target));
      try {
        await api(`/incidents/${id}/comments`, {
          method: "POST",
          body: JSON.stringify({ user_id: Number(f.user_id), comment: f.comment }),
        });
        mostrarAviso("Comentario añadido.");
        vistaDetalle(id);
      } catch (e) {
        mostrarAviso(e.message, "error");
      }
    };
  } catch (e) {
    mostrarAviso(e.message, "error");
    vista.innerHTML = `<p><a href="#/">Volver al listado</a></p>`;
  }
}

// Elegimos la vista según el hash. Así el botón atrás del navegador también funciona.
function enrutar() {
  const hash = location.hash || "#/";
  const [ruta, parametros = ""] = hash.slice(1).split("?");

  if (ruta === "/" || ruta === "") vistaListado(parametros);
  else if (ruta === "/nueva") vistaNueva();
  else if (ruta.startsWith("/incidencias/")) vistaDetalle(ruta.split("/")[2]);
  else vista.innerHTML = "<p>Página no encontrada.</p>";
}

window.addEventListener("hashchange", enrutar);
enrutar();