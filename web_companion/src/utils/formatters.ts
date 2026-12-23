import type { AppointmentDoc, AppPreferencesDoc, TemplateDoc } from '../types';

export const PAYPAL_SUPPORT_URL = 'https://www.paypal.com/qrcodes/p2pqrc/3FGSKN683SWL8';

export const GOOGLE_CALENDAR_COLORS: Record<string, string> = {
  '1': '#7986CB',
  '2': '#33B679',
  '3': '#8E24AA',
  '4': '#E67C73',
  '5': '#F6BF26',
  '6': '#F4511E',
  '7': '#039BE5',
  '8': '#616161',
  '9': '#3F51B5',
  '10': '#0B8043',
  '11': '#D50000',
};

export function workerColorHex(colorId?: string): string {
  if (!colorId) return '#1A73E8';
  return GOOGLE_CALENDAR_COLORS[colorId] ?? '#1A73E8';
}

export function normalizeForSearch(input: string): string {
  return input
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();
}

export function sanitizeCsvCell(raw: string): string {
  let value = raw.replace(/\r\n|\n|\r/g, ' ');
  if (value.length > 0) {
    const first = value[0];
    if (first === '=' || first === '+' || first === '-' || first === '@' || first === '\t') {
      value = `'${value}`;
    }
  }
  if (value.includes(',') || value.includes('"') || value.includes(';')) {
    return `"${value.replace(/"/g, '""')}"`;
  }
  return value;
}

export function formatShortDate(date: Date, lang: 'es' | 'en'): string {
  return new Intl.DateTimeFormat(lang === 'en' ? 'en-US' : 'es-MX', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  }).format(date);
}

export function formatTime(date: Date, lang: 'es' | 'en'): string {
  return new Intl.DateTimeFormat(lang === 'en' ? 'en-US' : 'es-MX', {
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  }).format(date);
}

export function formatDateTime(date: Date, lang: 'es' | 'en'): string {
  return `${formatShortDate(date, lang)} ${formatTime(date, lang)}`;
}

export function formatDuration(minutes: number): string {
  const safe = Math.max(0, Math.min(24 * 60, Math.round(minutes)));
  if (safe === 0) return '';
  if (safe < 60) return `${safe} min`;
  const h = Math.floor(safe / 60);
  const m = safe % 60;
  return m === 0 ? `${h} h` : `${h} h ${m} min`;
}

