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


# Final repair pass: earlier patch releases could duplicate injected fragments.
teacher_effect = " useEffect(()=>{if(tab==='circles'&&['admin','supervisor'].includes(profile.role)){supabase.from('profiles').select('id,full_name').eq('role','teacher').eq('status','active').order('full_name').then(({data})=>setTeachers(data||[]));}},[tab,profile.role]);"
lines = source.splitlines()
seen_teacher_effect = False
clean_lines = []
for line in lines:
    if line == teacher_effect:
        if seen_teacher_effect:
            continue
        seen_teacher_effect = True
    clean_lines.append(line)
source = "\n".join(clean_lines) + "\n"

specific_filter = "if(form.notification_audience==='specific'){if(!form.notification_recipient)throw new Error('اختر الحساب المستهدف.');audienceQuery=audienceQuery.eq('id',form.notification_recipient);}"
source = re.sub(r"(?:\s*" + re.escape(specific_filter) + r"){2,}", specific_filter, source)
extra_revision_queue = "if(additionalRevision)await enqueueWrite({ownerId:profile.id,table:config.table,payload:additionalRevision});"
source = re.sub(r"(?:\s*" + re.escape(extra_revision_queue) + r"){2,}", extra_revision_queue, source)
teacher_config = "teachers:{table:'profiles',title:'معلمو الحلقات',desc:'قائمة جميع المعلمين والحلقات والطلاب المسندين إليهم',columns:[['full_name','اسم المعلم'],['phone','الهاتف'],['circle_names','الحلقات المسندة'],['student_count','عدد الطلاب'],['status','الحالة']],add:false},"
while teacher_config + teacher_config in source:
    source = source.replace(teacher_config + teacher_config, teacher_config)
read_cell = "{tab==='notifications'&&<td>{r.read_at?<span className=\"pill success\">مقروء</span>:<button className=\"soft-button\" type=\"button\" onClick={()=>markNotificationRead(r.id)}>تحديد كمقروء</button>}</td>}"
source = re.sub(re.escape(read_cell) + r"(?:\s*" + re.escape(read_cell) + r")+", read_cell, source)
teacher_enrollment_queue = "if(teacherEnrollmentPayload)await enqueueWrite({ownerId:profile.id,table:'circle_enrollments',payload:teacherEnrollmentPayload});"
source = re.sub(r"(?:\s*" + re.escape(teacher_enrollment_queue) + r"){2,}", teacher_enrollment_queue, source)
# Remove duplicate generated declarations left by previous patch attempts.
clean_lines = []
seen_enrollment_payload = False
for line in source.splitlines():
    if line.strip().startswith("const teacherEnrollmentPayload="):
        if seen_enrollment_payload:
            continue
        seen_enrollment_payload = True
    clean_lines.append(line)
source = "\n".join(clean_lines) + "\n"

def ensure_replace(old, new, label):
    global source
    if new in source:
        return
    if old in source:
        source = source.replace(old, new, 1)
    else:
        raise SystemExit("Could not apply required UI repair: " + label)

