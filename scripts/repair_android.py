from pathlib import Path
import sys
from PIL import Image, ImageDraw
APP='حلقات مسجد أبي بكر الصديق'
URL='https://fqwrdncemfgyihelmaag.supabase.co'
KEY='sb_publishable_4MpZv97to5tApfar2dqkcg_W_c1evim'
def source(root):
 (root/'vite.config.ts').write_text("import { defineConfig } from 'vite';\nimport react from '@vitejs/plugin-react';\nexport default defineConfig({ base: './', plugins: [react()] });\n")
 (root/'capacitor.config.ts').write_text("import type { CapacitorConfig } from '@capacitor/cli';\nconst config: CapacitorConfig = { appId: 'com.halaqat.abubakr', appName: 'حلقات مسجد أبي بكر الصديق', webDir: 'dist', server: { androidScheme: 'https' } };\nexport default config;\n")
 (root/'src/supabase.ts').write_text("import { createClient } from '@supabase/supabase-js';\nconst url = (import.meta.env.VITE_SUPABASE_URL as string) || '"+URL+"';\nconst key = (import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY as string) || '"+KEY+"';\nexport const supabase = createClient(url, key, { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true } });\n")
 p=root/'src/main.tsx'; s=p.read_text()
 if "import { Capacitor } from '@capacitor/core';" not in s: s=s.replace("import App from './App';","import App from './App';\nimport { Capacitor } from '@capacitor/core';")
 s=s.replace("if ('serviceWorker' in navigator) window.addEventListener('load', () => {","if (!Capacitor.isNativePlatform() && 'serviceWorker' in navigator) window.addEventListener('load', () => {"); p.write_text(s)
 p=root/'index.html'; s=p.read_text().replace('<title>نظام حلقات أبي بكر الصديق</title>','<title>'+APP+'</title>').replace('نظام حلقات مسجد أبي بكر الصديق</h1>',APP+'</h1>').replace('إذا بقيت هذه الشاشة، فهذا يعني أن ملفات التشغيل لم تُحمّل. لا تفتح index.html مباشرة؛ شغّل النظام عبر start-windows.bat أو ارفع مجلد المشروع إلى استضافة تدعم Vite.','يرجى الانتظار قليلًا حتى تكتمل تهيئة النظام.'); p.write_text(s)
 p=root/'public/manifest.webmanifest'; p.write_text(p.read_text().replace('"name": "نظام حلقات مسجد أبي بكر الصديق"','"name": "'+APP+'"'))
 n=1024; im=Image.new('RGB',(n,n),(5,74,54)); d=ImageDraw.Draw(im)
 d.rounded_rectangle((20,20,1004,1004),radius=190,outline=(230,190,91),width=26)
 d.arc((170,100,854,790),180,360,fill=(235,199,111),width=34); d.line((170,445,170,790),fill=(235,199,111),width=28); d.line((854,445,854,790),fill=(235,199,111),width=28)
 d.rectangle((720,300,790,680),fill=(246,239,213),outline=(190,151,63),width=8); d.polygon([(710,300),(755,225),(800,300)],fill=(20,130,85),outline=(227,187,84)); d.ellipse((744,190,766,212),fill=(238,198,92))
 d.rectangle((270,575,735,735),fill=(243,235,207),outline=(207,168,81),width=8); d.pieslice((270,350,735,760),180,360,fill=(12,139,86),outline=(225,185,78),width=12); d.rectangle((270,555,735,590),fill=(10,104,66))
 for x in (320,405,490,575,660): d.rectangle((x,630,x+42,735),fill=(8,76,55))
 d.polygon([(260,810),(500,730),(760,810),(735,850),(500,790),(285,850)],fill=(111,61,28),outline=(230,185,78))
 d.polygon([(180,690),(490,750),(490,900),(205,825)],fill=(255,249,225),outline=(207,167,75),width=10); d.polygon([(510,750),(844,690),(820,825),(510,900)],fill=(255,249,225),outline=(207,167,75),width=10); d.line((500,750,500,900),fill=(187,142,54),width=12)
 for y in (780,810,840): d.line((245,y,465,y+48),fill=(26,112,75),width=5); d.line((535,y+48,790,y),fill=(26,112,75),width=5)
 d.ellipse((488,275,528,315),fill=(237,197,91)); d.ellipse((501,265,541,305),fill=(5,74,54))
 (root/'resources').mkdir(exist_ok=True); im.save(root/'resources/icon.png',optimize=True)
 im.resize((512,512),Image.Resampling.LANCZOS).save(root/'public/pwa-512.webp','WEBP',quality=92)
 im.resize((192,192),Image.Resampling.LANCZOS).save(root/'public/pwa-192.webp','WEBP',quality=92)
 im.resize((64,64),Image.Resampling.LANCZOS).save(root/'public/favicon.webp','WEBP',quality=90)
def android(path):
 a=Path(path); im=Image.open(a.parent/'resources/icon.png').convert('RGBA'); res=a/'app/src/main/res'
 for density,size in {'mdpi':48,'hdpi':72,'xhdpi':96,'xxhdpi':144,'xxxhdpi':192}.items():
  folder=res/('mipmap-'+density); folder.mkdir(parents=True,exist_ok=True); im.resize((size,size),Image.Resampling.LANCZOS).save(folder/'ic_launcher.png'); im.resize((size,size),Image.Resampling.LANCZOS).save(folder/'ic_launcher_round.png')
  fg=im.resize((int(size*.82),int(size*.82)),Image.Resampling.LANCZOS); canvas=Image.new('RGBA',(size,size),(0,0,0,0)); canvas.alpha_composite(fg,((size-fg.width)//2,(size-fg.height)//2)); canvas.save(folder/'ic_launcher_foreground.png')
 anydpi=res/'mipmap-anydpi-v26'; anydpi.mkdir(parents=True,exist_ok=True)
 xml='<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android"><background android:drawable="@color/ic_launcher_background"/><foreground android:drawable="@mipmap/ic_launcher_foreground"/></adaptive-icon>'
 (anydpi/'ic_launcher.xml').write_text(xml); (anydpi/'ic_launcher_round.xml').write_text(xml)
 values=res/'values'; values.mkdir(exist_ok=True); (values/'ic_launcher_background.xml').write_text('<?xml version="1.0" encoding="utf-8"?><resources><color name="ic_launcher_background">#054A36</color></resources>')
 strings=values/'strings.xml'
 if strings.exists():
  import xml.etree.ElementTree as ET
  tree=ET.parse(strings); root=tree.getroot(); node=root.find("./string[@name='app_name']")
  if node is None: node=ET.SubElement(root,'string',{'name':'app_name'})
  node.text=APP; tree.write(strings,encoding='utf-8',xml_declaration=True)
if __name__=='__main__':
 mode=sys.argv[1]; path=Path(sys.argv[2])
 if mode=='source': source(path)
 elif mode=='android': android(path)
