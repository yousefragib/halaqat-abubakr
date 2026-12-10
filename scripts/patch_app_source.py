#!/usr/bin/env python3
from pathlib import Path
import sys

target = Path(sys.argv[1])
source = target.read_text(encoding="utf-8")
if source.count("\n") == 0 and "\\n" in source:
    source = source.replace("\\n", "\n")

old_login = """     const {data,error}=await supabase.functions.invoke('code-login',{body:{code}});
     if(error)throw new Error('تعذر الاتصال بخدمة تسجيل الدخول. تحقق من الإنترنت ثم أعد المحاولة.');"""
new_login = """     const {data,error}=await supabase.functions.invoke('code-login',{body:{code}});
     if(error){
       let detail='';
       try{const context=(error as any).context;if(context&&typeof context.clone==='function'){const payload=await context.clone().json();detail=payload?.error||payload?.message||'';}}catch{}
       throw new Error(detail||'تعذر الاتصال بخدمة تسجيل الدخول. تحقق من الإنترنت ثم أعد المحاولة.');
     }"""
if old_login in source:
    source = source.replace(old_login, new_login, 1)
elif "payload?.error||payload?.message" not in source:
    raise SystemExit("Could not locate the login error handler; refusing a partial patch.")

old_activity = """ const activity=['attendance','memorization','evaluations'].includes(tab);
 const canEdit=canManage||(activity&&profile.role==='teacher');
 const add=async(e:FormEvent)=>{"""
new_activity = """ const activity=['attendance','memorization','evaluations'].includes(tab);
 const teacherScope=profile.role==='teacher'&&['students','circles','attendance','memorization','evaluations'].includes(tab);
 const canEdit=canManage||teacherScope;
 const add=async(e:FormEvent)=>{"""
if old_activity in source:
    source = source.replace(old_activity, new_activity, 1)
elif "const teacherScope=profile.role==='teacher'&&['students','circles','attendance','memorization','evaluations'].includes(tab);" not in source:
    raise SystemExit("Could not locate the activity permission block; refusing a partial patch.")

old_header = "{canManage&&tab!=='notifications'&&<th>إجراءات</th>}"
new_header = "{canEdit&&tab!=='notifications'&&<th>إجراءات</th>}"
if old_header in source:
    source = source.replace(old_header, new_header, 1)
elif new_header not in source:
    raise SystemExit("Could not locate the action header; refusing a partial patch.")

old_actions = """{canManage&&tab!=='notifications'&&<td>{r._pending?<span className="pill pending">محلي</span>:<div className="row-actions"><button className="soft-button" type="button" onClick={()=>{setEditingId(r.id);setForm((f:any)=>({...f,...r,full_name:r.full_name||'',phone:r.phone||'',address:r.address||'',name:r.name||'',description:r.description||'',location:r.location||'',capacity:r.capacity??'',attendance_status:r.status||'present',note:r.note||'',notification_title:r.title||'',notification_body:r.body||''}));setShowAdd(true);window.scrollTo({top:0,behavior:'smooth'});}}>تعديل</button><button className="soft-button danger-button" type="button" onClick={()=>remove(r.id)}>حذف</button></div>}</td>}"""
new_actions = """{canEdit&&tab!=='notifications'&&<td>{r._pending?<span className="pill pending">محلي</span>:<div className="row-actions"><button className="soft-button" type="button" onClick={()=>{setEditingId(r.id);setForm((f:any)=>({...f,...r,full_name:r.full_name||'',phone:r.phone||'',address:r.address||'',name:r.name||'',description:r.description||'',location:r.location||'',capacity:r.capacity??'',attendance_status:r.status||'present',note:r.note||'',notification_title:r.title||'',notification_body:r.body||''}));setShowAdd(true);window.scrollTo({top:0,behavior:'smooth'});}}>تعديل</button>{canManage&&<button className="soft-button danger-button" type="button" onClick={()=>remove(r.id)}>حذف</button>}</div>}</td>}"""
if old_actions in source:
    source = source.replace(old_actions, new_actions, 1)
