#!/usr/bin/env python3
from pathlib import Path
import sys

root = Path(sys.argv[1])
app = root / "src" / "App.tsx"
s = app.read_text(encoding="utf-8")
s = s.replace('src="/pwa-512.webp"', 'src="/masjid-logo.webp"')
s = s.replace("<b>حلقات أبي بكر الصديق</b>", "<b>حلقات مسجد أبي بكر الصديق</b>")

teacher_block = """   if(tab==='teachers'){
     const [circleResult,enrollmentResult]=await Promise.all([
       supabase.from('circles').select('id,name,teacher_id').eq('status','active'),
       supabase.from('circle_enrollments').select('circle_id,student_id').eq('status','active')
     ]);
     const circleRows=circleResult.data||[];
     const enrollmentRows=enrollmentResult.data||[];
     baseRows=baseRows.filter((t:any)=>t.role==='teacher').map((t:any)=>{
       const assigned=circleRows.filter((c:any)=>c.teacher_id===t.id);
       const ids=assigned.map((c:any)=>c.id);
       const count=new Set(enrollmentRows.filter((e:any)=>ids.includes(e.circle_id)).map((e:any)=>e.student_id)).size;
       return {...t,circle_names:assigned.map((c:any)=>c.name).join('، ')||'غير مسند',student_count:count};
     });
   }
"""
if s.count(teacher_block) > 1:
    first = s.find(teacher_block)
    s = s[:first + len(teacher_block)] + s[first + len(teacher_block):].replace(teacher_block, "")

s = s.replace(" const canEdit=(canManage||teacherScope)&&tab!=='teachers'&&tab!=='reports';", " const canEdit=canManage||teacherScope;")
old_headers = "{canEdit&&tab!=='notifications'&&<th>إجراءات</th>}" + "{tab==='notifications'&&<th>حالة القراءة</th>}" * 7
new_headers = "{canEdit&&<th>إجراءات</th>}{tab==='notifications'&&<th>حالة القراءة</th>}"
s = s.replace(old_headers, new_headers)

old_action = """{canEdit&&tab!=='notifications'&&<td>{r._pending?<span className="pill pending">محلي</span>:<div className="row-actions"><button className="soft-button" type="button" onClick={()=>{setEditingId(r.id);setForm((f:any)=>({...f,...r,full_name:r.full_name||'',birth_date:r.birth_date||'',phone:r.phone||'',address:r.address||'',student_notes:r.notes||'',name:r.name||'',description:r.description||'',location:r.location||'',capacity:r.capacity??'',attendance_status:r.status||'present',note:r.note||'',notification_title:r.title||'',notification_body:r.body||''}));setShowAdd(true);window.scrollTo({top:0,behavior:'smooth'});}}>تعديل</button>{(canManage||profile.role==='teacher'&&(config.table==='students'||['attendance','memorization','evaluations'].includes(tab)))&&<button className="soft-button danger-button" type="button" onClick={()=>remove(r.id)}>حذف</button>}</div>}</td>}"""
new_action = """{canEdit&&<td>{r._pending?<span className="pill pending">محلي</span>:<div className="row-actions">{config.add&&tab!=='notifications'&&<button className="soft-button" type="button" onClick={()=>{setEditingId(r.id);setForm((f:any)=>({...f,...r,full_name:r.full_name||'',birth_date:r.birth_date||'',phone:r.phone||'',address:r.address||'',student_notes:r.notes||'',name:r.name||'',description:r.description||'',location:r.location||'',capacity:r.capacity??'',attendance_status:r.status||'present',note:r.note||'',notification_title:r.title||'',notification_body:r.body||''}));setShowAdd(true);window.scrollTo({top:0,behavior:'smooth'});}}>تعديل</button>}{(canManage||profile.role==='teacher'&&(['students','attendance','memorization','evaluations'].includes(tab)))&&<button className="soft-button danger-button" type="button" onClick={()=>remove(r.id)}>حذف نهائي</button>}</div>}</td>}"""
if old_action in s:
    s = s.replace(old_action, new_action, 1)
elif "حذف نهائي</button>" not in s:
    raise SystemExit("Row delete action not found; refusing to continue.")

needle = """    if(!(canManage||teacherActivity)){setMsg('ليست لديك صلاحية حذف هذا السجل.');return;}
    if(!confirm('هل تريد حذف هذا السجل نهائياً من قاعدة البيانات؟'))return;
    const {error}=await supabase.from(table).delete().eq('id',id);
    if(error){setMsg('تعذر الحذف: '+error.message+' إذا كان السجل مرتبطاً بتاريخ دراسي فلن يُحذف حفاظاً على سلامة البيانات.');return;}
    setRows(rows=>rows.filter(row=>row.id!==id));
    setMsg('تم حذف السجل نهائياً من قاعدة البيانات.');"""
replacement = """    if(!(canManage||teacherActivity)){setMsg('ليست لديك صلاحية حذف هذا السجل.');return;}
    const label=tab==='teachers'?'حساب المعلم':tab==='students'?'الطالب':tab==='circles'?'الحلقة':tab==='notifications'?'التنبيه':tab==='reports'?'التقرير':'السجل';
    if(!confirm(`هل تريد حذف ${label} نهائياً؟ لا يمكن التراجع عن هذا الإجراء.`))return;
    if(tab==='teachers'){
      const {data,error}=await supabase.functions.invoke('delete-teacher',{body:{user_id:id}});
      if(error||data?.error){setMsg('تعذر حذف حساب المعلم: '+(data?.error||error?.message||'خطأ غير معروف'));return;}
    }else{
      const {error}=await supabase.from(table).delete().eq('id',id);
      if(error){setMsg('تعذر الحذف النهائي: '+error.message);return;}
    }
    setRows(rows=>rows.filter(row=>row.id!==id));
    setMsg(tab==='teachers'?'تم حذف حساب المعلم نهائياً وتعطيل كود دخوله.':'تم الحذف نهائياً من قاعدة البيانات والسجلات المرتبطة به.');"""
