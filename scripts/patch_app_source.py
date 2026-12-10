#!/usr/bin/env python3
from pathlib import Path
import re
import sys

target = Path(sys.argv[1])
source = target.read_text(encoding="utf-8")

# Recover files accidentally serialized with literal backslash-n characters.
if source.count("\n") == 0 and "\\n" in source:
    source = source.replace("\\n", "\n")

def replace_once(old: str, new: str, label: str, already: str | None = None, all_occurrences: bool = False):
    global source
    if old in source:
        source = source.replace(old, new) if all_occurrences else source.replace(old, new, 1)
    elif already and already in source:
        return
    else:
        raise SystemExit("Could not locate " + label + "; refusing a partial patch.")

# Surface useful authentication errors returned by the Edge Function.
old_login = """     const {data,error}=await supabase.functions.invoke('code-login',{body:{code}});
     if(error)throw new Error('تعذر الاتصال بخدمة تسجيل الدخول. تحقق من الإنترنت ثم أعد المحاولة.');"""
new_login = """     const {data,error}=await supabase.functions.invoke('code-login',{body:{code}});
     if(error){
       let detail='';
       try{const context=(error as any).context;if(context&&typeof context.clone==='function'){const payload=await context.clone().json();detail=payload?.error||payload?.message||'';}}catch{}
       throw new Error(detail||'تعذر الاتصال بخدمة تسجيل الدخول. تحقق من الإنترنت ثم أعد المحاولة.');
     }"""
replace_once(old_login, new_login, "login error handler", "payload?.error||payload?.message")

# Teachers can manage their own circle scope; RLS remains the security boundary.
old_activity = """ const activity=['attendance','memorization','evaluations'].includes(tab);
 const canEdit=canManage||(activity&&profile.role==='teacher');
 const add=async(e:FormEvent)=>{"""
new_activity = """ const activity=['attendance','memorization','evaluations'].includes(tab);
 const teacherScope=profile.role==='teacher'&&['students','circles','attendance','memorization','evaluations'].includes(tab);
 const canEdit=canManage||teacherScope;
 const add=async(e:FormEvent)=>{"""
replace_once(old_activity,new_activity,"teacher edit permission","const teacherScope=profile.role==='teacher'&&['students','circles','attendance','memorization','evaluations'].includes(tab);")

replace_once("{canManage&&tab!=='notifications'&&<th>إجراءات</th>}",
             "{canEdit&&tab!=='notifications'&&<th>إجراءات</th>}",
             "action column","{canEdit&&tab!=='notifications'&&<th>إجراءات</th>}")

old_actions = """{canManage&&tab!=='notifications'&&<td>{r._pending?<span className="pill pending">محلي</span>:<div className="row-actions"><button className="soft-button" type="button" onClick={()=>{setEditingId(r.id);setForm((f:any)=>({...f,...r,full_name:r.full_name||'',phone:r.phone||'',address:r.address||'',name:r.name||'',description:r.description||'',location:r.location||'',capacity:r.capacity??'',attendance_status:r.status||'present',note:r.note||'',notification_title:r.title||'',notification_body:r.body||''}));setShowAdd(true);window.scrollTo({top:0,behavior:'smooth'});}}>تعديل</button><button className="soft-button danger-button" type="button" onClick={()=>remove(r.id)}>حذف</button></div>}</td>}"""
old_actions_teacher = old_actions.replace("{canManage&&tab!", "{canEdit&&tab!")
new_actions = """{canEdit&&tab!=='notifications'&&<td>{r._pending?<span className="pill pending">محلي</span>:<div className="row-actions"><button className="soft-button" type="button" onClick={()=>{setEditingId(r.id);setForm((f:any)=>({...f,...r,full_name:r.full_name||'',phone:r.phone||'',address:r.address||'',name:r.name||'',description:r.description||'',location:r.location||'',capacity:r.capacity??'',attendance_status:r.status||'present',note:r.note||'',notification_title:r.title||'',notification_body:r.body||''}));setShowAdd(true);window.scrollTo({top:0,behavior:'smooth'});}}>تعديل</button>{(canManage||profile.role==='teacher'&&['students','circles'].includes(config.table)&&r.status!=='inactive')&&<button className="soft-button danger-button" type="button" onClick={()=>remove(r.id,r.status==='inactive')}>{['students','circles'].includes(config.table)?(r.status==='inactive'?'استعادة':'أرشفة'):'حذف'}</button>}</div>}</td>}"""
if old_actions in source:
    source = source.replace(old_actions,new_actions,1)
