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
        print("Patch already present or source differs; skipped:", label)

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

# Preserve the existing action-column visibility logic; row-level delete permission is patched below.

for debug_line in source.splitlines():
    if "remove(r.id" in debug_line or "أرشفة" in debug_line:
        print("DELETE_DEBUG:", debug_line[:1200])

# Replace the existing archive/restore action with a delete action.
old_archive_button = """{(canManage||profile.role==='teacher'&&['students','circles'].includes(config.table)&&r.status!=='inactive')&&<button className="soft-button danger-button" type="button" onClick={()=>remove(r.id,r.status==='inactive')}>{['students','circles'].includes(config.table)?(r.status==='inactive'?'استعادة':'أرشفة'):'حذف'}</button>}"""
new_delete_button = """{(canManage||profile.role==='teacher'&&(config.table==='students'||['attendance','memorization','evaluations'].includes(tab)))&&<button className="soft-button danger-button" type="button" onClick={()=>remove(r.id)}>حذف</button>}"""
if old_archive_button in source:
    source = source.replace(old_archive_button,new_delete_button,1)
elif new_delete_button not in source:
    # The source may already have a different delete label or callback signature.
    callback_at = source.find("remove(r.id")
    if callback_at < 0:
        raise SystemExit("Could not locate any row delete callback; refusing to publish.")
    button_start = source.rfind("<button", 0, callback_at)
    button_end = source.find("</button>}", callback_at)
    expression_start = source.rfind("{", 0, button_start)
    if min(button_start, button_end, expression_start) < 0:
        raise SystemExit("Could not safely isolate the row delete control.")
    source = source[:expression_start] + new_delete_button + source[button_end + len("</button>}"):]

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

# Delete students/circles from active lists while preserving linked history.
delete_block = """const remove=async(id:string)=>{
    const table=config.table;
    const isTeacher=profile.role==='teacher';
    if(isTeacher&&table==='students'){
      if(!confirm('حذف الطالب من حلقاتك فقط؟ سيبقى ملفه وسجلاته لدى الإدارة والمعلمين الآخرين.'))return;
      const {data:ownedCircles,error:circleError}=await supabase.from('circles').select('id').eq('teacher_id',profile.id);
      if(circleError){setMsg('تعذر تحديد حلقاتك: '+circleError.message);return;}
      const circleIds=(ownedCircles||[]).map((circle:any)=>circle.id);
      if(!circleIds.length){setMsg('لا توجد حلقات مسندة إليك.');return;}
      const {error}=await supabase.from('circle_enrollments').delete().eq('student_id',id).in('circle_id',circleIds);
      if(error){setMsg('تعذر حذف الطالب من الحلقة: '+error.message);return;}
      setRows(rows=>rows.filter(row=>row.id!==id));
      setMsg('تم حذف الطالب من قوائم حلقاتك، مع الاحتفاظ بملفه وسجلاته التاريخية.');
      return;
    }
    const teacherActivity=isTeacher&&['attendance','memorization','evaluations'].includes(tab);
    if(!(canManage||teacherActivity)){setMsg('ليست لديك صلاحية حذف هذا السجل.');return;}
    if(!confirm('هل تريد حذف هذا السجل نهائياً من قاعدة البيانات؟'))return;
    const {error}=await supabase.from(table).delete().eq('id',id);
    if(error){setMsg('تعذر الحذف: '+error.message+' إذا كان السجل مرتبطاً بتاريخ دراسي فلن يُحذف حفاظاً على سلامة البيانات.');return;}
    setRows(rows=>rows.filter(row=>row.id!==id));
    setMsg('تم حذف السجل نهائياً من قاعدة البيانات.');
  };"""
remove_re = r"const remove=async\(id:string(?:,archived=false)?\)=>\{[\s\S]*?\n\s*\};"
m = re.search(remove_re,source)
if m:
    source = source[:m.start()] + delete_block + source[m.end():]
elif "const remove=async(id:string)=>{" not in source:
    raise SystemExit("Could not locate remove handler; refusing a partial patch.")

replace_once("columns:[['name','اسم الحلقة'],['location','الموقع'],['capacity','السعة']]",
             "columns:[['name','اسم الحلقة'],['location','الموقع'],['capacity','السعة'],['status','الحالة']]",
             "circle archive status column","columns:[['name','اسم الحلقة'],['location','الموقع'],['capacity','السعة'],['status','الحالة']]")