if needle in s:
    s = s.replace(needle, replacement, 1)
elif "supabase.functions.invoke('delete-teacher'" not in s:
    raise SystemExit("Delete handler not found; refusing to continue.")

app.write_text(s, encoding="utf-8")

migrations = root / "supabase" / "migrations"
migrations.mkdir(parents=True, exist_ok=True)
(migrations / "20261211110000_permanent_delete_records.sql").write_text("""-- Permanent deletion: remove dependent student/circle activity rows atomically.
alter table public.attendance drop constraint if exists attendance_student_id_fkey;
alter table public.attendance add constraint attendance_student_id_fkey foreign key (student_id) references public.students(id) on delete cascade;
alter table public.attendance drop constraint if exists attendance_circle_id_fkey;
alter table public.attendance add constraint attendance_circle_id_fkey foreign key (circle_id) references public.circles(id) on delete cascade;
alter table public.circle_enrollments drop constraint if exists circle_enrollments_student_id_fkey;
alter table public.circle_enrollments add constraint circle_enrollments_student_id_fkey foreign key (student_id) references public.students(id) on delete cascade;
alter table public.circle_enrollments drop constraint if exists circle_enrollments_circle_id_fkey;
alter table public.circle_enrollments add constraint circle_enrollments_circle_id_fkey foreign key (circle_id) references public.circles(id) on delete cascade;
alter table public.memorization_records drop constraint if exists memorization_records_student_id_fkey;
alter table public.memorization_records add constraint memorization_records_student_id_fkey foreign key (student_id) references public.students(id) on delete cascade;
alter table public.memorization_records drop constraint if exists memorization_records_circle_id_fkey;
alter table public.memorization_records add constraint memorization_records_circle_id_fkey foreign key (circle_id) references public.circles(id) on delete cascade;
alter table public.evaluations drop constraint if exists evaluations_student_id_fkey;
alter table public.evaluations add constraint evaluations_student_id_fkey foreign key (student_id) references public.students(id) on delete cascade;
alter table public.evaluations drop constraint if exists evaluations_circle_id_fkey;
alter table public.evaluations add constraint evaluations_circle_id_fkey foreign key (circle_id) references public.circles(id) on delete cascade;
drop policy if exists monthly_reports_delete_admin on public.monthly_guardian_reports;
create policy monthly_reports_delete_admin on public.monthly_guardian_reports for delete to authenticated
using (private.has_any_role(array['admin'::public.app_role, 'supervisor'::public.app_role]));
""", encoding="utf-8")

fn = root / "supabase" / "functions" / "delete-teacher"
fn.mkdir(parents=True, exist_ok=True)
(fn / "index.ts").write_text("""import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const cors = {"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json"};
const reply = (body: unknown, status=200) => new Response(JSON.stringify(body), {status, headers:cors});
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", {headers:cors});
  if (req.method !== "POST") return reply({error:"Method not allowed"},405);
  try {
    const authorization=req.headers.get("Authorization"), url=Deno.env.get("SUPABASE_URL"), anon=Deno.env.get("SUPABASE_ANON_KEY"), service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if(!authorization||!url||!anon||!service) return reply({error:"إعدادات الخدمة غير مكتملة."},500);
    const caller=createClient(url,anon,{global:{headers:{Authorization:authorization}},auth:{persistSession:false,autoRefreshToken:false}});
    const {data:authData,error:authError}=await caller.auth.getUser();
    if(authError||!authData.user) return reply({error:"انتهت جلسة الدخول. أعد تسجيل الدخول."},401);
    const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
    const {data:actor,error:actorError}=await admin.from("profiles").select("role").eq("id",authData.user.id).single();
    if(actorError||!actor||!["admin","supervisor"].includes(actor.role)) return reply({error:"ليست لديك صلاحية حذف حسابات المعلمين."},403);
    const body=await req.json(), targetId=body?.user_id;
    if(typeof targetId!=="string"||!targetId||targetId===authData.user.id) return reply({error:"معرّف الحساب غير صالح."},400);
    const {data:target,error:targetError}=await admin.from("profiles").select("id,role").eq("id",targetId).single();
    if(targetError||!target) return reply({error:"حساب المعلم غير موجود."},404);
    if(target.role!=="teacher") return reply({error:"يمكن حذف حسابات المعلمين فقط من هذه الشاشة."},400);
    const {data:codes,error:codeError}=await admin.from("login_codes").select("account_key").eq("auth_user_id",targetId);
    if(codeError) return reply({error:"تعذر التحقق من كود دخول المعلم."},500);
    const keys=(codes||[]).map((row)=>row.account_key);
    if(keys.length){const {error}=await admin.from("login_codes").update({is_active:false}).in("account_key",keys);if(error)return reply({error:"تعذر تعطيل كود الدخول. لم يتم حذف الحساب."},500);}
    const {error:deleteError}=await admin.auth.admin.deleteUser(targetId);
    if(deleteError){if(keys.length)await admin.from("login_codes").update({is_active:true}).in("account_key",keys);return reply({error:"تعذر حذف حساب المصادقة: "+deleteError.message},500);}
    return reply({success:true});
  } catch { return reply({error:"حدث خطأ غير متوقع أثناء حذف الحساب."},500); }
});
""", encoding="utf-8")
print("Hard-delete patches applied.")
