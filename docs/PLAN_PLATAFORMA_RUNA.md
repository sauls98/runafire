# RUNA FIRE: de app de torneos a plataforma social gamer

Estado al 2026-11-26: app 1.0.7 y servidor `ediciones-c5804d8`.

| Fase | Estado | Qué hay |
|---|---|---|
| 1. Auditoría | ✅ | Se sacó el código viejo «sportflix» a `legacy_sportflix/` y se quitaron 21 paquetes sin uso. El APK bajó de 31,7 a 29,4 MB. |
| 2. Navegación | ✅ | 5 módulos: Inicio · Competir · RUNA MATCH (botón dorado al centro) · Comunidad · Perfil. Opción «Reducir animaciones». |
| 3. Centro competitivo | ✅ | Competir → **Sala**: sala, partida, hora y claves (copiar o «Entrar a la sala»). Las claves las autoriza el servidor con las mismas reglas del bot de Telegram y cada consulta queda en la auditoría (`APP_ROOM_INFO_ACCESS`). Se revisa sola cada 30 s. Incluye **Mi historial** (partidas, bajas, mejor partida). |
| 4. RUNA MATCH+ | ✅ | Deshacer (1 h, si no hubo match), ⭐ súper interés (3 por día, avisa al otro), deslizar hacia arriba para ver el perfil, **modo citas +18**: apagado por defecto, se activa en «Mi perfil gamer», solo lo ven mayores de 18 según la fecha de nacimiento y nunca se mezclan adultos con menores. |
| 5. Comunidad | ✅ | Comunidad → **Muro**: publicaciones con texto y foto, 🔥 «me gusta» (doble toque en la foto), comentarios, historias de 24 h, reportar y borrar. Las escuadras hacen de clan. |
| 6. RUNA CHAT | ✅ | Chat de escuadra (solo integrantes, se actualiza cada 2 s), además del chat entre amigos y el de soporte. |
| 7. RUNA XP | ✅ | Nivel, título, progreso, insignias y ranking general o por cantón (en Perfil). Se calcula con datos reales: no se puede comprar. |
| 8. Optimización | Parcial | Límites de uso por jugador, filtro de texto y caché del ranking listos. **Faltan las notificaciones push**: necesitan un proyecto de Firebase propio (`google-services.json`). Mientras tanto, los avisos llegan dentro de la app. |

## Manage

- **Comunidad · moderación** (`/admin/portal/comunidad`): publicaciones, historias, reportadas, comentarios y chats de escuadra, con botón «Ocultar».
- **Red social · estadísticas**: ahora también publicaciones, comentarios, «me gusta», chats de escuadra y cuántos tienen el modo citas activo.

Pago en línea: sigue pendiente a propósito; se usa el comprobante.