ensure_replace(
    "type Tab = 'overview'|'students'|'circles'|'attendance'|'memorization'|'evaluations'|'notifications';",
    "type Tab = 'overview'|'students'|'circles'|'teachers'|'attendance'|'memorization'|'evaluations'|'reports'|'notifications';",
    "tab type"
)
ensure_replace(
    "const tabNames:Record<Tab,string>={overview:'الرئيسية',students:'الطلاب',circles:'الحلقات',attendance:'الحضور والغياب',memorization:'الحفظ والمراجعة',evaluations:'التقييمات',notifications:'التنبيهات'};",
    "const tabNames:Record<Tab,string>={overview:'الرئيسية',students:'الطلاب',circles:'الحلقات',teachers:'معلمو الحلقات',attendance:'الحضور والغياب',memorization:'الحفظ والمراجعة',evaluations:'التقييمات',reports:'التقارير الشهرية',notifications:'التنبيهات'};",
    "tab names"
)
ensure_replace(
    "['overview','students','circles','attendance','memorization','evaluations','notifications'].includes(v)",
    "['overview','students','circles','teachers','attendance','memorization','evaluations','reports','notifications'].includes(v)",
    "history tabs"
)
ensure_replace(
    "(['overview','students','circles','attendance','memorization','evaluations','notifications'] as Tab[])",
    "(['overview','students','circles','teachers','attendance','memorization','evaluations','reports','notifications'] as Tab[])",
    "navigation tabs"
)
ensure_replace(
    "function allowed(role:Profile['role'],tab:Tab){if(role==='guardian')return ['overview','attendance','memorization','evaluations','notifications'].includes(tab);if(role==='teacher')return tab!=='notifications';return true}",
    "function allowed(role:Profile['role'],tab:Tab){if(tab==='teachers')return role==='admin'||role==='supervisor';if(role==='guardian')return ['overview','attendance','memorization','evaluations','reports','notifications'].includes(tab);if(role==='teacher')return !['notifications','teachers'].includes(tab);return true}",
    "role navigation permissions"
)
ensure_replace(
    "students:{table:'students',title:'إدارة الطلاب',desc:'بيانات الطلاب المسجلين في الحلقات',columns:[['full_name','اسم الطالب'],['phone','رقم الهاتف'],['status','الحالة']],add:true}",
    "students:{table:'students',title:'إدارة الطلاب',desc:'الملف الكامل للطلاب المسجلين في الحلقات',columns:[['full_name','اسم الطالب'],['birth_date','تاريخ الميلاد'],['phone','رقم الهاتف'],['address','العنوان'],['notes','ملاحظات'],['status','الحالة']],add:true}",
    "full student record columns"
)
ensure_replace(
    "circles:{table:'circles',title:'إدارة الحلقات',desc:'الحلقات القرآنية والمعلمون والمواقع',columns:[['name','اسم الحلقة'],['location','الموقع'],['capacity','السعة'],['status','الحالة']],add:true}",
    "circles:{table:'circles',title:'إدارة الحلقات',desc:'الحلقات القرآنية والمعلمون والمواقع',columns:[['name','اسم الحلقة'],['location','الموقع'],['capacity','السعة'],['status','الحالة']],add:true},teachers:{table:'profiles',title:'معلمو الحلقات',desc:'قائمة جميع المعلمين والحلقات والطلاب المسندين إليهم',columns:[['full_name','اسم المعلم'],['phone','الهاتف'],['circle_names','الحلقات المسندة'],['student_count','عدد الطلاب'],['status','الحالة']],add:false}",
    "teacher directory page"
)
ensure_replace(
    "evaluations:{table:'evaluations',title:'تقييمات الطلاب',desc:'مستويات الحفظ والمراجعة والسلوك',columns:[['evaluation_date','التاريخ'],['memorization_score','الحفظ'],['revision_score','المراجعة'],['conduct_score','السلوك']],add:true},notifications:",
    "evaluations:{table:'evaluations',title:'تقييمات الطلاب',desc:'مستويات الحفظ والمراجعة والسلوك',columns:[['evaluation_date','التاريخ'],['memorization_score','الحفظ'],['revision_score','المراجعة'],['conduct_score','السلوك']],add:true},reports:{table:'monthly_guardian_reports',title:'التقارير الشهرية',desc:'تقارير متابعة الطلاب الشهرية',columns:[['report_month','الشهر'],['summary','ملخص التقرير']],add:false},notifications:",
    "monthly reports page"
)
ensure_replace(
    "const {data,error}=await supabase.from(config.table).select('*').order(order,{ascending:false}).limit(200);",
    "let query:any=supabase.from(config.table).select('*');if(tab==='teachers')query=query.eq('role','teacher');const {data,error}=await query.order(order,{ascending:false}).limit(200);",
    "teacher query filter"
)
ensure_replace(
    "let baseRows=data||[];",
    """let baseRows=data||[];
   if(tab==='teachers'){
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
   }""",
    "teacher directory joins"
)
ensure_replace(
    "const canEdit=canManage||teacherScope;",
    "const canEdit=(canManage||teacherScope)&&tab!=='teachers'&&tab!=='reports';",
    "readonly directory and reports"
)
ensure_replace(
    "tab==='circles'||tab==='students'?'created_at':tab==='attendance'?'attendance_date'",
    "tab==='circles'||tab==='students'||tab==='teachers'?'created_at':tab==='reports'?'report_month':tab==='attendance'?'attendance_date'",
    "directory and report ordering"
)
ensure_replace(
    ":k.endsWith('_date')||k==='created_at'?r[k]?new Date(r[k]).toLocaleDateString('ar'): '—':r[k]??'—'",
    ":k==='summary'?'الحضور '+(r[k]?.present??0)+'/'+(r[k]?.attendance_total??0)+' • الحفظ '+(r[k]?.new_memorization_pages??0)+' صفحة • المراجعة '+(r[k]?.revision_pages??0)+' صفحة • متوسط الحفظ '+(r[k]?.memorization_average??'—'):k.endsWith('_date')||k==='created_at'?r[k]?new Date(r[k]).toLocaleDateString('ar'): '—':r[k]??'—'",
    "report summary display"
)
ensure_replace("full_name:'',phone:'',address:'',name:", "full_name:'',birth_date:'',phone:'',address:'',student_notes:'',name:", "student form defaults")
ensure_replace(
    "if(tab==='students')payload={full_name:form.full_name.trim(),phone:form.phone||null,address:form.address||null};",
    "if(tab==='students')payload={full_name:form.full_name.trim(),birth_date:form.birth_date||null,phone:form.phone||null,address:form.address||null,notes:form.student_notes||null};",
    "student form payload"
)
ensure_replace(
    "<label>اسم الطالب<input required value={form.full_name} onChange={e=>update('full_name',e.target.value)}/></label><label>رقم الهاتف",
    "<label>اسم الطالب<input required value={form.full_name} onChange={e=>update('full_name',e.target.value)}/></label><label>تاريخ الميلاد<input type=\"date\" value={form.birth_date} onChange={e=>update('birth_date',e.target.value)}/></label><label>رقم الهاتف",
    "student birth date input"
)
ensure_replace(
    "<label>العنوان<input value={form.address} onChange={e=>update('address',e.target.value)}/></label>{profile.role==='teacher'",
    "<label>العنوان<input value={form.address} onChange={e=>update('address',e.target.value)}/></label><label className=\"wide\">ملاحظات الطالب<textarea value={form.student_notes} onChange={e=>update('student_notes',e.target.value)}/></label>{profile.role==='teacher'",
    "student notes input"
)
ensure_replace(
    "full_name:r.full_name||'',phone:r.phone||'',address:r.address||'',name:",
    "full_name:r.full_name||'',birth_date:r.birth_date||'',phone:r.phone||'',address:r.address||'',student_notes:r.notes||'',name:",
    "student edit defaults"
)
ensure_replace(
    "const additionalRevision=tab==='memorization'&&!editingId&&form.record_type==='new'&&(form.also_revision===true||form.also_revision==='true')?{...payload,id:crypto.randomUUID(),client_record_id:crypto.randomUUID(),record_type:'revision'}:null;",
    """const additionalRevision=tab==='memorization'&&!editingId&&form.record_type==='new'&&(form.also_revision===true||form.also_revision==='true')?{...payload,id:crypto.randomUUID(),client_record_id:crypto.randomUUID(),record_type:'revision'}:null;
   const teacherEnrollmentPayload=tab==='students'&&profile.role==='teacher'&&!editingId?(()=>{if(!form.circle_id)throw new Error('اختر الحلقة التي سيلتحق بها الطالب.');return {id:crypto.randomUUID(),circle_id:form.circle_id,student_id:payload.id,started_on:new Date().toISOString().slice(0,10),status:'active'};})():null;""",
    "teacher offline enrollment payload"
)
ensure_replace(
    "const canQueueOffline=['students','circles','attendance','memorization_records','evaluations'].includes(config.table)&&!(tab==='students'&&profile.role==='teacher');",
    "const canQueueOffline=['students','circles','attendance','memorization_records','evaluations'].includes(config.table);",
    "teacher student offline queue"
)
base_enqueue = "await enqueueWrite({ownerId:profile.id,table:config.table,payload});"
source = source.replace(teacher_enrollment_queue, "").replace(extra_revision_queue, "")
source = source.replace(base_enqueue, base_enqueue + teacher_enrollment_queue + extra_revision_queue)
ensure_replace(
    "await supabase.from('circle_enrollments').insert({id:crypto.randomUUID(),circle_id:form.circle_id,student_id:payload.id,started_on:new Date().toISOString().slice(0,10),status:'active'});",
    "await supabase.from('circle_enrollments').insert(teacherEnrollmentPayload);",
    "teacher enrollment online insert"
)
ensure_replace(
    "const {error:enrollmentError}=await supabase.from('circle_enrollments').insert(teacherEnrollmentPayload);",
    "if(!teacherEnrollmentPayload)throw new Error('بيانات إلحاق الطالب بالحلقة غير مكتملة.');const {error:enrollmentError}=await supabase.from('circle_enrollments').insert(teacherEnrollmentPayload);",
    "narrow teacher enrollment payload"
)
ensure_replace(
    "{(canEdit&&tab!=='notifications'||tab==='notifications')&&<th>حالة القراءة</th>}",
    "{canEdit&&tab!=='notifications'&&<th>إجراءات</th>}{tab==='notifications'&&<th>حالة القراءة</th>}",
    "table action headers"
)