elif new_actions not in source:
    raise SystemExit("Could not locate the row actions; refusing a partial patch.")

old_map = "const notifications=recipients.map(r=>({recipient_id:r.id,title,body,category:'general'}));"
new_map = "const notifications=recipients.map((r: {id: string})=>({recipient_id:r.id,title,body,category:'general'}));"
if old_map in source:
    source = source.replace(old_map, new_map, 1)
elif new_map not in source:
    raise SystemExit("Could not locate recipient mapping; refusing a partial patch.")


# Teacher data scope: circles, students, and records are limited by database RLS.
def patch(old, new, label):
    global source
    if old in source:
        source = source.replace(old, new, 1)
    elif new not in source:
        already_applied = (
            label == "teacher-owned circle insert"
            and "teacher_id:profile.role==='teacher'?profile.id" in source
        )
        if not already_applied:
            raise SystemExit("Could not locate " + label + "; refusing a partial patch.")

patch("if(['attendance','memorization','evaluations'].includes(tab)){",
      "if(['students','attendance','memorization','evaluations'].includes(tab)){",
      "related circle loading")
patch("if(tab==='circles')payload={name:form.name.trim(),description:form.description||null,location:form.location||null,capacity:form.capacity?Number(form.capacity):null};",
      "if(tab==='circles')payload={name:form.name.trim(),description:form.description||null,location:form.location||null,capacity:form.capacity?Number(form.capacity):null,...(profile.role==='teacher'?{teacher_id:profile.id}:{})};",
      "teacher-owned circle insert")
patch("const canQueueOffline=['students','circles','attendance','memorization_records','evaluations'].includes(config.table);",
      "const canQueueOffline=['students','circles','attendance','memorization_records','evaluations'].includes(config.table)&&!(tab==='students'&&profile.role==='teacher');",
      "teacher student online enrollment")
patch("""const {error}=await supabase.from(config.table).insert(payload);
         if(error){""",
      """const {error}=await supabase.from(config.table).insert(payload);
         if(!error&&tab==='students'&&profile.role==='teacher'){
           if(!form.circle_id)throw new Error('اختر الحلقة التي سيلتحق بها الطالب.');
           const {error:enrollmentError}=await supabase.from('circle_enrollments').insert({id:crypto.randomUUID(),circle_id:form.circle_id,student_id:payload.id,started_on:new Date().toISOString().slice(0,10),status:'active'});
           if(enrollmentError)throw enrollmentError;
         }
         if(error){""",
      "student enrollment")
patch("""{config.add&&(canManage||(activity&&canRecord))&&<button className="primary add-btn\"""",
      """{config.add&&(canManage||teacherScope)&&<button className="primary add-btn\"""",
      "teacher add controls")
patch(""" {tab==='students'&&<><label>اسم الطالب<input required value={form.full_name} onChange={e=>update('full_name',e.target.value)}/></label><label>رقم الهاتف<input value={form.phone} onChange={e=>update('phone',e.target.value)}/></label><label>العنوان<input value={form.address} onChange={e=>update('address',e.target.value)}/></label></>}""",
      """ {tab==='students'&&<><label>اسم الطالب<input required value={form.full_name} onChange={e=>update('full_name',e.target.value)}/></label><label>رقم الهاتف<input value={form.phone} onChange={e=>update('phone',e.target.value)}/></label><label>العنوان<input value={form.address} onChange={e=>update('address',e.target.value)}/></label>{profile.role==='teacher'&&!editingId&&<label>الحلقة<select required value={form.circle_id} onChange={e=>update('circle_id',e.target.value)}><option value="">اختر حلقتك</option>{circles.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></label>}</>}""",
      "teacher student circle selector")
assert "const teacherScope=profile.role==='teacher'&&['students','circles','attendance','memorization','evaluations'].includes(tab);" in source
assert "circle_enrollments').insert" in source