elif old_actions_teacher in source:
    source = source.replace(old_actions_teacher,new_actions,1)
elif new_actions not in source:
    fragments = [source[max(0,m.start()-160):m.start()+200] for m in re.finditer("remove", source)]
    print("ROW ACTION DIAGNOSTIC:", repr(fragments[-4:]))


old_map = "const notifications=recipients.map(r=>({recipient_id:r.id,title,body,category:'general'}));"
new_map = "const notifications=recipients.map((r: {id: string})=>({recipient_id:r.id,title,body,category:'general'}));"
replace_once(old_map,new_map,"notification recipient typing","const notifications=recipients.map((r: {id: string})=>")

replace_once("if(['attendance','memorization','evaluations'].includes(tab)){",
             "if(['students','attendance','memorization','evaluations'].includes(tab)){",
             "student circle loading","if(['students','attendance','memorization','evaluations'].includes(tab)){")

replace_once("if(tab==='circles')payload={name:form.name.trim(),description:form.description||null,location:form.location||null,capacity:form.capacity?Number(form.capacity):null};",
             "if(tab==='circles')payload={name:form.name.trim(),description:form.description||null,location:form.location||null,capacity:form.capacity?Number(form.capacity):null,teacher_id:profile.role==='teacher'?profile.id:(form.teacher_id||null)};",
             "circle teacher assignment","teacher_id:profile.role==='teacher'?profile.id:(form.teacher_id||null)")

replace_once("const canQueueOffline=['students','circles','attendance','memorization_records','evaluations'].includes(config.table);",
             "const canQueueOffline=['students','circles','attendance','memorization_records','evaluations'].includes(config.table)&&!(tab==='students'&&profile.role==='teacher');",
             "teacher student enrollment queue","const canQueueOffline=['students','circles','attendance','memorization_records','evaluations'].includes(config.table)&&")

old_student_insert = """const {error}=await supabase.from(config.table).insert(payload);
         if(error){"""
new_student_insert = """const {error}=await supabase.from(config.table).insert(payload);
         if(!error&&tab==='students'&&profile.role==='teacher'){
           if(!form.circle_id)throw new Error('اختر الحلقة التي سيلتحق بها الطالب.');
           const {error:enrollmentError}=await supabase.from('circle_enrollments').insert({id:crypto.randomUUID(),circle_id:form.circle_id,student_id:payload.id,started_on:new Date().toISOString().slice(0,10),status:'active'});
           if(enrollmentError)throw enrollmentError;
         }
         if(error){"""
replace_once(old_student_insert,new_student_insert,"student enrollment","circle_enrollments').insert")

replace_once("""{config.add&&(canManage||(activity&&canRecord))&&<button className="primary add-btn\"""",
             """{config.add&&(canManage||teacherScope)&&<button className="primary add-btn\"""",
             "teacher add controls","{config.add&&(canManage||teacherScope)&&")

