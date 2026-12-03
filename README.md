# Ritmia

Aplicación multiplataforma para organizar tareas académicas y registrar el tiempo de estudio. Está desarrollada con **Flutter y Dart** para Android y Web; Supabase brinda autenticación y persistencia PostgreSQL para que los datos de cada cuenta estén disponibles desde ambas plataformas.

## Funciones

- Registro e inicio de sesión con correo y contraseña.
- Perfil con nombres y apellidos guardados al crear la cuenta.
- Tareas por curso, con notas, vencimiento, estimación y estado.
- Selección de cursos existentes y filtro de tareas por curso.
- Registro de sesiones de estudio y resumen de horas por semana.
- Gráfico semanal de horas y vencimientos destacados.
- Filtros de tareas pendientes y completadas.
- Row Level Security (RLS) para limitar los datos al usuario autenticado.

## Estructura

```text
FINAL_TEO/
├── flutter_app/             # Aplicación Flutter Android y Web
│   ├── android/             # Integración Android
│   ├── web/                 # Entrada e iconos para navegador
│   ├── lib/
│   │   ├── config/           # Configuración Supabase
│   │   ├── data/             # Repositorio de tareas y sesiones
│   │   ├── models/           # Modelo de tarea
│   │   ├── screens/          # Acceso, inicio, tareas y resumen
│   │   ├── theme/            # Tema visual
│   │   └── main.dart         # Inicio y autenticación
│   ├── test/
│   └── pubspec.yaml
├── supabase/migrations/      # Esquema, perfiles, RLS e integración Realtime
├── app/, gradle/             # Esqueleto Android Studio inicial
└── README.md
```

## Ejecutar localmente

Requisitos: Flutter SDK, Android SDK (para Android) y Chrome o Edge (para Web).

```powershell
cd flutter_app
flutter pub get
flutter run
```

Para elegir plataforma explícitamente:

```powershell
flutter run -d chrome
flutter run -d <ANDROID_DEVICE_ID>
```

## Supabase

La URL y la clave **publishable** se pueden establecer en `flutter_app/lib/config/supabase_config.dart` o pasar durante la compilación mediante `--dart-define`:

```powershell
flutter build web --release --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
```

Aplica las migraciones de `supabase/migrations/` al proyecto. La migración de perfiles crea `public.profiles.full_name` y un trigger que guarda los nombres recibidos al registrarse. No agregues claves `secret` o `service_role` al cliente Flutter. Las políticas RLS son necesarias para proteger los registros por cuenta.

## Compilar

```powershell
cd flutter_app
flutter build apk --debug
flutter build web --release
```

Los archivos web se generan en `flutter_app/build/web/`.

## Desplegar Web en Vercel

Importa el repositorio `TrustMek7/FINAL_TEO` y configura:

- **Root Directory:** `flutter_app`
- **Application Preset:** `Other`
- **Install Command:**
  ```bash
  git clone --depth 1 --branch 3.50.1 https://github.com/flutter/flutter.git /tmp/flutter
  ```
- **Build Command:**
  ```bash
  /tmp/flutter/bin/flutter build web --release --dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY
  ```
- **Output Directory:** `build/web`
- **Environment Variables:** `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY`, habilitadas para Production y Preview.

La URL de Supabase debe ser la URL base `https://<project-ref>.supabase.co`, sin `/rest/v1/`. Cuando Vercel asigne el dominio, agrégalo como Site URL y Redirect URL permitido en **Supabase → Authentication → URL Configuration**. Para recuperación móvil, agrega también `com.trustmek7.horas_y_tareas://login-callback` a Redirect URLs. La pantalla de recuperación recibe el enlace y permite definir una contraseña nueva.

## Diseño adaptable

La interfaz es responsive: el acceso cambia entre composición en columnas y apilada, centrado con ancho máximo de 920 px en laptop y 1120 px en monitores grandes; la navegación de escritorio se convierte en barra móvil; las tarjetas se ajustan con `Wrap`, y el contenido usa scroll. Los puntos de cambio están en `flutter_app/lib/screens/auth_screen.dart` y `flutter_app/lib/screens/home_screen.dart`.

## Estado de despliegue

La configuración de Vercel está preparada para Flutter 3.50.1. Confirma un build exitoso en Vercel y la URL pública antes de considerar el despliegue completado.
