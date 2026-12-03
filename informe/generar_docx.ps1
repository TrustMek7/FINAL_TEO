$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Security
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$out = Join-Path $PSScriptRoot 'Informe_Ritmia.docx'
if (Test-Path $out) { [IO.File]::Delete($out) }
$fs = [IO.File]::Open($out,[IO.FileMode]::CreateNew)
$zip = [IO.Compression.ZipArchive]::new($fs,[IO.Compression.ZipArchiveMode]::Create)
$utf8 = [Text.UTF8Encoding]::new($false)
function Entry([string]$name,[string]$text) {
  $e=$zip.CreateEntry($name); $s=$e.Open(); $w=[IO.StreamWriter]::new($s,$utf8); $w.Write($text); $w.Dispose(); $s.Dispose()
}
function Esc([string]$s) { [System.Security.SecurityElement]::Escape($s) }
function Para([string]$text,[string]$style='Normal') {
  $e=Esc $text
  [void]$body.Append("<w:p><w:pPr><w:pStyle w:val=`"$style`"/></w:pPr><w:r><w:t xml:space=`"preserve`">$e</w:t></w:r></w:p>")
}
function BreakPage { [void]$body.Append('<w:p><w:r><w:br w:type="page"/></w:r></w:p>') }
function Picture([string]$file,[string]$caption,[int]$idx) {
  $path=Join-Path (Join-Path $root 'evidence') $file
  $img=[System.Drawing.Image]::FromFile($path); $wpx=$img.Width; $hpx=$img.Height; $img.Dispose()
  if($file -eq '10-web-auth.png') { $cx=5700000 } else { $cx=2100000 }
  $cy=[int]($cx*$hpx/$wpx); $rid="rIdImg$idx"; $name="image$idx.png"
  $drawing="<w:p><w:pPr><w:jc w:val=`"center`"/></w:pPr><w:r><w:drawing><wp:inline distT=`"0`" distB=`"0`" distL=`"0`" distR=`"0`"><wp:extent cx=`"$cx`" cy=`"$cy`"/><wp:docPr id=`"$idx`" name=`"$name`"/><wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect=`"1`"/></wp:cNvGraphicFramePr><a:graphic><a:graphicData uri=`"http://schemas.openxmlformats.org/drawingml/2006/picture`"><pic:pic><pic:nvPicPr><pic:cNvPr id=`"$idx`" name=`"$name`"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed=`"$rid`"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x=`"0`" y=`"0`"/><a:ext cx=`"$cx`" cy=`"$cy`"/></a:xfrm><a:prstGeom prst=`"rect`"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>"
  [void]$body.Append($drawing); Para $caption 'Caption'
  $content=[IO.File]::ReadAllBytes($path); $e=$zip.CreateEntry("word/media/$name"); $s=$e.Open(); $s.Write($content,0,$content.Length); $s.Dispose()
  $script:rels += "<Relationship Id=`"$rid`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/image`" Target=`"media/$name`"/>"
}
$script:rels='<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
$body=[Text.StringBuilder]::new()
Para 'RITMIA' 'Title'; Para 'Tu ritmo, tu progreso' 'Subtitle'; Para 'Informe del proyecto · Plataformas Emergentes' 'Heading1'; Para 'Aplicación multiplataforma para organizar tareas académicas y registrar tiempo de estudio.'; Para 'Flutter · Dart · Supabase · PostgreSQL | Android y Web | 3 de diciembre de 2026'; BreakPage
Para '1. Resumen del proyecto' 'Heading1'
Para 'Ritmia permite crear tareas por curso, registrar sesiones de estudio en minutos, marcar entregas como completadas y consultar resúmenes de horas. Comparte código Flutter entre Android y Web. Supabase ofrece autenticación y persistencia PostgreSQL para acceder a los mismos registros desde ambos clientes.'
Para '2. Funciones principales' 'Heading1'
Para '• Crear tareas con título, curso, notas, fecha límite y estimación opcional.'
Para '• Registrar minutos y notas por sesión; calcular horas semanales y acumuladas.'
Para '• Filtrar tareas pendientes/completadas y consultar resúmenes.'
Para '• Autenticar usuarios y sincronizar sus registros mediante Supabase.'
Para '3. Arquitectura y seguridad' 'Heading1'
Para 'Cliente Flutter/Dart con supabase_flutter. Supabase Auth administra cuentas; PostgreSQL guarda tareas y sesiones. La tabla tasks contiene título, curso, estado, vencimiento, estimación y user_id. task_time_entries guarda minutos, fecha, nota y propietario, relacionados con la tarea.'
Para 'Las migraciones SQL configuran tablas, índices, restricciones, trigger de actualización y RLS. Las políticas restringen las operaciones a los registros del usuario autenticado. Otra migración agrega ambas tablas a la publicación Supabase Realtime.'
Para 'El cliente usa SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY. La clave publishable es apta para clientes; RLS protege los datos. No se debe incluir una clave secret/service-role en Flutter/Web.'
Para '4. Estructura del repositorio' 'Heading1'
Para 'FINAL_TEO/  |  flutter_app/ (aplicación Flutter); android/ y web/ (plataformas); lib/config/ (Supabase); lib/data/ (repositorio); lib/models/ (modelo); lib/screens/ (acceso, inicio, tareas, resumen); lib/theme/ (estilo); test/; pubspec.yaml.' 'Code'
Para 'supabase/migrations/ (esquema, RLS y Realtime); evidence/ (capturas); informe/ (documentación); app/, gradle/ y archivos Gradle en raíz (esqueleto Android inicial). La app multiplataforma entregable reside en flutter_app/.'
Para '5. Build Flutter y configuración Vercel' 'Heading1'
Para 'El comando flutter build web --release genera el sitio estático en build/web. Vercel aloja ese resultado; el código fuente de la aplicación continúa siendo Flutter/Dart.'
Para 'Repositorio TrustMek7/FINAL_TEO · rama main · Root Directory: flutter_app · Application Preset: Other.'
Para 'Install Command:' 'Heading2'; Para 'git clone --depth 1 --branch 3.50.1 https://github.com/flutter/flutter.git /tmp/flutter' 'Code'
Para 'Build Command:' 'Heading2'; Para '/tmp/flutter/bin/flutter build web --release --dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY' 'Code'
Para 'Output Directory: build/web. Variables en Production y Preview: SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY.'
Para 'El primer build clonó Flutter sin fijar versión, reportó 0.0.0-unknown y falló al resolver dependencias; el log recomendó Flutter 3.50.1. Esta versión incluye Dart 3.14.0 y satisface el requisito del proyecto Dart ^3.13.5 y Flutter requerido por supabase_flutter 2.18.3.'
Para 'Estado: configuración corregida según el panel mostrado, pero falta confirmar un deployment exitoso. Al publicar, configurar el dominio *.vercel.app como Site URL y Redirect URL en Supabase Authentication. SUPABASE_URL debe ser https://<project-ref>.supabase.co, sin /rest/v1/.'
Para '6. Pruebas funcionales' 'Heading1'
Para 'Samsung Android: instalación y apertura correctas; creación de tarea; registro de 90 minutos (1 h 30 min); filtro de completadas; cambio de estado; dashboard y resumen correctos.'
Para 'Formulario: probado con teclado y desplazamiento; se corrigió el diálogo para permitir scroll y evitar autofocus que ocultaba campos.'
Para 'Web local: servidor respondió HTTP 200 y la app abrió en Chrome; captura de la pantalla de acceso. flutter analyze terminó sin hallazgos; APK debug se compiló e instaló en el teléfono.'
Para 'Se conservaron los datos de prueba: “Exposicion emprendedora”, curso “Plataformas emergentes”, completada y 1 h 30 min. No se borraron.'
Para '7. Evidencias de pruebas' 'Heading1'
Para 'Las capturas originales se tomaron en el Samsung conectado por depuración inalámbrica y están incrustadas en este documento.'
$figures=@(
 @('01-dashboard.png','Figura 1. Dashboard con horas y tarea guardada.'),
 @('02-tasks-pending.png','Figura 2. Lista y tareas pendientes.'),
 @('02-tasks-with-hours.png','Figura 3. Tarea con tiempo registrado.'),
 @('03-register-hours.png','Figura 4. Flujo para registrar horas.'),
 @('03-completed-filter.png','Figura 5. Filtro de tareas completadas.'),
 @('04-task-completed.png','Figura 6. Tarea marcada completada.'),
 @('05-summary.png','Figura 7. Resumen de tareas y horas.'),
 @('06-new-task-form.png','Figura 8. Formulario de nueva tarea.'),
 @('07-task-form-keyboard.png','Figura 9. Formulario con teclado abierto.'),
 @('08-task-form-scrolled.png','Figura 10. Formulario desplazado a campos inferiores.'),
 @('10-web-auth.png','Figura 11. Acceso web en escritorio; esta captura es del servidor local, no de un dominio Vercel publicado.')
)
for($i=0;$i -lt $figures.Count;$i++) { BreakPage; Picture $figures[$i][0] $figures[$i][1] ($i+1) }
BreakPage; Para '8. Conclusiones' 'Heading1'
Para 'Ritmia implementa una aplicación Flutter compartida entre Android y Web, con persistencia por cuenta en Supabase y políticas RLS. Las pruebas funcionales confirmaron creación de tareas, registro de tiempo, finalización, resumen y usabilidad básica con teclado.'
Para 'Para cerrar la publicación falta verificar el build Vercel con Flutter 3.50.1, abrir el dominio asignado y permitirlo en la configuración de autenticación de Supabase.'
$xml="<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><w:document xmlns:w=`"http://schemas.openxmlformats.org/wordprocessingml/2006/main`" xmlns:r=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships`" xmlns:wp=`"http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing`" xmlns:a=`"http://schemas.openxmlformats.org/drawingml/2006/main`" xmlns:pic=`"http://schemas.openxmlformats.org/drawingml/2006/picture`"><w:body>$($body.ToString())<w:sectPr><w:pgSz w:w=`"12240`" w:h=`"15840`"/><w:pgMar w:top=`"850`" w:right=`"900`" w:bottom=`"850`" w:left=`"900`"/></w:sectPr></w:body></w:document>"
$styles='<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:rPr><w:rFonts w:ascii="Aptos" w:hAnsi="Aptos"/><w:sz w:val="21"/></w:rPr><w:pPr><w:spacing w:after="140"/></w:pPr></w:style><w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:rPr><w:rFonts w:ascii="Aptos Display" w:hAnsi="Aptos Display"/><w:b/><w:color w:val="19352D"/><w:sz w:val="64"/></w:rPr><w:pPr><w:jc w:val="center"/><w:spacing w:before="900" w:after="200"/></w:pPr></w:style><w:style w:type="paragraph" w:styleId="Subtitle"><w:name w:val="Subtitle"/><w:rPr><w:color w:val="5E7169"/><w:sz w:val="34"/></w:rPr><w:pPr><w:jc w:val="center"/><w:spacing w:after="500"/></w:pPr></w:style><w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:rPr><w:b/><w:color w:val="19352D"/><w:sz w:val="32"/></w:rPr><w:pPr><w:keepNext/><w:spacing w:before="300" w:after="150"/></w:pPr></w:style><w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:rPr><w:b/><w:color w:val="19352D"/></w:rPr><w:pPr><w:keepNext/></w:pPr></w:style><w:style w:type="paragraph" w:styleId="Code"><w:name w:val="Code"/><w:basedOn w:val="Normal"/><w:rPr><w:rFonts w:ascii="Consolas" w:hAnsi="Consolas"/><w:sz w:val="17"/></w:rPr></w:style><w:style w:type="paragraph" w:styleId="Caption"><w:name w:val="Caption"/><w:basedOn w:val="Normal"/><w:rPr><w:color w:val="51675D"/><w:i/><w:sz w:val="18"/></w:rPr><w:pPr><w:jc w:val="center"/></w:pPr></w:style></w:styles>'
Entry '[Content_Types].xml' '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/></Types>'
Entry '_rels/.rels' '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'
Entry 'word/document.xml' $xml
Entry 'word/styles.xml' $styles
Entry 'word/_rels/document.xml.rels' "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Relationships xmlns=`"http://schemas.openxmlformats.org/package/2006/relationships`">$script:rels</Relationships>"
$zip.Dispose(); $fs.Dispose()
Get-Item $out | Select-Object Name,Length
