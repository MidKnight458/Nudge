# Nudge — Companion Web

Interfaz web de escritorio para **Nudge**, sincronizada en tiempo real con tu cuenta de **Cloud Firestore** (la misma colección `users/{uid}` que usa la app de Android).

## Configuración local

```bash
cd web_companion
cp .env.example .env
# Completa las variables VITE_FIREBASE_* desde Firebase Console (Web App).
npm install
npm run dev
```

El servidor de desarrollo se enlaza únicamente a `127.0.0.1:5173`.

## Características

- Inicio de sesión con **Google** (`inMemoryPersistence`: no se guardan tokens en `localStorage` ni `sessionStorage`).
- **Agenda diaria** con filtro por agente, banner de vacaciones, confirmación y alta/edición/eliminación de citas.
- **Archivo** (`Pasadas` y `Archivo de citas`), exportación **CSV** segura contra inyección de fórmulas y vista de impresión **PDF**.
- **Clientes / Pacientes** con notas y exportación de historial.
- **Plantillas múltiples** de WhatsApp sincronizadas y envío directo a **WhatsApp Web**.
- **Personalización** (Sistema / Claro / Oscuro / Negro puro AMOLED `#000000` y colores de acento).
- Enlace opcional de apoyo vía **PayPal**.

## Despliegue opcional en Firebase Hosting

```bash
npm run build
firebase deploy --only hosting
```

`firebase.json` incluye cabeceras de seguridad (`Content-Security-Policy`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer`, `Cache-Control: no-store`).
