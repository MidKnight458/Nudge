<div align="center">
  <img src="assets/icon/nudge_logo.png" width="96" alt="Logo de Nudge" />

  # Nudge

  **Agenda de citas offline-first estilo Pixel con sincronización en Google Calendar, expedientes en Drive y recordatorios por WhatsApp.**

  *Diseñada para profesionales independientes y negocios locales que organizan su día sin suscripciones ni intermediarios.*

  [![Nudge CI/CD](https://github.com/MidKnight458/Nudge/actions/workflows/ci_cd.yml/badge.svg?branch=main)](https://github.com/MidKnight458/Nudge/actions/workflows/ci_cd.yml)
  [![Último lanzamiento](https://img.shields.io/github/v/release/MidKnight458/Nudge?label=Release&color=1A73E8&style=flat-square)](https://github.com/MidKnight458/Nudge/releases/latest)
  [![Android](https://img.shields.io/badge/Android-8.0%2B%20(API%2026)-3DDC84?logo=android&logoColor=white&style=flat-square)](https://github.com/MidKnight458/Nudge/releases/latest)
  [![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.47.0-02569B?logo=flutter&logoColor=white&style=flat-square)](https://flutter.dev)
  [![Idiomas](https://img.shields.io/badge/Idiomas-ES%20%7C%20EN-5F6368?style=flat-square)](#-características-principales)

  [Descargar APK](https://github.com/MidKnight458/Nudge/releases/latest) · [Cómo empezar](#-cómo-empezar) · [Arquitectura](#-arquitectura-y-tecnologías) · [Desarrollo local](#-desarrollo-local)
</div>

---

## Descripción general

**Nudge** convierte tu teléfono Android en una agenda rápida, privada y confiable para quienes atienden por cita —consultorios, estudios, barberías, terapeutas, asesorías o profesionales independientes— sin costos mensuales ni APIs empresariales.

La aplicación opera bajo una arquitectura **offline-first**: todas tus citas, contactos, notas y configuraciones viven localmente en SQLite (Drift) para responder al instante aun sin cobertura, y se sincronizan de forma segura con **Cloud Firestore**, tu calendario secundario `"Nudge"` en **Google Calendar** y carpetas organizadas en **Google Drive** en cuanto hay conexión.

> [!NOTE]
> Tus citas, clientes, plantillas y expedientes permanecen en tu dispositivo y en tu propia cuenta de Google. Al cambiar de cuenta de Google, Nudge aísla y limpia los datos del usuario anterior conservando tus preferencias locales del teléfono (onboarding, descargas automáticas y tema visual).

---

## Características principales

### Agenda, disponibilidad y flujo multi-agente

- **Agenda diaria adaptable:** Barra de fechas interactiva, respuesta háptica y panel de citas que se expande de forma natural al hacer scroll (compatible con pull-to-refresh para sincronizar al instante).
- **Horarios configurables y espacios libres:** Define horarios fijos por intervalos o agenda libremente; la vista diaria muestra tarjetas visuales con los huecos disponibles entre citas, y el formulario muestra en gris los horarios ya ocupados.
- **Vacaciones, días inhábiles y descansos:** Configura periodos de vacaciones o descansos (diarios, por días de la semana o puntuales) con aviso al agendar sobre ellos.
- **Modo individual o multi-agente:** Activa varios trabajadores o especialistas con colores distintos en la agenda y Google Calendar, bloqueando empalmes solo dentro del mismo trabajador, además de notas y archivos por agente.

### Archivo e historial completo

- **Pasadas por periodo:** Filtra citas concluidas por año actual, semana, mes o año con búsqueda y filtro por agente.
- **Archivo de citas agendadas:** Registro cronológico ordenado de la cita agendada más recientemente a la más antigua, con leyendas explícitas de cuándo se agendó (`Agendada:`) y para qué fecha se programó (`Para:`).
- **Hoja de detalles de cita:** Toca cualquier cita en el archivo para ver su estado, notas, duración, historial de registro, perfil del cliente, confirmación o edición directa.

### Contactos, pacientes y recordatorios por WhatsApp

- **Búsqueda tolerante y contactos flexibles:** Filtrado que ignora mayúsculas y acentos, detección de duplicados, código de país configurable, soporte para familiares que comparten un mismo teléfono y clientes sin número (con diálogo rápido para agregar teléfono cuando se necesite).
- **Recordatorios en un toque:** Resumen de citas del día siguiente, confirmación bidireccional (con opción de desconfirmar), detección automática de código internacional y plantillas editables con variables (`{cliente}`, `{servicio}`, `{fecha}`, `{hora}`).

### Expedientes en Google Drive y experiencia Pixel

- **Carpetas organizadas en Google Drive:** Sincroniza imágenes y PDFs dentro de `Nudge/<Clientes>/<Nombre>` y `Nudge/<Agentes>/<Nombre>`. Detecta archivos agregados o eliminados manualmente desde Drive y muestra indicador de carga al abrir documentos.
- **Personalización y Material 3 Expressive:** Barra de navegación flotante translúcida, indicadores ondulados y menú de **Personalización** con tema Sistema/Claro/Oscuro, **Material You** (colores del sistema), paleta de 8 tonos predefinidos y modo **Negro puro (AMOLED `#000000`)**.
- **Bilingüe automático y autoactualizable:** Interfaz en **español e inglés** según el idioma del sistema, asistente de configuración inicial de 5 pasos y verificador/descargador integrado de actualizaciones desde GitHub Releases (con descarga automática opcional en segundo plano y limpieza automática de APKs antiguos).

---

## Cómo empezar

1. **Instala la aplicación:** Descarga el archivo `nudge-v*.apk` más reciente desde la página de [Releases](https://github.com/MidKnight458/Nudge/releases/latest) e instálalo en tu dispositivo Android (`8.0` / API `26` o superior).
2. **Completa la configuración inicial:** Conecta tu cuenta de Google en el asistente guiado (o continúa offline), define cómo llamas a tus contactos, tus servicios, horarios, vacaciones y el tema visual que prefieras.
3. **Agenda y confirma:** Elige o crea un contacto, selecciona horario disponible y envía la confirmación por WhatsApp o consulta tus expedientes sincronizados en Drive.

> [!TIP]
> Desde **Ajustes → Actualizaciones de la app** puedes activar las actualizaciones automáticas para descargar nuevas versiones en segundo plano directamente desde GitHub Releases.

---

## Arquitectura y tecnologías

Nudge sigue una estructura modular por capas (`data`, `domain`, `presentation`) por cada funcionalidad bajo [`lib/features/`](lib/features) y componentes compartidos en [`lib/core/`](lib/core):

| Capa / Capacidad | Tecnología principal |
| --- | --- |
| Framework y UI | Flutter (`>= 3.47.0`), `material_ui`, `cupertino_ui`, `dynamic_color`, `animations` |
| Estado y reactividad | `flutter_riverpod` (`Notifier`, `StreamProvider`) |
| Base de datos offline | `drift` (SQLite local con migraciones versionadas en `AppDatabase`) |
| Sincronización en la nube | `firebase_core`, `firebase_auth`, `cloud_firestore` (aislado por `uid` en [`firestore.rules`](firestore.rules)) |
| Ecosistema Google | `google_sign_in`, `googleapis` (Calendar v3 y Drive v3) |
| Contactos y telefonía | `flutter_contacts`, `phone_numbers_parser`, `permission_handler` |
| Mensajería y archivos | `url_launcher`, `file_picker`, `image_picker`, `open_filex` |

<details>
<summary>Estructura principal del código fuente</summary>

```text
lib/
├── core/
│   ├── constants/      # Constantes globales, alcances OAuth y rutas por defecto
│   ├── database/       # Esquema Drift SQLite y migraciones (AppDatabase)
│   ├── firebase/       # Inicialización de Firebase Auth y Cloud Firestore
│   ├── l10n/           # Localización bilingüe es / en (AppLocalizations)
│   ├── network/        # Conectividad para cola offline y sincronización
│   ├── theme/          # Material 3 Expressive, AMOLED, ColorScheme y preferencias visuales
│   └── utils/          # Formateadores de fecha, teléfonos E.164 y búsqueda sin acentos
└── features/
    ├── appointments/   # Agenda, formulario, archivo por periodos/agendado y sync Calendar/Firestore
    ├── auth/           # Inicio de sesión y cambio seguro entre cuentas de Google
    ├── clients/        # Expedientes de pacientes/clientes y archivos en Google Drive
    ├── contacts/       # Selector de contactos, duplicados y normalización telefónica
    ├── onboarding/     # Asistente inicial de 5 pasos sincronizado con Ajustes
    ├── reminders/      # Recordatorios del día siguiente y plantillas editables de WhatsApp
    ├── settings/       # Hub de ajustes, servicios, horarios, descansos, agentes y apariencia
    └── updates/        # Cliente de GitHub Releases e instalador APK dentro de la app
```

</details>

---

## Desarrollo local

### Requisitos previos

- **Flutter SDK** `>= 3.47.0` y **Dart SDK** `>= 3.13.0`
- **Android SDK** (`minSdk 26` / Android 8.0+) y **Java 17**

> [!IMPORTANT]
> Para compilar con Firebase o generar un APK de release se requiere colocar tu propio archivo `android/app/google-services.json` localmente. Este archivo está excluido en `.gitignore` y nunca debe subirse al repositorio.

### Verificación local

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
```

### Publicación de releases y CI

- **Integración continua:** Cada `push` o `pull_request` hacia `main` o `develop` ejecuta formato, análisis estático (`flutter analyze --fatal-infos`) y pruebas con cobertura mediante [`.github/workflows/ci_cd.yml`](.github/workflows/ci_cd.yml).
- **Release local (APK):** El script [`scripts/release.sh`](scripts/release.sh) valida formato, análisis y tests, compila `app-release.apk`, etiqueta la versión en Git y publica el artefacto `nudge-vX.Y.Z.apk` en GitHub Releases:

```bash
./scripts/release.sh v1.19.0
```