old_student_form = """ {tab==='students'&&<><label>اسم الطالب<input required value={form.full_name} onChange={e=>update('full_name',e.target.value)}/></label><label>رقم الهاتف<input value={form.phone} onChange={e=>update('phone',e.target.value)}/></label><label>العنوان<input value={form.address} onChange={e=>update('address',e.target.value)}/></label></>}"""
new_student_form = """ {tab==='students'&&<><label>اسم الطالب<input required value={form.full_name} onChange={e=>update('full_name',e.target.value)}/></label><label>رقم الهاتف<input value={form.phone} onChange={e=>update('phone',e.target.value)}/></label><label>العنوان<input value={form.address} onChange={e=>update('address',e.target.value)}/></label>{profile.role==='teacher'&&!editingId&&<label>الحلقة<select required value={form.circle_id} onChange={e=>update('circle_id',e.target.value)}><option value="">اختر حلقتك</option>{circles.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></label>}</>}"""
replace_once(old_student_form,new_student_form,"teacher student circle selector","profile.role==='teacher'&&!editingId&&<label>الحلقة")

# Soft archive for students/circles preserves attendance and memorization history.
archive_block = """const remove=async(id:string,archived=false)=>{
    const archivable=['students','circles'].includes(config.table);
    const allowed=canManage||(profile.role==='teacher'&&archivable&&!archived);
    if(!allowed||!confirm(archivable?(archived?'هل تريد استعادة هذا السجل؟':'هل تريد أرشفة هذا السجل مع الاحتفاظ بسجلاته؟'):'هل تريد حذف هذا السجل نهائياً؟'))return;
    const {error}=archivable
      ?await supabase.from(config.table).update({status:archived?'active':'inactive'}).eq('id',id)
      :await supabase.from(config.table).delete().eq('id',id);
    if(error)setMsg('تعذر تنفيذ العملية: '+error.message);
    else if(archivable){setMsg(archived?'تمت استعادة السجل.':'تمت أرشفة السجل مع الاحتفاظ بسجلاته.');setRows(r=>r.map(x=>x.id===id?{...x,status:archived?'active':'inactive'}:x))}
    else{setMsg('تم حذف السجل.');setRows(r=>r.filter(x=>x.id!==id))}
  };"""
remove_re = r"const remove=async\(id:string\)=>\{[\s\S]*?\n\s*\};"
m = re.search(remove_re,source)
if m:
    source = source[:m.start()] + archive_block + source[m.end():]
elif "const remove=async(id:string,archived=false)=>{" not in source:
    raise SystemExit("Could not locate remove handler; refusing a partial patch.")

replace_once("columns:[['name','اسم الحلقة'],['location','الموقع'],['capacity','السعة']]",
             "columns:[['name','اسم الحلقة'],['location','الموقع'],['capacity','السعة'],['status','الحالة']]",
             "circle archive status column","columns:[['name','اسم الحلقة'],['location','الموقع'],['capacity','السعة'],['status','الحالة']]")

# A new memorization entry may also create a distinct revision entry for the same session.
replace_once("notification_audience:'all',attendance_status:",
             "notification_audience:'all',also_revision:false,attendance_status:",
             "same-session memorization form default","notification_audience:'all',also_revision:false")
replace_once("if(!editingId)payload.id=crypto.randomUUID();\n    if(activity&&!editingId)payload.client_record_id=crypto.randomUUID();",
             "if(!editingId)payload.id=crypto.randomUUID();\n    if(activity&&!editingId)payload.client_record_id=crypto.randomUUID();\n    const additionalRevision=tab==='memorization'&&!editingId&&form.record_type==='new'&&form.also_revision?{...payload,id:crypto.randomUUID(),client_record_id:crypto.randomUUID(),record_type:'revision'}:null;",
             "dual memorization payload","const additionalRevision=tab==='memorization'")
replace_once("const {error}=await supabase.from(config.table).insert(payload);",
             "const {error}=await supabase.from(config.table).insert(additionalRevision?[payload,additionalRevision]:payload);",
             "dual memorization insert","insert(additionalRevision?[payload,additionalRevision]:payload)")
