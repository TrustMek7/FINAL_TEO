# Ritmia · seguimiento de estudio

Cliente multiplataforma del proyecto. Flutter usa la misma interfaz y lógica para Android y web.

## Iniciar en desarrollo

```powershell
flutter pub get
flutter run
```

## Generar entregables

```powershell
flutter build apk
flutter build web
```

La URL de Supabase y la clave **publishable** se configuran en `lib/config/supabase_config.dart` o con `--dart-define`. Nunca uses una clave secret/service-role en Flutter.