offline_file = target.parent / "offlineQueue.ts"
offline = offline_file.read_text(encoding="utf-8")
offline_lines = []
seen_keys_decl = False
for line in offline.splitlines():
    if line.strip() == "const KEYS = 'encryption-keys';":
        if seen_keys_decl:
            continue
        seen_keys_decl = True
    offline_lines.append(line)
offline = "\n".join(offline_lines) + "\n"
offline = offline.replace("'students' | 'circles' | 'attendance' | 'memorization_records' | 'evaluations';",
                          "'students' | 'circles' | 'circle_enrollments' | 'attendance' | 'memorization_records' | 'evaluations';")
if "const KEYS =" not in offline:
    offline = offline.replace("const DB_NAME = 'halaqat-offline-v1';\nconst STORE = 'pending-writes';\nconst SNAPSHOTS = 'snapshots';",
                              """const DB_NAME = 'halaqat-offline-v1';
const STORE = 'pending-writes';
const SNAPSHOTS = 'snapshots';
const KEYS = 'encryption-keys';""")
offline = offline.replace("const request = indexedDB.open(DB_NAME, 2);", "const request = indexedDB.open(DB_NAME, 3);")
offline = offline.replace("if (!db.objectStoreNames.contains(SNAPSHOTS)) db.createObjectStore(SNAPSHOTS, { keyPath: 'key' });",
                          "if (!db.objectStoreNames.contains(SNAPSHOTS)) db.createObjectStore(SNAPSHOTS, { keyPath: 'key' });\n      if (!db.objectStoreNames.contains(KEYS)) db.createObjectStore(KEYS, { keyPath: 'id' });")
