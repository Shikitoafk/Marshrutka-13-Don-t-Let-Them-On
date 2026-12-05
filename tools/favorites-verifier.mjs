const ROBLOX_GAMES = "https://games.roblox.com";
const MAX_PAGES = 5;
const UTF8 = new TextEncoder();

function json(status, value) {
  return Response.json(value, { status, headers: { "Cache-Control": "no-store" } });
}

async function sameToken(left, right) {
  const [a, b] = await Promise.all([left, right].map(async (value) => {
    return new Uint8Array(await crypto.subtle.digest("SHA-256", UTF8.encode(value)));
  }));
  let difference = 0;
  for (let index = 0; index < a.length; index += 1) difference |= a[index] ^ b[index];
  return difference === 0;
}

async function favoritesContain(userId, universeId) {
  const url = new URL(`/v2/users/${userId}/favorite/games`, ROBLOX_GAMES);
  url.searchParams.set("accessFilter", "Public");
  url.searchParams.set("limit", "50");
  url.searchParams.set("sortOrder", "Desc");
  const signal = AbortSignal.timeout(7500);
  for (let page = 0; page < MAX_PAGES; page += 1) {
    const response = await fetch(url, { signal, redirect: "error" });
    if (!response.ok) return undefined;
    const { data, nextPageCursor } = await response.json();
    if (!Array.isArray(data)) return undefined;
    if (data.some((game) => game?.id === universeId)) return true;
    if (nextPageCursor === null || nextPageCursor === "") return false;
    if (typeof nextPageCursor !== "string" || nextPageCursor === url.searchParams.get("cursor")) return undefined;
    url.searchParams.set("cursor", nextPageCursor);
  }
  return undefined;
}

export default {
  async fetch(request, env) {
    if (new URL(request.url).pathname !== "/verify" || request.method !== "POST") return json(404, {});
    const expectedUniverse = Number(env.ROBLOX_UNIVERSE_ID);
    const token = env.FAVORITES_TOKEN;
    if (!Number.isSafeInteger(expectedUniverse) || expectedUniverse < 1 || typeof token !== "string" || token.length < 24) {
      return json(503, {});
    }
    const auth = request.headers.get("Authorization") || "";
    if (auth.length > 1024 || !await sameToken(auth, `Bearer ${token}`)) return json(401, {});
    try {
      const body = await request.json();
      const userId = body?.userId;
      if (!Number.isSafeInteger(userId) || userId < 1 || body.universeId !== expectedUniverse) return json(400, {});
      const favorite = await favoritesContain(userId, expectedUniverse);
      return favorite === undefined ? json(503, {}) : json(200, { favorite });
    } catch {
      return json(503, {});
    }
  },
};