# A new memorization entry may also create a distinct revision entry for the same session.
replace_once("notification_audience:'all',attendance_status:",
             "notification_audience:'all',also_revision:'false',attendance_status:",
             "same-session memorization form default","notification_audience:'all',also_revision:false")
revision_snippet = "    const additionalRevision=tab==='memorization'&&!editingId&&form.record_type==='new'&&(form.also_revision===true||form.also_revision==='true')?{...payload,id:crypto.randomUUID(),client_record_id:crypto.randomUUID(),record_type:'revision'}:null;"
source_lines = [line for line in source.splitlines() if "const additionalRevision=" not in line]
client_id_index = next((i for i,line in enumerate(source_lines) if "payload.client_record_id=crypto.randomUUID();" in line), -1)
if client_id_index < 0:
    raise SystemExit("Could not locate client record id creation for dual memorization.")
source_lines.insert(client_id_index + 1, revision_snippet)
source = "\n".join(source_lines) + "\n"
replace_once("onChange={e=>update('also_revision',e.target.checked)}",
             "onChange={e=>update('also_revision',e.target.checked?'true':'false')}",
             "memorization checkbox string value",
             "onChange={e=>update('also_revision',e.target.checked?'true':'false')}")
replace_once("checked={!!form.also_revision}",
             "checked={form.also_revision===true||form.also_revision==='true'}",
             "memorization checkbox boolean display",
             "checked={form.also_revision===true||form.also_revision==='true'}")
replace_once("const {error}=await supabase.from(config.table).insert(payload);",
             "const {error}=await supabase.from(config.table).insert(additionalRevision?[payload,additionalRevision]:payload);",
             "dual memorization insert","insert(additionalRevision?[payload,additionalRevision]:payload)")
