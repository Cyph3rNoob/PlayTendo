// Relais des rapports de problème de PlayTendo (Cloudflare Worker, collé tel quel dans le tableau de bord Cloudflare).
//
// L'app envoie en POST /rapport un JSON { version, appareil, systeme, message, contact, journal, precedent } avec
// l'en-tête X-PlayTendo = jeton commun. Le relais vérifie le jeton et la taille, limite à un rapport toutes les
// 2 minutes par adresse IP (KV « LIMITES »), puis envoie un e-mail par Resend, UNIQUEMENT à l'adresse DESTINATION :
// même en cas d'abus, personne d'autre ne peut recevoir quoi que ce soit.
//
// Réglages du Worker (Settings › Variables and Secrets / Bindings) :
//   RESEND_API_KEY (secret)  clé d'envoi Resend (droit « Sending access » seulement)
//   APP_TOKEN      (secret)  le même jeton que secrets/rapport_token dans l'app
//   DESTINATION    (texte)   l'adresse qui reçoit les rapports
//   EXPEDITEUR     (texte)   ex. « PlayTendo <rapport@playtendo.me> » (domaine vérifié chez Resend)
//   LIMITES        (KV)      espace KV pour la limite par adresse IP

const MAX_BODY = 2_000_000;      // octets (deux journaux tronqués côté app à 400 Ko chacun)
const MAX_MESSAGE = 4_000;       // caractères du texte libre du joueur
const PAUSE = 120;               // secondes entre deux rapports d'une même adresse IP

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method !== "POST" || url.pathname !== "/rapport") return reply(404, "introuvable");
    if (!env.APP_TOKEN || request.headers.get("X-PlayTendo") !== env.APP_TOKEN) return reply(403, "refusé");

    const length = Number(request.headers.get("Content-Length") || 0);
    if (!length || length > MAX_BODY) return reply(413, "trop gros");

    const ip = request.headers.get("CF-Connecting-IP") || "inconnue";
    if (env.LIMITES && (await env.LIMITES.get(ip))) return reply(429, "attends un peu");

    let data;
    try {
      const raw = await request.text();
      if (raw.length > MAX_BODY) return reply(413, "trop gros");
      data = JSON.parse(raw);
    } catch {
      return reply(400, "illisible");
    }

    const text = (value, max) => (typeof value === "string" ? value.slice(0, max) : "");
    const version = text(data.version, 40);
    const appareil = text(data.appareil, 60);
    const systeme = text(data.systeme, 60);
    const message = text(data.message, MAX_MESSAGE);
    const contact = text(data.contact, 200).trim();
    const replyTo = /^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(contact) ? contact : undefined;

    const attachments = [];
    for (const [name, content] of [["Journal.txt", data.journal], ["Journal-precedent.txt", data.precedent]]) {
      if (typeof content === "string" && content.length) {
        attachments.push({ filename: name, content: toBase64(content) });
      }
    }

    const body = [
      `Version : ${version || "?"}`,
      `Appareil : ${appareil || "?"} — ${systeme || "?"}`,
      `Contact : ${replyTo || "aucun"}`,
      "",
      message || "(pas de message)",
    ].join("\n");

    if (env.LIMITES) await env.LIMITES.put(ip, "1", { expirationTtl: PAUSE });

    const sent = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: `Bearer ${env.RESEND_API_KEY}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        from: env.EXPEDITEUR,
        to: [env.DESTINATION],
        subject: `Rapport PlayTendo ${version} (${appareil}, ${systeme})`.slice(0, 180),
        text: body,
        reply_to: replyTo,
        attachments,
      }),
    });
    return sent.ok ? reply(200, "envoyé") : reply(502, "envoi impossible");
  },
};

function reply(status, text) {
  return new Response(text, { status, headers: { "Content-Type": "text/plain; charset=utf-8" } });
}

// Texte → base64 (UTF-8), par morceaux : un journal de plusieurs centaines de Ko ne tient pas en un seul appel.
function toBase64(content) {
  const bytes = new TextEncoder().encode(content);
  let binary = "";
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  }
  return btoa(binary);
}