if "async function getDeviceKey" not in offline:
    anchor = "export async function enqueueWrite("
    helpers = """async function getDeviceKey(db: IDBDatabase): Promise<CryptoKey> {
  const generated = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  return new Promise((resolve, reject) => {
    const tx = db.transaction(KEYS, 'readwrite');
    const store = tx.objectStore(KEYS);
    const req = store.get('device-key');
    let result: CryptoKey | null = null;
    req.onsuccess = () => {
      if (req.result?.key) result = req.result.key as CryptoKey;
      else { result = generated; store.put({ id: 'device-key', key: generated }); }
    };
    tx.oncomplete = () => result ? resolve(result) : reject(new Error('تعذر تهيئة مفتاح التشفير المحلي.'));
    tx.onerror = () => reject(tx.error);
  });
}
async function encryptLocal(db: IDBDatabase, value: unknown) {
  const key = await getDeviceKey(db);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const bytes = new TextEncoder().encode(JSON.stringify(value));
  const encrypted = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, bytes);
  return { iv: Array.from(iv), data: Array.from(new Uint8Array(encrypted)), encrypted: true };
}
async function decryptLocal<T>(db: IDBDatabase, value: any): Promise<T> {
  if (!value?.encrypted) return value as T;
  const key = await getDeviceKey(db);
  const clear = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: new Uint8Array(value.iv) }, key, new Uint8Array(value.data));
  return JSON.parse(new TextDecoder().decode(clear)) as T;
}

"""
    if anchor not in offline: raise SystemExit("Could not locate offline queue insertion point.")
    offline = offline.replace(anchor, helpers + anchor, 1)
