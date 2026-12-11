import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const authorization = req.headers.get("Authorization");
  if (!authorization) return json({ error: "يلزم تسجيل الدخول أولاً." }, 401);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const userClient = createClient(url, anonKey, { global: { headers: { Authorization: authorization } } });
  const adminClient = createClient(url, serviceKey);
  const { data: { user }, error: authError } = await userClient.auth.getUser();
  if (authError || !user) return json({ error: "جلسة الدخول غير صالحة." }, 401);

  const { data: profile, error: profileError } = await adminClient
    .from("profiles").select("role,status").eq("id", user.id).maybeSingle();
  if (profileError || !profile || profile.status !== "active") return json({ error: "الحساب غير نشط أو غير معروف." }, 403);
  if (!["admin", "supervisor", "teacher"].includes(profile.role)) return json({ error: "ليست لديك صلاحية حذف الطلاب." }, 403);

  let body: { student_id?: string };
  try { body = await req.json(); } catch { return json({ error: "بيانات الطلب غير صالحة." }, 400); }
  const studentId = body.student_id;
  if (!studentId || typeof studentId !== "string") return json({ error: "معرّف الطالب مطلوب." }, 400);

  if (profile.role === "teacher") {
    const { data: enrollments, error: enrollmentError } = await adminClient
      .from("circle_enrollments").select("circle_id").eq("student_id", studentId).eq("status", "active");
    if (enrollmentError) return json({ error: "تعذر التحقق من حلقات الطالب." }, 500);
    const circleIds = (enrollments || []).map((row) => row.circle_id);
    if (!circleIds.length) return json({ error: "الطالب ليس ضمن حلقة نشطة." }, 403);
    const { data: circles, error: circleError } = await adminClient
      .from("circles").select("id,teacher_id").in("id", circleIds);
    if (circleError) return json({ error: "تعذر التحقق من صلاحية حذف الطالب." }, 500);
    if (!(circles || []).some((circle) => circle.teacher_id === user.id)) {
      return json({ error: "لا يمكنك حذف طالب من حلقة معلم آخر." }, 403);
    }
  }

  const { error: deleteError } = await adminClient.from("students").delete().eq("id", studentId);
  if (deleteError) return json({ error: "تعذر حذف الطالب وسجلاته المرتبطة: " + deleteError.message }, 500);
  return json({ success: true, student_id: studentId, message: "تم حذف الطالب نهائياً من النظام." });
});