export function toDateKey(date: Date): string {
  const y = date.getFullYear();
  const m = `${date.getMonth() + 1}`.padStart(2, '0');
  const d = `${date.getDate()}`.padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function digitsOnly(raw: string): string {
  return raw.replace(/[^0-9]/g, '');
}

export function hasValidPhone(phoneE164: string): boolean {
  const digits = digitsOnly(phoneE164);
  return digits.length >= 7 && digits.length <= 15;
}

export function buildWhatsAppUrl(phoneE164: string, message: string): string | null {
  const digits = digitsOnly(phoneE164);
  if (digits.length < 7 || digits.length > 15) {
    return null;
  }
  return `https://wa.me/${digits}?text=${encodeURIComponent(message.trim())}`;
}

export function renderTemplate(
  body: string,
  params: {
    clientName: string;
    serviceTitle: string;
    startTime: Date;
    durationMinutes: number;
    workerName?: string;
    lang: 'es' | 'en';
  }
): string {
  return body
    .replaceAll('{cliente}', params.clientName.trim())
    .replaceAll('{fecha}', formatShortDate(params.startTime, params.lang))
    .replaceAll('{hora}', formatTime(params.startTime, params.lang))
    .replaceAll('{servicio}', params.serviceTitle.trim())
    .replaceAll('{agente}', (params.workerName ?? '').trim())
    .replaceAll('{duracion}', formatDuration(params.durationMinutes))
    .replace(/\(\s*\)/g, '')
    .replace(/[ \t]{2,}/g, ' ')
    .trim();
}

export function shouldAutoConfirmTemplate(templateId: string): boolean {
  return templateId === 'tomorrow_reminder' || templateId === 'confirmation';
}

export function buildAppointmentsCsv(
  appointments: AppointmentDoc[],
  prefs: AppPreferencesDoc,
  lang: 'es' | 'en',
  now: Date
): string {
  const headers =
    lang === 'en'
      ? ['Date', 'Start', 'End', 'Duration (min)', 'Service', prefs.clientLabelSingular, 'Phone', 'Worker', 'Status', 'Confirmed', 'Booked on', 'Notes']
      : ['Fecha', 'Inicio', 'Fin', 'Duracion (min)', 'Servicio', prefs.clientLabelSingular, 'Telefono', 'Agente', 'Estado', 'Confirmada', 'Agendada el', 'Notas'];

  const lines = [headers.map(sanitizeCsvCell).join(',')];

  for (const appt of appointments) {
    const durationMin = Math.max(0, Math.round((appt.endTime.getTime() - appt.startTime.getTime()) / 60000));
    const workerName = prefs.multiWorkerEnabled
      ? prefs.workers.find((w) => w.id === appt.workerId)?.name ?? (lang === 'en' ? 'Unassigned' : 'Sin asignar')
      : '';
    const isPast = appt.endTime.getTime() < now.getTime();
    const status = isPast
      ? lang === 'en'
        ? 'Past'
        : 'Pasada'
      : lang === 'en'
        ? 'Upcoming'
        : 'Proxima';
    const confirmed = appt.reminderSent ? (lang === 'en' ? 'Yes' : 'Si') : 'No';
    const booked = appt.createdAt ?? appt.lastModified;

    const row = [
      formatShortDate(appt.startTime, lang),
      formatTime(appt.startTime, lang),
      formatTime(appt.endTime, lang),
      `${durationMin}`,
      appt.title,
      appt.clientName,
      appt.clientPhoneE164 ? `+${digitsOnly(appt.clientPhoneE164)}` : '',
      workerName,
      status,
      confirmed,
      formatDateTime(booked, lang),
      appt.notes ?? '',
    ];
    lines.push(row.map(sanitizeCsvCell).join(','));
  }

  return `\uFEFF${lines.join('\r\n')}`;
}

export function triggerCsvDownload(fileName: string, csvContent: string): void {
  const safeName = fileName.replace(/[^a-zA-Z0-9._-]/g, '-');
  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.setAttribute('href', url);
  link.setAttribute('download', safeName);
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export const BUILT_IN_TEMPLATES: TemplateDoc[] = [
  {
    id: 'tomorrow_reminder',
    name: 'Confirmación',
    body: 'Hola {cliente}, te recordamos tu cita de {servicio} mañana a las {hora}. Por favor confírmanos si podrás asistir.',
    isDefault: true,
    deleted: false,
    sortOrder: 0,
    updatedAt: new Date(0),
  },
  {
    id: 'confirmation',
    name: 'Cita agendada',
    body: 'Hola {cliente}, tu cita de {servicio} quedó agendada para el {fecha} a las {hora} ({duracion}). ¡Te esperamos!',
    isDefault: false,
    deleted: false,
    sortOrder: 1,
    updatedAt: new Date(0),
  },
  {
    id: 'reschedule',
    name: 'Reagendar cita',
    body: 'Hola {cliente}, necesitamos reprogramar tu cita de {servicio} del {fecha} a las {hora}. ¿Qué otro horario te funciona mejor?',
    isDefault: false,
    deleted: false,
    sortOrder: 2,
    updatedAt: new Date(0),
  },
  {
    id: 'follow_up',
    name: 'Seguimiento post-cita',
    body: 'Hola {cliente}, ¿cómo te sentiste después de tu cita de {servicio}? Quedo al pendiente para cualquier duda o para agendar tu próxima visita.',
    isDefault: false,
    deleted: false,
    sortOrder: 3,
    updatedAt: new Date(0),
  },
  {
    id: 'thanks',
    name: 'Agradecimiento',
    body: '¡Gracias por tu visita, {cliente}! Fue un gusto atenderte en tu cita de {servicio}. Cuando gustes volver, aquí estoy.',
    isDefault: false,
    deleted: false,
    sortOrder: 4,
    updatedAt: new Date(0),
  },
  {
    id: 'cancellation_policy',
    name: 'Política de cancelación',
    body: 'Hola {cliente}, te comparto el aviso para tu cita de {servicio} el {fecha} a las {hora}: si necesitas cancelar o cambiar el horario, por favor avísanos con al menos 24 horas de anticipación.',
    isDefault: false,
    deleted: false,
    sortOrder: 5,
    updatedAt: new Date(0),
  },
];