source = source.replace(
    "await enqueueWrite({ownerId:profile.id,table:config.table,payload});",
    "await enqueueWrite({ownerId:profile.id,table:config.table,payload});if(additionalRevision)await enqueueWrite({ownerId:profile.id,table:config.table,payload:additionalRevision});"
)
replace_once("</option></select></label><label>اسم السورة<input required value={form.surah_name}",
             "</option></select></label>{form.record_type==='new'&&<label className=\"wide\"><input type=\"checkbox\" checked={form.also_revision===true||form.also_revision==='true'} onChange={e=>update('also_revision',e.target.checked?'true':'false')}/> تسجيل مراجعة أيضاً في الجلسة نفسها</label>}<label>اسم السورة<input required value={form.surah_name}",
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



# Notification targeting, priority, channel selection, delivery tracking and read receipts.
if "const [profilesList,setProfilesList]" not in source:
    teacher_state_marker = "const [teachers,setTeachers]=useState<any[]>([]);"
    if teacher_state_marker not in source:
        raise SystemExit("Could not locate teacher state for notification recipients.")
    source = source.replace(teacher_state_marker, teacher_state_marker + "\n const [profilesList,setProfilesList]=useState<any[]>([]);\n const [deliveryRows,setDeliveryRows]=useState<any[]>([]);", 1)

if "notification_recipient:" not in source:
    source = source.replace("notification_audience:'all'",
        "notification_audience:'all',notification_recipient:'',notification_priority:'normal',notification_channel:'in_app'", 1)

profile_effect = " useEffect(()=>{if(tab==='notifications'&&canManage){supabase.from('profiles').select('id,full_name,role,phone,whatsapp_opt_in').eq('status','active').order('full_name').then(({data})=>setProfilesList(data||[]));}},[tab,canManage]);"
if profile_effect not in source:
    manage_marker = " const canManage=['admin','supervisor'].includes(profile.role);"
    if manage_marker not in source:
        raise SystemExit("Could not locate manager permission for notification recipients.")
    source = source.replace(manage_marker, manage_marker + "\n" + profile_effect, 1)

delivery_effect = " useEffect(()=>{if(tab==='notifications'&&canManage){supabase.from('notification_deliveries').select('id,recipient_phone,status,channel,last_error,created_at').order('created_at',{ascending:false}).limit(30).then(({data})=>setDeliveryRows(data||[]));}},[tab,canManage]);"
if delivery_effect not in source:
    manage_marker = " const canManage=['admin','supervisor'].includes(profile.role);"
    source = source.replace(manage_marker, manage_marker + "\n" + delivery_effect, 1)

replace_once("let audienceQuery:any=supabase.from('profiles').select('id').eq('status','active');",
             "let audienceQuery:any=supabase.from('profiles').select('id,phone,whatsapp_opt_in').eq('status','active');",
             "notification recipient phone and consent fields",
             "select('id,phone,whatsapp_opt_in').eq('status','active')")

replace_once("if(form.notification_audience==='teachers')audienceQuery=audienceQuery.eq('role','teacher');",
             "if(form.notification_audience==='teachers')audienceQuery=audienceQuery.eq('role','teacher');\n      if(form.notification_audience==='specific'){if(!form.notification_recipient)throw new Error('اختر الحساب المستهدف.');audienceQuery=audienceQuery.eq('id',form.notification_recipient);}",
             "specific notification recipient filter",
             "notification_audience==='specific'")

old_notification_map = "const notifications=recipients.map((r: {id: string})=>({recipient_id:r.id,title,body,category:'general'}));"
new_notification_map = "const notifications=recipients.map((r: {id:string;phone:string|null;whatsapp_opt_in:boolean})=>({id:crypto.randomUUID(),recipient_id:r.id,title,body,category:form.notification_audience==='specific'?'specific':'general',priority:form.notification_priority,channel:form.notification_channel}));"
replace_once(old_notification_map,new_notification_map,"notification metadata payload","priority:form.notification_priority")

notification_insert_marker = "supabase.from('notifications').insert(notifications)"
if "notification_deliveries').insert(deliveries)" not in source:
    notification_insert_index = source.find(notification_insert_marker)
    if notification_insert_index < 0:
        raise SystemExit("Could not locate notification insert for delivery queue.")
    check_index = source.find("if(error)throw error;", notification_insert_index)
    if check_index < 0:
        raise SystemExit("Could not locate notification insert error check.")
    queue_block = """if(error)throw error;
      let queuedWhatsApp=0;
      if(form.notification_channel==='whatsapp'||form.notification_channel==='both'){
        const deliveries=notifications.map((notification:any)=>{
          const recipient=recipients.find((r:any)=>r.id===notification.recipient_id);
          const eligible=!!recipient?.phone&&!!recipient?.whatsapp_opt_in;
          if(eligible)queuedWhatsApp++;
          return {notification_id:notification.id,recipient_id:notification.recipient_id,channel:'whatsapp',recipient_phone:recipient?.phone||null,status:eligible?'queued':'skipped',last_error:eligible?null:!recipient?.phone?'لا يوجد رقم هاتف مسجل':'لم يوافق المستلم على رسائل واتساب'};
        });
        const {error:deliveryError}=await supabase.from('notification_deliveries').insert(deliveries);
        if(deliveryError)throw deliveryError;
      }"""
    source = source[:check_index] + queue_block + source[check_index + len("if(error)throw error;"):]


old_notification_message = "setMsg(" + chr(96) + "تم نشر التنبيه إلى " + chr(36) + "{notifications.length} حساباً." + chr(96) + ");"
new_notification_message = "setMsg('تم نشر التنبيه إلى '+notifications.length+' حساباً.'+(form.notification_channel==='in_app'?'':queuedWhatsApp?' وأضيفت '+queuedWhatsApp+' رسالة واتساب إلى قائمة الانتظار؛ لم تُرسل بعد.':' ولم توجد أرقام مؤهلة وموافقات واتساب للإرسال.'));"
replace_once(old_notification_message,new_notification_message,"notification send result","queuedWhatsApp+' رسالة واتساب إلى قائمة الانتظار")

replace_once("<option value=\"teachers\">المعلمون فقط</option></select></label></>}",
             "<option value=\"teachers\">المعلمون فقط</option><option value=\"specific\">حساب محدد</option></select></label>{form.notification_audience==='specific'&&<label>الحساب المستهدف<select required value={form.notification_recipient} onChange={e=>update('notification_recipient',e.target.value)}><option value=\"\">اختر الحساب</option>{profilesList.map(p=><option key={p.id} value={p.id}>{p.full_name} — {p.role}</option>)}</select></label>}<label>الأهمية<select value={form.notification_priority} onChange={e=>update('notification_priority',e.target.value)}><option value=\"normal\">عادية</option><option value=\"high\">مهمة</option><option value=\"urgent\">عاجلة</option></select></label><label>قناة الإرسال<select value={form.notification_channel} onChange={e=>update('notification_channel',e.target.value)}><option value=\"in_app\">داخل النظام</option><option value=\"both\">داخل النظام + واتساب</option><option value=\"whatsapp\">واتساب</option></select></label></>}",
             "notification audience, priority and channel controls",
             "notification_priority")

mark_read = """const markNotificationRead=async(id:string)=>{
    const readAt=new Date().toISOString();
    const {error}=await supabase.from('notifications').update({read_at:readAt}).eq('id',id);
    if(error)setMsg('تعذر تسجيل القراءة: '+error.message);
    else{setRows(rows=>rows.map(r=>r.id===id?{...r,read_at:readAt}:r));setMsg('تم تسجيل قراءة التنبيه.');}
  };"""
if "const markNotificationRead=async(id:string)=>{" not in source:
    remove_marker = "const remove=async(id:string,archived=false)=>{"
    if remove_marker not in source:
        raise SystemExit("Could not locate action handlers for notification read tracking.")
    source = source.replace(remove_marker, mark_read + "\n  " + remove_marker, 1)

replace_once("{canEdit&&tab!=='notifications'&&<th>إجراءات</th>}",
             "{(canEdit&&tab!=='notifications'||tab==='notifications')&&<th>حالة القراءة</th>}",
             "notification read column header",
             "tab==='notifications')&&<th>حالة القراءة</th>")

replace_once("</td>}</tr>):<tr><td colSpan={config.columns.length+1}",
             "</td>}{tab==='notifications'&&<td>{r.read_at?<span className=\"pill success\">مقروء</span>:<button className=\"soft-button\" type=\"button\" onClick={()=>markNotificationRead(r.id)}>تحديد كمقروء</button>}</td>}</tr>):<tr><td colSpan={config.columns.length+1}",
             "recipient mark notification read control",
             "markNotificationRead(r.id)")

delivery_panel = """{tab==='notifications'&&canManage&&<div className="panel"><h3>متابعة رسائل واتساب</h3>{deliveryRows.length?<div className="table-wrap"><table><thead><tr><th>الرقم</th><th>الحالة</th><th>ملاحظات</th></tr></thead><tbody>{deliveryRows.map(d=><tr key={d.id}><td>{d.recipient_phone||'—'}</td><td>{d.status==='queued'?'في الانتظار':d.status==='skipped'?'غير مؤهل':d.status==='sent'?'أُرسل':d.status==='delivered'?'تم التسليم':d.status==='read'?'مقروء':'فشل'}</td><td>{d.last_error||'—'}</td></tr>)}</tbody></table></div>:<p>لا توجد سجلات إرسال حتى الآن.</p>}</div>}"""
if "متابعة رسائل واتساب" not in source:
    table_marker = '<div className="panel table-panel">'
    if table_marker not in source:
        raise SystemExit("Could not locate table panel to show delivery results.")
    source = source.replace(table_marker, delivery_panel + "\n  " + table_marker, 1)

target.write_text(source,encoding="utf-8")
vite_env = target.parent / "vite-env.d.ts"
vite_env.write_text('/// <reference types="vite/client" />\n',encoding="utf-8")

updated = target.read_text(encoding="utf-8")
assert "const teacherScope=profile.role==='teacher'&&['students','circles','attendance','memorization','evaluations'].includes(tab);" in updated
assert "circle_enrollments').insert" in updated
assert "const remove=async(id:string)=>{" in updated
assert "const additionalRevision=" in updated
assert "insert(additionalRevision?[payload,additionalRevision]:payload)" in updated
assert "circle_enrollments').delete()" in updated
assert "from(table).delete().eq('id',id)" in updated
assert "payload?.error||payload?.message" in updated
assert vite_env.exists()
print("Verified: teacher enrollment removal, scoped activity deletion, dual memorization, and login diagnostics.")