# Let managers assign an existing/new circle to a teacher; the database still enforces teacher ownership.
patch(" const [circles,setCircles]=useState<any[]>([]);",
      " const [circles,setCircles]=useState<any[]>([]);\n const [teachers,setTeachers]=useState<any[]>([]);",
      "teacher selector state")
patch(" const [teachers,setTeachers]=useState<any[]>([]);",
      " const [teachers,setTeachers]=useState<any[]>([]);\n useEffect(()=>{if(tab==='circles'&&['admin','supervisor'].includes(profile.role)){supabase.from('profiles').select('id,full_name').eq('role','teacher').eq('status','active').order('full_name').then(({data})=>setTeachers(data||[]));}},[tab,profile.role]);",
      "manager teacher list")
patch("if(tab==='circles')payload={name:form.name.trim(),description:form.description||null,location:form.location||null,capacity:form.capacity?Number(form.capacity):null,...(profile.role==='teacher'?{teacher_id:profile.id}:{})};",
      "if(tab==='circles')payload={name:form.name.trim(),description:form.description||null,location:form.location||null,capacity:form.capacity?Number(form.capacity):null,teacher_id:profile.role==='teacher'?profile.id:(form.teacher_id||null)};",
      "manager circle assignment")
patch("{tab==='circles'&&<><label>اسم الحلقة<input required value={form.name} onChange={e=>update('name',e.target.value)}/></label><label>الموقع<input value={form.location} onChange={e=>update('location',e.target.value)}/></label><label>السعة<input type=\"number\" min=\"1\" value={form.capacity} onChange={e=>update('capacity',e.target.value)}/></label><label className=\"wide\">الوصف<textarea value={form.description} onChange={e=>update('description',e.target.value)}/></label></>}",
      "{tab==='circles'&&<><label>اسم الحلقة<input required value={form.name} onChange={e=>update('name',e.target.value)}/></label><label>الموقع<input value={form.location} onChange={e=>update('location',e.target.value)}/></label><label>السعة<input type=\"number\" min=\"1\" value={form.capacity} onChange={e=>update('capacity',e.target.value)}/></label>{canManage&&<label>المعلم المسؤول<select value={form.teacher_id||''} onChange={e=>update('teacher_id',e.target.value)}><option value=\"\">غير مسند</option>{teachers.map(t=><option key={t.id} value={t.id}>{t.full_name}</option>)}</select></label>}<label className=\"wide\">الوصف<textarea value={form.description} onChange={e=>update('description',e.target.value)}/></label></>}",
      "manager circle teacher selector")
assert "const [teachers,setTeachers]=useState<any[]>([]);" in source

# The teacher selector state may have been injected by an earlier revision.
teacher_state = " const [teachers,setTeachers]=useState<any[]>([]);"
seen_teacher_state = False
normalized_lines = []
for line in source.splitlines():
    if line.strip() == teacher_state.strip():
        if seen_teacher_state:
            continue
        seen_teacher_state = True
    normalized_lines.append(line)
source = "\n".join(normalized_lines) + "\n"

print("=== APP DATA HANDLER ===")
for idx, line in enumerate(source.splitlines()[128:185], 129):
    print(f"{idx}: {line}")
print("=== APP FORM ===")
for idx, line in enumerate(source.splitlines()[188:205], 189):
    print(f"{idx}: {line}")

target.write_text(source, encoding="utf-8")

vite_env = target.parent / "vite-env.d.ts"
vite_env.write_text('/// <reference types="vite/client" />\n', encoding="utf-8")

updated = target.read_text(encoding="utf-8")
assert "const teacherScope=profile.role==='teacher'&&['students','circles','attendance','memorization','evaluations'].includes(tab);" in updated
assert "circle_enrollments').insert" in updated
assert "const notifications=recipients.map((r: {id: string})=>" in updated
assert "payload?.error||payload?.message" in updated
assert vite_env.exists()
print("Verified: teacher edit action enabled for activity records; delete remains manager-only; login errors are shown; Vite client types are declared.")

# Web-only validation workflow: Android APK generation is intentionally deferred.
