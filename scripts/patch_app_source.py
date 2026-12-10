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

old_delete_action = "{canManage&&<button className=\"soft-button danger-button\" type=\"button\" onClick={()=>remove(r.id)}>حذف</button>}"
new_delete_action = "{(canManage||profile.role==='teacher'&&['students','circles'].includes(config.table)&&r.status!=='inactive')&&<button className=\"soft-button danger-button\" type=\"button\" onClick={()=>remove(r.id,r.status==='inactive')}>{['students','circles'].includes(config.table)?(r.status==='inactive'?'استعادة':'أرشفة'):'حذف'}</button>}"
if old_delete_action in source:
    source = source.replace(old_delete_action, new_delete_action, 1)
elif new_delete_action not in source:
    raise SystemExit("Could not locate the delete action; refusing a partial patch.")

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

remove_block = """const remove=async(id:string,archived=false)=>{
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
remove_start = source.find("const remove=async(id:string)=>{")
if remove_start >= 0:
    remove_end = source.find("\n  };", remove_start)
    if remove_end < 0:
        raise SystemExit("Could not locate end of remove handler.")
    source = source[:remove_start] + remove_block + source[remove_end + len("\n  };"):]
elif "const remove=async(id:string,archived=false)=>{" not in source:
    raise SystemExit("Could not locate remove handler; refusing a partial patch.")
