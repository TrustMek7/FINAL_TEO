# Horas & Tareas

App académica multiplataforma para organizar entregas y registrar sesiones de estudio por tarea. El cliente se encuentra en `flutter_app/` y se conecta al proyecto Supabase **Plataformas**.

## Funciones

- Registro e inicio de sesión por correo.
- Tareas por curso, con fecha, estimación y estado.
- Registro de sesiones de estudio en horas/minutos y resumen por curso, tarea y semana.
- Sincronización en tiempo real entre dispositivos con la misma cuenta.
- Diseño adaptable para Android y web.
- Row Level Security para que cada usuario acceda a sus propios registros.

## Ejecutar

Requisitos: Flutter SDK, Android SDK y un navegador.

```powershell
cd flutter_app
flutter pub get
flutter run
```

Flutter toma la URL del proyecto y su clave publicable desde `lib/config/supabase_config.dart`. Esa clave es de cliente; no se incluyen el PAT de administración ni la clave secreta de Supabase en el repositorio.

## Compilar

```powershell
cd flutter_app
flutter build apk
flutter build web
```

## Base de datos

Las migraciones están en `supabase/migrations/`. La primera crea `tasks` y `task_time_entries`, concede acceso de API solo a `authenticated` y activa políticas RLS por propietario. La segunda habilita eventos Realtime para sincronizar las dos tablas.

El proyecto Android Studio/Kotlin inicial se conserva en la raíz como referencia; la aplicación evaluable está en `flutter_app/`.
