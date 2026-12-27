// Supabase Edge Function (Deno) — AI Activity Assistant Proxy (M3.3)
// Secrets wajib di Supabase (JANGAN pernah ditaruh di client Flutter):
//   supabase secrets set GEMINI_API_KEY=...
// Opsional:
//   supabase secrets set GEMINI_MODEL=gemini-2.0-flash
//   supabase secrets set AI_RATE_LIMIT_PER_HOUR=20
//
// Deploy:
//   supabase functions deploy ai-activity-assistant

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
};

const MAX_TRANSCRIPT_LENGTH = 500;
const RATE_LIMIT_WINDOW_MS = 60 * 60 * 1000;

interface RequestPayload {
  action?: 'parse_activity' | 'weekly_retrospective' | 'shrink_activity';
  transcript?: string;
  nowIso?: string;
  timezoneOffsetMinutes?: number;
  summary?: Record<string, unknown>;
  activityName?: string;
  durationMinutes?: number;
}

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function extractJsonObject(text: string): Record<string, unknown> | null {
  const trimmed = text.trim();
  const fenced = trimmed.match(/```(?:json)?\s*([\s\S]*?)```/i);
  const candidate = fenced ? fenced[1].trim() : trimmed;
  try {
    const parsed = JSON.parse(candidate);
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed)
      ? (parsed as Record<string, unknown>)
      : null;
  } catch {
    const start = candidate.indexOf('{');
    const end = candidate.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        const parsed = JSON.parse(candidate.slice(start, end + 1));
        return parsed && typeof parsed === 'object' && !Array.isArray(parsed)
          ? (parsed as Record<string, unknown>)
          : null;
      } catch {
        return null;
      }
    }
    return null;
  }
}

async function callGeminiJson(prompt: string): Promise<Record<string, unknown>> {
  const apiKey = Deno.env.get('GEMINI_API_KEY')?.trim();
  if (!apiKey) {
    throw new Error('GEMINI_API_KEY belum dikonfigurasi di Supabase Secrets.');
  }
  const model = Deno.env.get('GEMINI_MODEL')?.trim() || 'gemini-2.0-flash';
  const url =
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${apiKey}`;

  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      contents: [{ role: 'user', parts: [{ text: prompt }] }],
      generationConfig: {
        temperature: 0.2,
        responseMimeType: 'application/json',
      },
    }),
  });

  if (!response.ok) {
    const errText = await response.text();
    throw new Error(`Gemini error ${response.status}: ${errText.slice(0, 200)}`);
  }

  const data = await response.json();
  const rawText: string =
    data?.candidates?.[0]?.content?.parts?.[0]?.text ?? '';
  const parsed = extractJsonObject(rawText);
  if (!parsed) {
    throw new Error('Respons Gemini bukan JSON valid.');
  }
  return parsed;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';

  if (!supabaseUrl || !serviceRoleKey || !anonKey) {
    return jsonResponse({ error: 'Supabase environment incomplete' }, 500);
  }

  const authHeader = req.headers.get('Authorization') ?? '';
  if (!authHeader.startsWith('Bearer ')) {
    return jsonResponse({ error: 'Unauthorized' }, 401);
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const {
    data: { user },
    error: authError,
  } = await userClient.auth.getUser();

  if (authError || !user) {
    return jsonResponse({ error: 'Unauthorized' }, 401);
  }

  let payload: RequestPayload;
  try {
    payload = await req.json();
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }

  const action = payload.action;
  if (
    action !== 'parse_activity' &&
    action !== 'weekly_retrospective' &&
    action !== 'shrink_activity'
  ) {
    return jsonResponse({ error: 'Unsupported action' }, 400);
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey);
  const limitPerHour = Number(Deno.env.get('AI_RATE_LIMIT_PER_HOUR') ?? '20');
  const windowStartIso = new Date(
    Date.now() - RATE_LIMIT_WINDOW_MS,
  ).toISOString();

  const { count, error: countError } = await adminClient
    .from('ai_request_logs')
    .select('id', { count: 'exact', head: true })
    .eq('user_id', user.id)
    .gte('created_at', windowStartIso);

  if (countError) {
    return jsonResponse({ error: 'Rate limit check failed' }, 500);
  }
  if ((count ?? 0) >= limitPerHour) {
    return jsonResponse(
      {
        error: 'rate_limited',
        message: 'Batas permintaan AI per jam tercapai. Coba lagi nanti.',
      },
      429,
    );
  }

  // Catat log sebelum memanggil LLM agar percobaan paralel ikut terbatasi.
  await adminClient.from('ai_request_logs').insert({
    user_id: user.id,
    action,
  });

  try {
    if (action === 'parse_activity') {
      const transcript = (payload.transcript ?? '').trim();
      if (!transcript) {
        return jsonResponse({ error: 'Transcript kosong' }, 400);
      }
      if (transcript.length > MAX_TRANSCRIPT_LENGTH) {
        return jsonResponse(
          { error: `Transcript maksimal ${MAX_TRANSCRIPT_LENGTH} karakter` },
          400,
        );
      }
      const nowIso = payload.nowIso ?? new Date().toISOString();
      const tzOffset = payload.timezoneOffsetMinutes ?? 0;

      const prompt = [
        'Ubah transkrip jadwal aktivitas (Bahasa Indonesia atau Inggris) menjadi JSON ketat tanpa teks tambahan.',
        `Waktu sekarang (UTC): ${nowIso}, offset zona waktu lokal (menit): ${tzOffset}.`,
        `Transkrip: "${transcript}"`,
        'Format JSON wajib:',
        '{"name":"string maks 100 char","durationMinutes":integer 1..1440,"energyLevel":"low"|"medium"|"high","scheduledAtIso":"ISO-8601 atau null","hourlyReminder":boolean}',
        'Jika durasi tidak disebutkan gunakan 25. Jika jadwal tidak disebutkan gunakan null.',
      ].join('\n');

      const result = await callGeminiJson(prompt);
      return jsonResponse({ data: result });
    }

    if (action === 'weekly_retrospective') {
      const summary = payload.summary ?? {};
      const prompt = [
        'Buat retrospektif produktivitas mingguan singkat dalam Bahasa Indonesia berdasarkan data berikut (tanpa mengarang angka di luar data):',
        JSON.stringify(summary).slice(0, 1500),
        'Format JSON wajib:',
        '{"headline":"1 kalimat ringkas","highlights":["maks 3 poin fakta singkat"],"suggestion":"1 saran konkret yang bisa langsung dilakukan"}',
      ].join('\n');

      const result = await callGeminiJson(prompt);
      return jsonResponse({ data: result });
    }

    const activityName = (payload.activityName ?? '').trim().slice(0, 100);
    if (!activityName) {
      return jsonResponse({ error: 'activityName kosong' }, 400);
    }
    const prompt = [
      `Pecah aktivitas "${activityName}" (${payload.durationMinutes ?? 30} menit) menjadi 3 langkah awal mikro 2 menit dalam Bahasa Indonesia untuk mengatasi prokrastinasi.`,
      'Format JSON wajib:',
      '{"steps":[{"title":"singkat maks 5 kata","instruction":"1 kalimat jelas","durationMinutes":2}]}',
    ].join('\n');

    const result = await callGeminiJson(prompt);
    return jsonResponse({ data: result });
  } catch (err) {
    return jsonResponse(
      {
        error: 'ai_unavailable',
        message: err instanceof Error ? err.message : 'Layanan AI gagal.',
      },
      502,
    );
  }
});