offline = offline.replace(
"""  const row: PendingWrite = {
    ...item,
    id: crypto.randomUUID(),
    createdAt: new Date().toISOString(),
    attempts: 0,
  };
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(STORE, 'readwrite');
    tx.objectStore(STORE).add(row);""",
"""  const row: PendingWrite = { ...item, id: crypto.randomUUID(), createdAt: new Date().toISOString(), attempts: 0 };
  const encryptedPayload = await encryptLocal(db, row.payload);
  const stored = { id: row.id, ownerId: row.ownerId, table: row.table, payload: encryptedPayload, createdAt: row.createdAt, attempts: 0 };
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(STORE, 'readwrite');
    tx.objectStore(STORE).add(stored);""")
offline = offline.replace(
"""  db.close();
  return rows.sort((a, b) => a.createdAt.localeCompare(b.createdAt));
}""",
"""  const decoded: PendingWrite[] = [];
  for (const row of rows as any[]) decoded.push({ ...row, payload: await decryptLocal<Record<string, unknown>>(db, row.payload) });
  db.close();
  return decoded.sort((a, b) => a.createdAt.localeCompare(b.createdAt));
}""",1)
offline = offline.replace(
"""    tx.objectStore(STORE).put({ ...row, attempts: row.attempts + 1, lastError: error });""",
"""    const encryptedPayload = await encryptLocal(db, row.payload);
    tx.objectStore(STORE).put({ id: row.id, ownerId: row.ownerId, table: row.table, payload: encryptedPayload, createdAt: row.createdAt, attempts: row.attempts + 1, lastError: error });""")
offline = offline.replace(
"""    const tx = db.transaction(SNAPSHOTS, 'readwrite');
    tx.objectStore(SNAPSHOTS).put({ key, value, savedAt: new Date().toISOString() });""",
"""    const tx = db.transaction(SNAPSHOTS, 'readwrite');
    const encryptedValue = await encryptLocal(db, value);
    tx.objectStore(SNAPSHOTS).put({ key, value: encryptedValue, savedAt: new Date().toISOString() });""")
offline = offline.replace(
"""  db.close();
  return row?.value ?? null;
}""",
"""  const value = row?.value == null ? null : await decryptLocal<T>(db, row.value);
  db.close();
  return value;
}""",1)
offline_file.write_text(offline,encoding="utf-8")

offline = offline_file.read_text(encoding="utf-8")
offline = re.sub(r"async function markFailed\(row: PendingWrite, error: string\) \{[\s\S]*?\n\}",
"""async function markFailed(row: PendingWrite, error: string) {
  const db = await openDb();
  const encryptedPayload = await encryptLocal(db, row.payload);
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(STORE, 'readwrite');
    tx.objectStore(STORE).put({ id: row.id, ownerId: row.ownerId, table: row.table, payload: encryptedPayload, createdAt: row.createdAt, attempts: row.attempts + 1, lastError: error });
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });
  db.close();
}""", offline, count=1)
offline = re.sub(r"export async function saveSnapshot\(key: string, value: unknown\) \{[\s\S]*?\n\}",
"""export async function saveSnapshot(key: string, value: unknown) {
  const db = await openDb();
  const encryptedValue = await encryptLocal(db, value);
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(SNAPSHOTS, 'readwrite');
    tx.objectStore(SNAPSHOTS).put({ key, value: encryptedValue, savedAt: new Date().toISOString() });
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });
  db.close();
}""", offline, count=1)
offline_file.write_text(offline,encoding="utf-8")


target.write_text(source,encoding="utf-8")
vite_env = target.parent / "vite-env.d.ts"
vite_env.write_text('/// <reference types="vite/client" />\n',encoding="utf-8")
updated = target.read_text(encoding="utf-8")
assert updated.count(teacher_effect) == 1
assert updated.count(read_cell) == 1
assert "teachers:{table:'profiles'" in updated
assert "reports:{table:'monthly_guardian_reports'" in updated
assert "teacherEnrollmentPayload" in updated
off = offline_file.read_text(encoding="utf-8")
assert "circle_enrollments" in off and "async function encryptLocal" in off
print("Verified: deduplicated UI, teacher directory, full student records, monthly reports, offline enrollment, and AES-GCM local storage.")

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