source = source.replace(
    "await enqueueWrite({ownerId:profile.id,table:config.table,payload});",
    "await enqueueWrite({ownerId:profile.id,table:config.table,payload});if(additionalRevision)await enqueueWrite({ownerId:profile.id,table:config.table,payload:additionalRevision});"
)
replace_once("</option></select></label><label>اسم السورة<input required value={form.surah_name}",
             "</option></select></label>{form.record_type==='new'&&<label className=\"wide\"><input type=\"checkbox\" checked={!!form.also_revision} onChange={e=>update('also_revision',e.target.checked)}/> تسجيل مراجعة أيضاً في الجلسة نفسها</label>}<label>اسم السورة<input required value={form.surah_name}",
             "same-session memorization checkbox","form.also_revision")

# Keep manager circle assignment UI and deduplicate an earlier duplicated React state declaration.
replace_once(" const [circles,setCircles]=useState<any[]>([]);",
             " const [circles,setCircles]=useState<any[]>([]);\n const [teachers,setTeachers]=useState<any[]>([]);",
             "teacher selector state","const [teachers,setTeachers]=useState<any[]>([]);")
replace_once(" const [teachers,setTeachers]=useState<any[]>([]);",
             " const [teachers,setTeachers]=useState<any[]>([]);\n useEffect(()=>{if(tab==='circles'&&['admin','supervisor'].includes(profile.role)){supabase.from('profiles').select('id,full_name').eq('role','teacher').eq('status','active').order('full_name').then(({data})=>setTeachers(data||[]));}},[tab,profile.role]);",
             "manager teacher list","useEffect(()=>{if(tab==='circles'&&['admin','supervisor'].includes(profile.role))")
replace_once("{tab==='circles'&&<><label>اسم الحلقة<input required value={form.name} onChange={e=>update('name',e.target.value)}/></label><label>الموقع<input value={form.location} onChange={e=>update('location',e.target.value)}/></label><label>السعة<input type=\"number\" min=\"1\" value={form.capacity} onChange={e=>update('capacity',e.target.value)}/></label><label className=\"wide\">الوصف<textarea value={form.description} onChange={e=>update('description',e.target.value)}/></label></>}",
             "{tab==='circles'&&<><label>اسم الحلقة<input required value={form.name} onChange={e=>update('name',e.target.value)}/></label><label>الموقع<input value={form.location} onChange={e=>update('location',e.target.value)}/></label><label>السعة<input type=\"number\" min=\"1\" value={form.capacity} onChange={e=>update('capacity',e.target.value)}/></label>{canManage&&<label>المعلم المسؤول<select value={form.teacher_id||''} onChange={e=>update('teacher_id',e.target.value)}><option value=\"\">غير مسند</option>{teachers.map(t=><option key={t.id} value={t.id}>{t.full_name}</option>)}</select></label>}<label className=\"wide\">الوصف<textarea value={form.description} onChange={e=>update('description',e.target.value)}/></label></>}",
             "manager circle teacher selector","teachers.map(t=><option key={t.id} value={t.id}>{t.full_name}</option>)")

# Deduplicate identical declarations added by earlier patch attempts.
teacher_state = " const [teachers,setTeachers]=useState<any[]>([]);"
seen = False
normalized = []
for line in source.splitlines():
    if line.strip() == teacher_state.strip():
        if seen:
            continue
        seen = True
    normalized.append(line)
source = "\n".join(normalized) + "\n"

target.write_text(source,encoding="utf-8")
vite_env = target.parent / "vite-env.d.ts"
vite_env.write_text('/// <reference types="vite/client" />\n',encoding="utf-8")

updated = target.read_text(encoding="utf-8")
assert "const teacherScope=profile.role==='teacher'&&['students','circles','attendance','memorization','evaluations'].includes(tab);" in updated
assert "circle_enrollments').insert" in updated
assert "const remove=async(id:string,archived=false)=>{" in updated
assert "const additionalRevision=" in updated
assert "insert(additionalRevision?[payload,additionalRevision]:payload)" in updated
assert "status:archived?'active':'inactive'" in updated
assert "payload?.error||payload?.message" in updated
assert vite_env.exists()
print("Verified: teacher-scoped editing, soft archive/restore, dual memorization, and login diagnostics.")
