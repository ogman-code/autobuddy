// Löscht das Konto des angemeldeten Nutzers samt allen Daten und Dateien.
// SUPABASE_URL und SUPABASE_SERVICE_ROLE_KEY stellt Supabase automatisch bereit.
import { createClient } from "npm:@supabase/supabase-js@2";

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });

  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return json(401, { error: "unauthorized" });

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  // Die Nutzer-ID stammt nur aus dem geprüften Token, nie aus dem Request-Body.
  const { data: { user }, error } = await admin.auth.getUser(token);
  if (error || !user) return json(401, { error: "unauthorized" });

  // Dateien hängen nicht an der Kaskade. Schlägt das fehl, bleibt das Konto
  // bestehen, damit der Nutzer es erneut versuchen kann.
  const bucket = admin.storage.from("documents");
  while (true) {
    const { data: files, error: listError } = await bucket.list(user.id, {
      limit: 100,
    });
    if (listError) return json(500, { error: "storage_failed" });
    if (files.length === 0) break;
    const { data: removed, error: removeError } = await bucket.remove(
      files.map((f) => `${user.id}/${f.name}`),
    );
    if (removeError || removed.length === 0) {
      return json(500, { error: "storage_failed" });
    }
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(user.id);
  if (deleteError) return json(500, { error: "delete_failed" });
  return json(200, { ok: true });
});
