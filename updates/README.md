# Publicar una versión

1. Sube `version:` en `pubspec.yaml`; el número después de `+` debe crecer siempre.
2. Compila con la firma permanente y
   `--dart-define=UPDATE_MANIFEST_URL=https://raw.githubusercontent.com/maarvon/life-is-so-good/main/updates/latest.json`.
3. Agrega la APK a la rama `descargas`.
4. Al final, actualiza `latest.json` con la versión, las notas, la dirección y el SHA-256.
