/* RUNA FIRE 2026 · núcleo de overlays OBS: feed en vivo, tema del director y utilidades. */
(function () {
  const FEED_URL = document.body.dataset.feed || "/overlay/api/live";
  const params = new URLSearchParams(location.search);

  function esc(value) {
    return String(value ?? "").replace(/[&<>"']/g, char => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[char]));
  }
  const pad = n => String(n).padStart(2, "0");
  const $ = id => document.getElementById(id);
  // Hora de Ecuador siempre, aunque la PC de OBS tenga otra zona horaria.
  const TZ = "America/Guayaquil";
  const time = (iso, seconds) => {
    const date = iso ? new Date(iso) : new Date();
    return Number.isNaN(date.getTime()) ? "—" : date.toLocaleTimeString("es-EC",
      { hour: "2-digit", minute: "2-digit", ...(seconds ? { second: "2-digit" } : {}), hour12: false, timeZone: TZ });
  };
  const when = iso => {
    if (!iso) return null;
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return null;
    return d.toLocaleDateString("es-EC", { weekday: "short", day: "2-digit", month: "short", timeZone: TZ }).toUpperCase() + " · " + time(iso);
  };

  // Reemplaza el HTML solo si cambió: evita reiniciar animaciones en cada sondeo.
  const cache = new WeakMap();
  function html(el, markup) {
    if (el && cache.get(el) !== markup) { el.innerHTML = markup; cache.set(el, markup); return true; }
    return false;
  }

  // Anchos de barras por CSSOM (la CSP prohíbe atributos style en el HTML).
  function widths(root) {
    root.querySelectorAll("[data-w]").forEach(el => { el.style.width = Math.max(0, Math.min(100, Number(el.dataset.w) || 0)) + "%"; });
  }

  function chip(el, ok, text) {
    if (!el) return;
    el.className = "chip " + (ok ? "ok dot" : "err");
    el.textContent = ok ? text : "RECONECTANDO";
  }

  function applyDirector(d) {
    if (!d) return;
    document.body.dataset.theme = params.get("theme") || d.theme || "lava";
    document.body.classList.toggle("no-embers", d.effects && d.effects.embers === false);
    document.body.classList.toggle("no-frame", (d.effects && d.effects.frame === false) || params.get("frame") === "0");
  }

  // Ritmo fijo (CHANGE-292): todas las vistas leen el feed cada 1 s alineadas al reloj, así cambian a la vez y el
  // retardo ya no varía entre 2 y 4 s según cuánto tardó la respuesta anterior. interval solo puede acelerar.
  const FEED_MS = 1000;
  const nextBeat = ms => ms - (Date.now() % ms) + 15;
  function feed(onData, interval) {
    let previous = null;
    const step = Math.max(250, Math.min(FEED_MS, Number(interval) || FEED_MS));
    async function tick() {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 4000);
      try {
        const response = await fetch(FEED_URL, { cache: "no-store", credentials: "omit", signal: controller.signal });
        if (!response.ok) throw new Error(response.status);
        // Oculta las sedes anteriores en los datos de pantalla.
        const data = JSON.parse(await response.text(), (key, value) => {
          if (typeof value !== "string") return value;
          if (key === "canton" && /^(tena|napo)$/i.test(value.trim())) return "";
          if (["subtitle", "title", "text", "label"].includes(key)) {
            return value.split(/\s*·\s*/).map(part => part.replace(/\b(?:Tena|Napo)\b\s*:?\s*/gi, "").trim()).filter(Boolean).join(" · ");
          }
          return value;
        });
        ["director", "match", "tournament", "event", "leaders", "provisional"].forEach(key => { data[key] ||= {}; });
        applyDirector(data.director);
        const mode = data.mode || data.match.mode || "competition";
        document.body.dataset.mode = mode;
        document.body.dataset.stage = data.match.status || "ready";
        if ($("arenaMode")) $("arenaMode").textContent = mode === "free" ? "SALA LIBRE / INDIVIDUAL" : "COMPETENCIA / " + (data.match.is_individual ? "INDIVIDUAL" : "ESCUADRAS");
        if ($("arenaStage")) $("arenaStage").textContent = (data.match.status_label || "BIENVENIDOS").toUpperCase();
        onData(data, previous);
        if ($("route")) html($("route"), route(data));
        previous = data;
        document.body.classList.remove("feed-offline");
        chip($("status"), true, "ACTUALIZADO · " + time(data.generated_at, true));
      } catch (error) {
        document.body.classList.add("feed-offline");
        chip($("status"), false);
      } finally {
        clearTimeout(timeout);
        setTimeout(tick, nextBeat(step));
      }
    }
    tick();
  }

  // Textura dibujada una vez; CSS mueve la capa con transform/opacity, sin bucle de pintura.
  function embers(canvas, count) {
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;
    canvas.width = 1920; canvas.height = 1080;
    for (let i = 0; i < Math.min(count || 20, 24); i++) {
      ctx.fillStyle = i % 3 ? "#ff4a17" : "#ffc14b";
      ctx.globalAlpha = .25 + Math.random() * .45;
      ctx.fillRect(Math.random() * 1920, Math.random() * 1080, 2, 4);
    }
    canvas.classList.add("embers-ready");
  }

  // Filas de la clasificación con resultados (sin resultados todas empatan en 0).
  const ranked = standings => (standings || []).filter(r => r.matches > 0);
  const delay = i => " d" + Math.min(8, i + 1);

  // Nombres de casters (vistas casters y multivista) y cabina de 1 a 3 personas (body.cabin-N).
  function casters(d) {
    const players = d.director.cabin?.players_source && d.director.cabin.players_source !== "off";
    document.body.classList.toggle("players-window", !!players);
    const layout = players ? 3 : Math.max(1, Math.min(3, Number(d.director.cabin?.layout) || 2));
    [1, 2, 3].forEach(n => document.body.classList.toggle("cabin-" + n, n === layout));
    Array.from({ length: 3 }, (_, i) => (d.director.casters || [])[i] || {}).forEach((c, i) => {
      const set = (id, v) => { const el = $(id + i); if (el) el.textContent = v || ""; };
      set("casterName", c.name || "POR CONFIRMAR"); set("casterRole", (c.role || "").toUpperCase()); set("casterSocial", c.social);
      if (players && i === 2) { set("casterName", "JUGADORES"); set("casterRole", { camera1: "CÁMARA 1", camera2: "CÁMARA 2", aux: "TOMA AUXILIAR" }[d.director.cabin.players_source]); set("casterSocial", ""); }
    });
  }

  // Marca oficial (la misma del portal público) y personajes.
  const LOGO = "/assets/runafire/marca/sello-runa-fire-480.webp";
  const ICON = "/assets/runafire/marca/emblema-192.webp";
  const number = (value, fallback = "—") => value !== null && value !== undefined && value !== "" && Number.isFinite(Number(value)) ? Number(value) : fallback;
  const teamName = team => team?.name || team?.short_name || "POR CONFIRMAR";
  const qualifiers = d => Math.max(0, Math.min(48, Math.floor(number(d.match?.qualifiers, 0))));
  const localImage = path => typeof path === "string" && /^\/(?!\/)[^\s\\]+$/.test(path) ? path : "";

  // Cuatro titulares siempre visibles; suplentes paginados de dos en dos.
  function roster(players = [], page = 0) {
    const starters = players.filter(p => p.role !== "substitute");
    const reserves = players.filter(p => p.role === "substitute").concat(starters.slice(4));
    const roles = { captain: "CAPITÁN", starter: "TITULAR", substitute: "SUPLENTE" };
    const row = (player, i) => '<div class="pl' + delay(i) + (player ? '' : ' vacant') + '"><span class="i">' + pad(i + 1) + '</span><b>' + esc(player?.nickname || "POR CONFIRMAR") + '</b><small>' + (player ? roles[player.role] || "TITULAR" : "PENDIENTE") + '</small></div>';
    const offset = (page % Math.max(1, Math.ceil(reserves.length / 2))) * 2;
    return '<div class="roster">' + Array.from({ length: 4 }, (_, i) => row(starters[i], i)).join("") + '</div>'
      + '<div class="reserves"><div class="section-label">SUPLENTES <span>' + reserves.length + '</span></div><div class="reserve-list">'
      + (reserves.length ? reserves.slice(offset, offset + 2).map(p => '<b>' + esc(p.nickname || "POR CONFIRMAR") + '</b>').join("") : '<span>SIN SUPLENTES REGISTRADOS</span>') + '</div></div>';
  }

  // Patrocinadores con su logo oficial (feed.sponsors: [{name, logo}]).
  function sponsors(d, limit) {
    const view = document.body.dataset.overlay;
    if (view !== "pausa" && view !== "promocion") return "";
    const list = (d.sponsors || []).filter(s => s && (s.name || localImage(s.logo)));
    if (!list.length) return "";
    const first = Math.floor(Date.now() / 60000) % list.length;
    return list.slice(first, first + 1).map(s => '<div class="sponsor' + (localImage(s.logo) ? ' has-logo' : '') + '">'
      + (localImage(s.logo) ? '<img src="' + esc(localImage(s.logo)) + '" alt="">' : '') + '<span>' + esc(s.name) + '</span></div>').join("");
  }
  // Evento / día / fase: lo que escribe el operador o lo calculado de la partida enfocada.
  const eventName = d => ((d.event && d.event.name) || (d.tournament && d.tournament.name) || "RUNA FIRE").toUpperCase();
  const eventLine = (d, ...extra) => [eventName(d), ...extra].filter(Boolean).join(" · ").toUpperCase();

  // Ruta de la competencia (feed.flow): fases del calendario con la actual encendida, partida N/M y cupos que avanzan.
  function route(d) {
    const flow = d.flow || {};
    if (d.director?.effects?.route === false || (!flow.label && flow.mode !== "free")) return "";
    if (flow.mode === "free") return '<span class="rt-free">SALA LIBRE</span><span class="rt-info">' + esc(flow.rule || "BATTLE ROYALE INDIVIDUAL") + '</span>';
    const nodes = (flow.phases || []).map(p => '<span class="rt-node ' + esc(p.state) + '"' + ' title="' + esc(p.name) + '"><b>' + (p.number === 6 ? "GF" : "F" + p.number) + '</b>' + (p.state === "current" ? '<em>' + esc(p.name) + '</em>' : '') + '</span>').join('<i class="rt-sep"></i>');
    const extra = [flow.room_match ? "PARTIDA " + flow.room_match.index + "/" + flow.room_match.total : null,
      flow.qualifiers && flow.advance_to ? "PASAN " + flow.qualifiers + " → " + String(flow.advance_to).split(" · ")[0] : null].filter(Boolean);
    return nodes + (extra.length ? '<span class="rt-info">' + esc(extra.join(" · ").toUpperCase()) + '</span>' : '');
  }

  function teamBanner(team) {
    const src = localImage(team?.banner_url);
    return src ? '<img class="team-banner-art" src="' + esc(src) + '" alt="Banner oficial de ' + esc(teamName(team)) + '">' : '';
  }
  window.RUNA = { nextBeat, route, casters, params, esc, pad, $, time, when, html, widths, feed, embers, ranked, delay, sponsors, eventName, eventLine, LOGO, ICON, number, teamName, qualifiers, roster, localImage, teamBanner };
})();
